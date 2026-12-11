#!/usr/bin/env python3
"""aw88461 register access via /dev/i2c-N (raw I2C_RDWR, 8-bit reg / 16-bit value).

只做读或单次写；不重试。读写体例与 regmap-i2c 一致（写 1 字节寄存器号 + 2 字节大端值），
对得上 /sys/kernel/debug/regmap/9-0034/registers（reg 0x00 = 0x2308 = CHIP_ID）。

用法：
  aw88461-i2c.py read  <bus> <addr> <reg>[,<reg>...]
  aw88461-i2c.py write <bus> <addr> <reg> <value16>
  aw88461-i2c.py watch <bus> <addr> <reg> <count> <interval_ms>
"""
import ctypes
import fcntl
import sys
import time

I2C_RDWR = 0x0707


class i2c_msg(ctypes.Structure):
    _fields_ = [
        ("addr", ctypes.c_uint16),
        ("flags", ctypes.c_uint16),
        ("len", ctypes.c_uint16),
        ("buf", ctypes.POINTER(ctypes.c_uint8)),
    ]


class i2c_rdwr_ioctl_data(ctypes.Structure):
    _fields_ = [("msgs", ctypes.POINTER(i2c_msg)), ("nmsgs", ctypes.c_uint32)]


def _xfer(fd, addr, reg, rdlen=0, wdata=b"", rd_bufarr=None):
    wbuf = (ctypes.c_uint8 * (1 + len(wdata)))()
    wbuf[0] = reg
    for i, b in enumerate(wdata):
        wbuf[i + 1] = b
    msgs = []
    if rdlen == 0:
        msgs.append(i2c_msg(addr, 0, 1 + len(wdata), wbuf))
    else:
        if rd_bufarr is None:
            raise ValueError("read needs buffer")
        msgs.append(i2c_msg(addr, 0, 1 + len(wdata), wbuf))
        msgs.append(i2c_msg(addr, 1, rdlen, rd_bufarr))
    arr = (i2c_msg * len(msgs))(*msgs)
    data = i2c_rdwr_ioctl_data(arr, len(msgs))
    fcntl.ioctl(fd, I2C_RDWR, data)


def read_reg(fd, addr, reg):
    buf = (ctypes.c_uint8 * 2)()
    _xfer(fd, addr, reg, rdlen=2, rd_bufarr=buf)
    return (buf[0] << 8) | buf[1]


def write_reg(fd, addr, reg, value):
    _xfer(fd, addr, reg, wdata=bytes([(value >> 8) & 0xFF, value & 0xFF]))


def main():
    if len(sys.argv) < 5:
        print(__doc__)
        return 2
    cmd, bus, addr = sys.argv[1], int(sys.argv[2]), int(sys.argv[3], 0)
    import os
    fd = os.open(f"/dev/i2c-{bus}", os.O_RDWR)
    if cmd == "read":
        for r in sys.argv[4].split(","):
            reg = int(r, 0)
            print(f"{reg:#04x}: {read_reg(fd, addr, reg):#06x}")
    elif cmd == "write":
        reg, val = int(sys.argv[4], 0), int(sys.argv[5], 0)
        write_reg(fd, addr, reg, val)
        print(f"wrote {reg:#04x} = {val:#06x} (readback {read_reg(fd, addr, reg):#06x})")
    elif cmd == "watch":
        reg, count, iv = int(sys.argv[4], 0), int(sys.argv[5]), int(sys.argv[6])
        t0 = time.monotonic()
        for _ in range(count):
            print(f"{(time.monotonic() - t0) * 1000:8.1f} ms  {reg:#04x}: {read_reg(fd, addr, reg):#06x}")
            time.sleep(iv / 1000.0)
    else:
        print(__doc__)
        return 2
    return 0


if __name__ == "__main__":
    sys.exit(main())
