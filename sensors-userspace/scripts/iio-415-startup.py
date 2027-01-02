#!/usr/bin/python3
"""Check SensorProxy startup on a private bus (dbus-run-session).

Default and --empty-registry use an external libssc test server on an idle
QRTR bus. --second-instance uses only an IIO accelerometer and needs no QRTR.
For --remove-during-open run this probe under umockdev-wrapper. It starts
its own build-tree SSC mock, pausing the second ambient_light reply.
"""
import argparse
import contextlib
import multiprocessing
import os
from pathlib import Path
import runpy
import subprocess
import tempfile
import time

import dbus
import gi

gi.require_version('UMockdev', '1.0')
from gi.repository import UMockdev

NAME = 'net.hadess.SensorProxy'
POLKIT = 'org.freedesktop.PolicyKit1'


def stop(proc):
    if proc.poll() is None:
        proc.terminate()
        try:
            proc.wait(timeout=3)
        except subprocess.TimeoutExpired:
            proc.kill()
            proc.wait()


def check_second_instance(bus, cmd, env, freq):
    owner = bus.get_name_owner(NAME)
    if freq.read_text() != '12':
        raise RuntimeError('first instance did not adjust the mock frequency')
    # Mark the mock device after the first open so a second write is observable.
    freq.write_text('5.2')
    second = subprocess.run(cmd, env=env, capture_output=True, text=True, timeout=5, check=True)
    output = second.stdout + second.stderr
    if 'already running' not in output or bus.get_name_owner(NAME) != owner:
        raise RuntimeError(f'unexpected name acquisition: {output}')
    value = freq.read_text()
    print(f'{cmd[1]} second_exit={second.returncode} same_owner=True frequency_hz=5.2->{value} '
          f'second_found_accel={"Found IIO poll accelerometer" in output}')
    if value not in ('5.2', '12'):
        raise RuntimeError('unexpected sampling frequency')


def serve_light(server_path, ready, opening, resume):
    server = runpy.run_path(str(server_path))
    ssc = server['SSC']
    original = ssc.generate_protobuf_discovery_response
    count = 0

    def response(sensor):
        nonlocal count
        # ssc_light_discover() and ssc_light_open() each call new_sync().
        if sensor == 'ambient_light':
            count += 1
            if count == 2:
                opening.set()
                if not resume.wait(8):
                    raise RuntimeError('probe did not release the mock')
        return original(sensor)

    ssc.generate_protobuf_discovery_response = staticmethod(response)
    with open(os.devnull, 'w') as sink, contextlib.redirect_stdout(sink):
        mock = server['SSCMockingServer']()
        ready.set()
        mock.start()


def remove_during_open(events, bus, bed, node, log, proxy):
    opening, resume = events
    if not opening.wait(5):
        raise RuntimeError('mock did not stop during light open')
    try:
        owner = bus.name_has_owner(NAME)
        bed.uevent(node, 'remove')
        deadline = time.monotonic() + 5
        expected = f'Sensor type accelerometer got removed ({node})'
        while expected not in log.read_text():
            if proxy.poll() is not None or time.monotonic() >= deadline:
                raise RuntimeError('accelerometer removal not handled during light open')
            time.sleep(.01)
        if owner != bus.name_has_owner(NAME):
            raise RuntimeError('name ownership changed during removal')
        return owner
    finally:
        resume.set()


def check_hotplug(daemon, server_path, limit):
    services = subprocess.check_output(['qrtr-lookup'], text=True, timeout=4).splitlines()
    if len(services) != 1 or not services[0].lstrip().startswith('Service '):
        raise RuntimeError('requires an idle QRTR bus')
    ctx = multiprocessing.get_context('spawn')
    ready, opening, resume = ctx.Event(), ctx.Event(), ctx.Event()
    mock = ctx.Process(target=serve_light, args=(server_path, ready, opening, resume))
    mock.start()
    try:
        if not ready.wait(5):
            raise RuntimeError('mock failed to start')
        measure(daemon, limit=limit, hotplug=(opening, resume))
        if not mock.is_alive():
            raise RuntimeError('SSC mock exited during the probe')
    finally:
        mock.terminate()
        mock.join()


