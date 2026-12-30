#!/usr/bin/env python3
"""QEMU mock cases for the SSC disable response (TLV 0x11) check.

Usage: python3 -B mock-disable.py BUILD QEMU_SYSROOT PROBE MODE [REPEATS]

MODE is 'new' (patched libssc) or 'old' (PR head 3b90734 negative control).
Only a host QRTR mock and qemu-aarch64 are used; no device access.
"""
import contextlib
import ctypes
import multiprocessing
import os
from pathlib import Path
import re
import runpy
import struct
import subprocess
import sys
import time

build, root, probe = (Path(s).resolve() for s in sys.argv[1:4])
mode = sys.argv[4]
repeats = int(sys.argv[5]) if len(sys.argv) > 5 else 1
assert mode in ('new', 'old')
server = runpy.run_path(str(build / 'mocking/ssc_server/ssc-server'))
SSC = server['SSC']

REQUEST_DISCOVER = 512
REQUEST_ATTRIBUTES = 1
REQUEST_ENABLE_CONTINUOUS = 513
REQUEST_ENABLE_ON_CHANGE = 514
REQUEST_DISABLE = 10

# Case: (qmi_result, response TLV value or None, extra behavior)
CASES = {
    'absent': dict(result=(0, 0), response=None),
    'success': dict(result=(0, 0), response=0),
    'ssc-failure': dict(result=(0, 0), response=1),
    'ssc-failure-7': dict(result=(0, 0), response=7),
    'qmi-failure': dict(result=(1, 3), response=None),
    'qmi-failure-response': dict(result=(1, 3), response=1),
    'early-130': dict(result=(0, 0), response=0, early_130=True),
    'late-130': dict(result=(0, 0), response=0, late_130=True),
    'early-130-failure': dict(result=(0, 0), response=1, early_130=True),
    'late-130-failure': dict(result=(0, 0), response=1, late_130=True),
    'duplicate-reply': dict(result=(0, 0), response=0, duplicate_reply=0),
    'duplicate-reply-failure': dict(result=(0, 0), response=1, duplicate_reply=0),
    'discovery-response-nonzero': dict(result=(0, 0), response=None, discovery_response=1),
    'enable-response-nonzero': dict(result=(0, 0), response=None, enable_response=1),
}


def control_reply(transaction_id, result=(0, 0), response=None):
    """QMI SSC Control output: Result TLV 0x02, Client ID 0x10, optional Response 0x11."""
    tlvs = struct.pack('<BHHH', 2, 4, *result) + struct.pack('<BHQ', 0x10, 8, 1)
    if response is not None:
        tlvs += struct.pack('<BHI', 0x11, 4, response)
    return struct.pack('<BHHH', 2, transaction_id, 0x20, len(tlvs)) + tlvs


class Mock(server['SSCMockingServer']):
    def __init__(self, case_name):
        super().__init__(0, False)
        self.case_name = case_name
        self.case = CASES[case_name]

    def _reply_msg(self, node, port, packet):
        if packet[0] != server['QMI_REQUEST']:
            return super()._reply_msg(node, port, packet)
        _, data, tx = SSC.parse_message_control_input(packet)
        msg, high, low = SSC.parse_protobuf_client_request(data)

        def send(buf):
            if self._qrtr.qrtr_sendto(self.sock, node, port, ctypes.c_char_p(buf), len(buf)):
                raise RuntimeError('QRTR send failed')

        if msg == REQUEST_DISCOVER:
            data_type = SSC.parse_protobuf_discovery_request(data)
            send(control_reply(tx, response=self.case.get('discovery_response')))
            response = SSC.generate_protobuf_discovery_response(data_type)
            send(SSC.generate_report_large_indication(response, tx))
            return

        if msg == REQUEST_ATTRIBUTES:
            send(control_reply(tx))
            response = SSC.generate_protobuf_attributes_response(high, low)
            send(SSC.generate_report_large_indication(response, tx))
            return

        if msg in (REQUEST_ENABLE_CONTINUOUS, REQUEST_ENABLE_ON_CHANGE):
            send(control_reply(tx, response=self.case.get('enable_response')))
            sample = SSC.generate_protobuf_sensor_measurement(high, low, 0)
            send(SSC.generate_report_large_indication(sample, 17))
            return

        if msg != REQUEST_DISABLE:
            return super()._reply_msg(node, port, packet)

        event = SSC.generate_report_large_indication(
            SSC.generate_protobuf_error_event(high, low, 4), 18)
        if self.case.get('early_130'):
            send(event)
            time.sleep(0.1)
        if self.case.get('duplicate_reply') is not None:
            # Send a first reply, then a second response for the same transaction.
            send(control_reply(tx, self.case['result'], self.case['response']))
            send(control_reply(tx, (0, 0), 0))
            return
        send(control_reply(tx, self.case['result'], self.case['response']))
        if self.case.get('late_130'):
            time.sleep(0.1)
            send(event)


