#!/usr/bin/python3
"""Time SensorProxy name ownership on a private bus with an external SSC mock.

Use dbus-run-session. For SSC runs start the libssc test server first on an
idle QRTR bus. The server controls whether registry replies contain a UID.
--second-instance uses only an IIO accelerometer and needs no QRTR.
"""
import argparse
import os
from pathlib import Path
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


def measure(daemon, missing, limit, second):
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
        bed.add_device('misc', 'fastrpc-adsp', None, [],
                       ['DEVNAME', '/dev/fastrpc-adsp', 'IIO_SENSOR_PROXY_TYPE', 'ssc-light ssc-compass'])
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
    parser.add_argument('--limit', type=int, default=230)
    args = parser.parse_args()
    measure(args.daemon, args.empty_registry, args.limit, args.second_instance)