def measure(daemon, *, limit, missing=False, second=False, hotplug=None):
    bus = dbus.SessionBus()
    if bus.name_has_owner(NAME) or bus.name_has_owner(POLKIT):
        raise RuntimeError('run this probe on a fresh private bus')
    env = dict(os.environ, DBUS_SYSTEM_BUS_ADDRESS=os.environ['DBUS_SESSION_BUS_ADDRESS'])
    bed = UMockdev.Testbed.new()
    # Keep one independent working sensor so a failed SSC probe is not an
    # intentional no-sensors exit. Match the upstream FastRPC udev rule.
    node = bed.add_device('iio', 'test-accel', None,
                          ['in_accel_x_raw', '0', 'in_accel_y_raw', '-25.6',
                           'in_accel_z_raw', '0', 'in_accel_scale', '10',
                           'sampling_frequency', '5.2', 'name', 'Test Accelerometer'],
                          ['IIO_SENSOR_PROXY_TYPE', 'iio-poll-accel'])
    if second:
        bed.set_attribute(node, 'sampling_frequency_available', '3 6 12 25 50')
    else:
        if hotplug and not UMockdev.in_mock_environment():
            raise RuntimeError('run the Python probe itself under umockdev-wrapper')
        types = 'ssc-light' if hotplug else 'ssc-light ssc-compass'
        bed.add_device('misc', 'fastrpc-adsp', None, [],
                       ['DEVNAME', '/dev/fastrpc-adsp', 'IIO_SENSOR_PROXY_TYPE', types])
    polkit = subprocess.Popen(['python3', '-m', 'dbusmock', '-s', '-t', 'polkitd'], env=env,
                              stdout=subprocess.DEVNULL)
    try:
        for _ in range(100):
            if bus.name_has_owner(POLKIT):
                break
            time.sleep(.03)
        else:
            raise RuntimeError('mock polkit did not start')
        env.update(UMOCKDEV_DIR=bed.get_root_dir(), G_MESSAGES_DEBUG='all', G_DEBUG='fatal-criticals')
        with tempfile.NamedTemporaryFile() as log:
            start = time.monotonic()
            cmd = ['umockdev-wrapper', str(daemon.resolve()), '-v']
            proxy = subprocess.Popen(cmd, env=env, stdout=log, stderr=subprocess.STDOUT)
            try:
                if hotplug:
                    owner = remove_during_open(hotplug, bus, bed, node, Path(log.name), proxy)
                while not bus.name_has_owner(NAME):
                    if proxy.poll() is not None or time.monotonic() - start > limit:
                        raise RuntimeError(f'no owner: exit={proxy.poll()}')
                    time.sleep(.02)
                elapsed = time.monotonic() - start
                obj = bus.get_object(NAME, '/net/hadess/SensorProxy', introspect=False)
                get = dbus.Interface(obj, 'org.freedesktop.DBus.Properties').Get
                accel = bool(get(NAME, 'HasAccelerometer', timeout=5))
                if second:
                    freq = Path(bed.get_root_dir()) / node.lstrip('/') / 'sampling_frequency'
                    return check_second_instance(bus, cmd, env, freq)
                light = bool(get(NAME, 'HasAmbientLight', timeout=5))
                if hotplug:
                    if accel or not light or proxy.poll() is not None:
                        raise RuntimeError('unexpected capabilities after removal')
                    print(f'{daemon} remove_during_light_open=True owner_during_remove={owner} '
                          f'owner_after=True accel={accel} light={light}')
                    return
                lines = Path(log.name).read_text().splitlines()
                retries = sum("'registry' sensor unavailable, retrying" in s for s in lines)
                failed = sum("'registry' sensor unavailable, is" in s for s in lines)
                timed = sum("'registry' sensor timed out" in s for s in lines)
                print(f'{daemon} registry={"empty" if missing else "ready"} owner_s={elapsed:.3f} '
                      f'accel={accel} light={light} retries={retries} exhausted={failed} timed_out={timed}', flush=True)
                if not accel or light == missing or (missing and failed + timed != 2):
                    raise RuntimeError('unexpected sensors or registry failure count')
            except Exception:
                print(Path(log.name).read_text()[-2500:])
                raise
            finally:
                stop(proxy)
    finally:
        stop(polkit)


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('daemon', type=Path)
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument('--empty-registry', action='store_true')
    mode.add_argument('--second-instance', action='store_true')
    mode.add_argument('--remove-during-open', type=Path, metavar='SSC_SERVER')
    parser.add_argument('--limit', type=int, default=230)
    args = parser.parse_args()
    if args.remove_during_open:
        check_hotplug(args.daemon, args.remove_during_open, args.limit)
    else:
        measure(args.daemon, limit=args.limit, missing=args.empty_registry, second=args.second_instance)
