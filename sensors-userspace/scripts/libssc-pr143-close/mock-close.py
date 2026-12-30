"""Observe PR #143's disable path on a host with QRTR and no other SSC server.
Usage: python3 -B mock-close.py BUILD QEMU_SYSROOT PROBE
"""
import contextlib
import ctypes
import multiprocessing
import os
from pathlib import Path
import runpy
import struct
import subprocess
import sys
import time

build, root, probe = (Path(s).resolve() for s in sys.argv[1:])
server = runpy.run_path(str(build / 'mocking/ssc_server/ssc-server'))
SSC = server['SSC']


class Mock(server['SSCMockingServer']):
    def _reply_msg(self, node, port, packet):
        if packet[0] != server['QMI_REQUEST']:
            return super()._reply_msg(node, port, packet)
        _, data, tx = SSC.parse_message_control_input(packet)
        msg, high, low = SSC.parse_protobuf_client_request(data)
        if msg not in (513, 10):  # use upstream discovery and attributes
            return super()._reply_msg(node, port, packet)

        def send(buf):
            if self._qrtr.qrtr_sendto(self.sock, node, port, ctypes.c_char_p(buf), len(buf)):
                raise RuntimeError('QRTR send failed')

        if msg == 513:  # one sample suffices to complete open; no worker needed
            send(SSC.generate_message_control_output(tx))
            sample = SSC.generate_protobuf_sensor_measurement(high, low, 0)
            send(SSC.generate_report_large_indication(sample, 17))
            return

        # QMI Result, optional Client ID, optional SSC Response (not event 130).
        result = (1, 3) if case == 'qmi-failure' else (0, 0)
        tlvs = struct.pack('<BHHH', 2, 4, *result) + struct.pack('<BHQ', 0x10, 8, 1)
        if case not in ('absent', 'qmi-failure'):
            tlvs += struct.pack('<BHI', 0x11, 4, int(case == 'ssc-failure'))
        reply = struct.pack('<BHHH', 2, tx, 0x20, len(tlvs)) + tlvs
        event = SSC.generate_report_large_indication(SSC.generate_protobuf_error_event(high, low, 4), 18)
        if case == 'early-130':
            send(event)
            time.sleep(0.1)
        send(reply)
        if case == 'late-130':
            time.sleep(0.1)
            send(event)


def run():
    with open(os.devnull, 'w') as sink, contextlib.redirect_stdout(sink):
        mock = Mock()
        process = multiprocessing.get_context('fork').Process(target=mock.start)
        process.start()
        try:
            result = subprocess.run(['qemu-aarch64', '-L', root, '-E', 'G_MESSAGES_DEBUG=all',
                                     '-E', f'LD_LIBRARY_PATH={build}/src', probe],
                                    stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                                    text=True, timeout=12)
        finally:
            process.terminate()
            process.join()
            del mock
    if result.returncode or 'BEGIN close' not in result.stdout:
        raise RuntimeError(result.stdout[-2000:])
    tail = result.stdout.split('BEGIN close', 1)[1]
    # Extract the actual client-side trace, preserving order wrt close_sync return.
    parts = []
    field = None
    for line in tail.splitlines():
        if 'type ' in line and ('"Result"' in line or '"Response"' in line):
            field = line.split('"')[1]
        elif 'translated =' in line and field:
            parts.append(field + '=' + line.split('translated = ')[1])
            field = None
        elif 'Message 130 for sensor' in line:
            parts.append('130')
        elif line.startswith('RETURN '):
            parts.append(line)
    print(case, ' -> '.join(parts), sep=': ', flush=True)
    return parts


for case in ('absent', 'success', 'qmi-failure', 'ssc-failure', 'early-130', 'late-130'):
    parts = run()
    if case == 'qmi-failure':
        assert len(parts) == 2 and parts[0].startswith('Result=FAILURE')
        assert parts[1].startswith('RETURN ok=0 error=QMI protocol error (3)')
        continue
    expected = ['Result=SUCCESS']
    if case != 'absent':
        expected.append('Response=1' if case == 'ssc-failure' else 'Response=0')
    expected.append('RETURN ok=1 error=none')
    if case == 'early-130':
        expected.insert(0, '130')
    if case == 'late-130':
        expected.append('130')
    assert parts == expected, (case, parts, expected)