def parse_tail(text):
    tail = text.split('BEGIN close', 1)[1]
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
    return parts


def run_case(case_name):
    with open(os.devnull, 'w') as sink, contextlib.redirect_stdout(sink):
        mock = Mock(case_name)
        process = multiprocessing.get_context('fork').Process(target=mock.start)
        process.start()
        try:
            result = subprocess.run(
                ['qemu-aarch64', '-L', root, '-E', 'G_MESSAGES_DEBUG=all',
                 '-E', 'G_DEBUG=fatal-criticals',
                 '-E', f'LD_LIBRARY_PATH={build}/src', probe],
                stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                text=True, timeout=12)
        finally:
            process.terminate()
            process.join()
            del mock
    if result.returncode or 'BEGIN close' not in result.stdout:
        raise RuntimeError(f'{case_name}: {result.stdout[-2000:]}')
    return parse_tail(result.stdout)


def expect_return(parts, ok, *, code=None, response=None, qmi_error=None,
                  position='end', max_elapsed_us=100000):
    returns = [p for p in parts if p.startswith('RETURN ')]
    assert len(returns) == 1, returns
    ret = returns[0]
    fields = dict(re.findall(r'(ok|domain|code|elapsed_us)=([^ ]+)', ret))
    assert fields['ok'] == str(int(ok)), ret
    if ok:
        assert fields['domain'] == 'none' and fields['code'] == '0', ret
        assert ret.endswith('error=none'), ret
    else:
        assert fields['domain'] != 'none' and fields['code'] != '0', ret
        if qmi_error is not None:
            assert fields['domain'] != 'ssc-client', ret
            assert f'QMI protocol error ({qmi_error})' in ret, ret
        else:
            assert fields['domain'] == 'ssc-client', ret
            assert fields['code'] == '2', ret
            assert f'response {response}' in ret, ret
    assert int(fields['elapsed_us']) < max_elapsed_us, ret
    return ret, fields


def assert_case(case_name, parts):
    """Expected client-visible order and close_sync result for this mode."""
    case = CASES[case_name]
    expected_prefix = []
    if case.get('early_130'):
        expected_prefix.append('130')
    expected_prefix.append('Result=FAILURE: Internal' if case['result'] != (0, 0)
                           else 'Result=SUCCESS')
    if case['response'] is not None:
        expected_prefix.append(f'Response={case["response"]}')
    if case.get('duplicate_reply') is not None:
        expected_prefix += ['Result=SUCCESS', 'Response=0']
    assert parts[:len(expected_prefix)] == expected_prefix, (case_name, parts, expected_prefix)

    qmi_failure = case['result'] != (0, 0)
    old_miss = mode == 'old' and case['response'] not in (None, 0)
    max_elapsed_us = 200000 if case.get('early_130') else 100000
    if qmi_failure:
        ret, _ = expect_return(parts, False, qmi_error=case['result'][1], max_elapsed_us=max_elapsed_us)
    elif old_miss:
        # Negative control: PR head ignores TLV 0x11 and returns TRUE.
        ret, _ = expect_return(parts, True, max_elapsed_us=max_elapsed_us)
    elif case['response'] not in (None, 0):
        ret, _ = expect_return(parts, False, response=case['response'], max_elapsed_us=max_elapsed_us)
    else:
        ret, _ = expect_return(parts, True, max_elapsed_us=max_elapsed_us)

    expected_tail = ['130'] if case.get('late_130') else []
    assert parts == expected_prefix + [ret] + expected_tail, (case_name, parts)
    return parts


def main():
    for repeat in range(repeats):
        print(f'run {repeat + 1} ({mode})', flush=True)
        for case_name in CASES:
            parts = run_case(case_name)
            assert_case(case_name, parts)
            print(f'{case_name}: ' + ' -> '.join(parts), flush=True)
    print(f'PASS mode={mode} cases={len(CASES)} repeats={repeats}', flush=True)


if __name__ == '__main__':
    main()
