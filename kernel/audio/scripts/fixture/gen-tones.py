#!/usr/bin/env python3
"""gen-tones.py — 夹具信号件确定性生成器（48 kHz / 立体声 / 16 bit WAV）

为什么单独生成而不是每次现写：夹具的正/阴性对照要**可复现**——同一 kind 每次产出**逐字节相同**的 WAV
（`--selftest` 就断言这一点），证据目录里才敢拿 sha256 当「这次注入的就是那件」。

用法
  gen-tones.py --kind <kind> --out <file.wav> [--rate 48000] [--ms 2000] [--amp 0.5] [--freq 1000]
               [--channels 2] [--seed 7] [--f-start 100] [--f-end 8000]
  gen-tones.py --all <dir>        # 写标准 6 件（tone1k/sweep/silence/tone1k-L/tone1k-R/noise）+ SHA256SUMS.txt
  gen-tones.py --list             # 列出 kind
  gen-tones.py --selftest         # 离线自检（确定性 + 波形属性；不碰设备）

kind
  tone1k      双声道 1 kHz 正弦（默认幅度 0.5 = −6 dBFS 峰值）
  tone1k-L    仅左声道 1 kHz（右声道全零）→ 左右分离/错通道对照
  tone1k-R    仅右声道 1 kHz（左声道全零）
  sweep       对数扫频 100 Hz→8 kHz（相位连续：φ(t)=2π·f0·T/ln(f1/f0)·((f1/f0)^(t/T)−1)）
  silence     全零（阴性对照：静音注入）
  noise       确定性白噪声（自带 xorshift64 LCG，**不用** random/numpy 以免跨版本漂移）
  clip        1 kHz 幅度 1.5 后硬削到 ±1.0（削顶夹具）
  harmonic    1 kHz 幅度 0.5 + 二次谐波 −20 dB（THD 夹具）

确定性
  * 采样值 = `int(round(32767*amp*sin(...)))`，全部用整数/浮点固定运算，无随机库版本依赖。
  * 噪声用 xorshift64 线性同余（seed 默认 7），逐样本均匀分布 U[−amp, +amp]。
  * 写盘用 `wave` + `array('h')`（必要时 byteswap），同机多次/跨机同架构逐字节一致。

退出码：0 成功；1 selftest FAIL；2 用法错。
"""

import array
import hashlib
import math
import os
import struct
import sys
import wave

RATE_DEFAULT = 48000
MS_DEFAULT = 2000
AMP_DEFAULT = 0.5
FREQ_DEFAULT = 1000.0
SEED_DEFAULT = 7
FSTART_DEFAULT = 100.0
FEND_DEFAULT = 8000.0

KINDS = ("tone1k", "tone1k-L", "tone1k-R", "sweep", "silence", "noise", "clip", "harmonic")
STANDARD_SET = ("tone1k", "sweep", "silence", "tone1k-L", "tone1k-R", "noise")


class UsageError(Exception):
    pass


def _q(v):
    """浮点 → int16（饱和）。"""
    iv = int(round(v * 32767.0))
    return -32768 if iv < -32768 else (32767 if iv > 32767 else iv)


def _xorshift64(state):
    """确定性伪随机（返回 (新状态, 0..1 均匀样本)）。"""
    x = state & 0xFFFFFFFFFFFFFFFF
    x ^= (x << 13) & 0xFFFFFFFFFFFFFFFF
    x ^= x >> 7
    x ^= (x << 17) & 0xFFFFFFFFFFFFFFFF
    return x, (x >> 11) / float(1 << 53)


def samples_for(kind, rate, n, amp, freq, f_start, f_end, seed, channel):
    """生成单声道样本（int16 列表）。channel ∈ {0=左, 1=右}。"""
    out = []
    if kind == "silence":
        return [0] * n
    if kind == "tone1k":
        for i in range(n):
            out.append(_q(amp * math.sin(2.0 * math.pi * freq * i / rate)))
        return out
    if kind in ("tone1k-L", "tone1k-R"):
        want = 0 if kind == "tone1k-L" else 1
        if channel != want:
            return [0] * n
        for i in range(n):
            out.append(_q(amp * math.sin(2.0 * math.pi * freq * i / rate)))
        return out
    if kind == "clip":
        for i in range(n):
            v = 1.5 * math.sin(2.0 * math.pi * freq * i / rate)
            out.append(_q(max(-1.0, min(1.0, v))))
        return out
    if kind == "harmonic":
        h2 = amp * 0.1  # 相对基波 −20 dB
        for i in range(n):
            out.append(
                _q(
                    amp * math.sin(2.0 * math.pi * freq * i / rate)
                    + h2 * math.sin(2.0 * math.pi * 2.0 * freq * i / rate)
                )
            )
        return out
    if kind == "sweep":
        t_total = n / float(rate)
        k = math.log(f_end / f_start)
        for i in range(n):
            t = i / float(rate)
            phase = 2.0 * math.pi * f_start * t_total / k * (math.exp(t / t_total * k) - 1.0)
            out.append(_q(amp * math.sin(phase)))
        return out
    if kind == "noise":
        # 每声道用不同初值（左右不相关），但都确定
        st = (seed * 6364136223846793005 + 1442695040888963407 + channel * 0x9E3779B97F4A7C15) & 0xFFFFFFFFFFFFFFFF
        if st == 0:
            st = 1
        for _ in range(n):
            st, u = _xorshift64(st)
            out.append(_q(amp * (2.0 * u - 1.0)))
        return out
    raise UsageError("未知 kind：%s（--list）" % kind)


def write_wav(path, rate, channels, left, right):
    """把 L/R 两个 int16 列表按 `channels`（1 或 2）写成 16 bit WAV（确定性字节）。"""
    frames = len(left)
    ch = array.array("h")
    if channels == 1:
        ch.extend(left)
    else:
        for i in range(frames):
            ch.append(left[i])
            ch.append(right[i])
    if sys.byteorder == "big":
        ch.byteswap()
    w = wave.open(path, "wb")
    try:
        w.setnchannels(channels)
        w.setsampwidth(2)
        w.setframerate(rate)
        w.writeframes(ch.tobytes())
    finally:
        w.close()


def generate(kind, out, rate=RATE_DEFAULT, ms=MS_DEFAULT, amp=AMP_DEFAULT, freq=FREQ_DEFAULT,
             channels=2, seed=SEED_DEFAULT, f_start=FSTART_DEFAULT, f_end=FEND_DEFAULT):
    if kind not in KINDS:
        raise UsageError("未知 kind：%s（--list）" % kind)
    if channels not in (1, 2):
        raise UsageError("--channels 只支持 1|2")
    if rate <= 0 or ms <= 0:
        raise UsageError("--rate/--ms 必须为正")
    n = int(rate * ms / 1000)
    left = samples_for(kind, rate, n, amp, freq, f_start, f_end, seed, 0)
    right = samples_for(kind, rate, n, amp, freq, f_start, f_end, seed, 1)
    d = os.path.dirname(os.path.abspath(out))
    if d and not os.path.isdir(d):
        os.makedirs(d, exist_ok=True)
    write_wav(out, rate, channels, left, right)
    return n, sha256_file(out)


def sha256_file(path):
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for blk in iter(lambda: f.read(65536), b""):
            h.update(blk)
    return h.hexdigest()


def gen_all(outdir, **kw):
    if not os.path.isdir(outdir):
        os.makedirs(outdir, exist_ok=True)
    lines = []
    for kind in STANDARD_SET:
        path = os.path.join(outdir, kind + ".wav")
        n, sha = generate(kind, path, **kw)
        lines.append("%s  %s.wav" % (sha, kind))
        print("wrote %s frames=%d sha256=%s" % (path, n, sha))
    sums = os.path.join(outdir, "SHA256SUMS.txt")
    with open(sums, "w") as f:
        f.write("\n".join(lines) + "\n")
    print("wrote %s" % sums)
    return 0


# --------------------------------------------------------------------------- 自检
def _wav_read(path):
    w = wave.open(path, "rb")
    nch, sw, r = w.getnchannels(), w.getsampwidth(), w.getframerate()
    raw = w.readframes(w.getnframes())
    w.close()
    if sw != 2:
        raise UsageError("自检只读 16 bit WAV")
    vals = struct.unpack("<%dh" % (len(raw) // 2), raw)
    chans = [[vals[i] for i in range(c, len(vals), nch)] for c in range(nch)]
    return chans, r, nch


def _zcr_freq(x, rate):
    """过零率估频（粗估，足够区分 100 Hz vs 1 kHz vs 8 kHz）。"""
    if not x:
        return 0.0
    crossings = 0
    prev = x[0]
    for v in x[1:]:
        if (prev < 0 and v >= 0) or (prev >= 0 and v < 0):
            crossings += 1
        prev = v
    return crossings / 2.0 / (len(x) / float(rate))


def selftest():
    import shutil
    import tempfile

    ok = 0
    bad = 0

    def chk(name, cond, extra=""):
        nonlocal ok, bad
        if cond:
            ok += 1
            print("[gen-tones selftest] %s PASS %s" % (name, extra))
        else:
            bad += 1
            print("[gen-tones selftest] %s FAIL %s" % (name, extra))

    tmp = tempfile.mkdtemp(prefix="gen-tones-selftest.")
    try:
        # ① 确定性：同一 kind 两次产出逐字节相同（跨调用、跨目录）
        a = os.path.join(tmp, "a.wav")
        b = os.path.join(tmp, "sub", "b.wav")
        _, sa = generate("tone1k", a, ms=500)
        _, sb = generate("tone1k", b, ms=500)
        chk("确定性：tone1k 两次生成 sha256 相同", sa == sb, sa[:16])

        # ② 标准 6 件 + SHA256SUMS.txt，重跑幂等
        d1 = os.path.join(tmp, "s1")
        d2 = os.path.join(tmp, "s2")
        gen_all(d1, ms=500)
        gen_all(d2, ms=500)
        sums1 = open(os.path.join(d1, "SHA256SUMS.txt")).read()
        sums2 = open(os.path.join(d2, "SHA256SUMS.txt")).read()
        chk("确定性：--all 两次清单逐字节相同", sums1 == sums2, len(sums1.splitlines()))
        chk("标准集齐 6 件", len(sums1.splitlines()) == 6, len(sums1.splitlines()))

        # ③ 波形属性
        chans, rate, nch = _wav_read(os.path.join(d1, "tone1k.wav"))
        chk("tone1k：立体声/48 kHz", nch == 2 and rate == 48000, (nch, rate))
        peak = max(abs(v) for v in chans[0])
        chk("tone1k：峰值 ≈ 16383（0.5×32767）", abs(peak - 16383) <= 2, peak)
        f = _zcr_freq(chans[0], rate)
        chk("tone1k：过零估值 ≈ 1 kHz", abs(f - 1000.0) <= 25.0, round(f, 1))

        l_ch, _, _ = _wav_read(os.path.join(d1, "tone1k-L.wav"))
        chk("tone1k-L：右声道全零、左声道非零",
            max(abs(v) for v in l_ch[1]) == 0 and max(abs(v) for v in l_ch[0]) > 16000,
            (max(abs(v) for v in l_ch[0]), max(abs(v) for v in l_ch[1])))
        r_ch, _, _ = _wav_read(os.path.join(d1, "tone1k-R.wav"))
        chk("tone1k-R：左声道全零、右声道非零",
            max(abs(v) for v in r_ch[0]) == 0 and max(abs(v) for v in r_ch[1]) > 16000,
            (max(abs(v) for v in r_ch[0]), max(abs(v) for v in r_ch[1])))

        sil, _, _ = _wav_read(os.path.join(d1, "silence.wav"))
        chk("silence：全零", max(abs(v) for v in sil[0]) == 0 and max(abs(v) for v in sil[1]) == 0)

        sw, _, _ = _wav_read(os.path.join(d1, "sweep.wav"))
        seg = int(rate * 0.1)
        f_begin = _zcr_freq(sw[0][:seg], rate)
        # 末段用 30 ms 窗：扫频末段仍在快速上升，窗太长会把 8 kHz 平均成 5 kHz（过零估值是窗内平均）
        f_end = _zcr_freq(sw[0][-int(rate * 0.03) :], rate)
        chk("sweep：起点 ≈ 100 Hz（±60）", abs(f_begin - 100.0) <= 60.0, round(f_begin, 1))
        chk("sweep：终点 ≈ 8 kHz（±1.5 kHz）", abs(f_end - 8000.0) <= 1500.0, round(f_end, 1))
        chk("sweep：末段频率远高于首段（真的是扫频不是纯音）", f_end > f_begin * 10.0, (round(f_begin, 1), round(f_end, 1)))

        ns, _, _ = _wav_read(os.path.join(d1, "noise.wav"))
        chk("noise：非零且左右不同（独立种子）", ns[0] != ns[1] and max(abs(v) for v in ns[0]) > 1000,
            max(abs(v) for v in ns[0]))
        chk("noise：过零率很高（宽带信号）", _zcr_freq(ns[0], rate) > 4000.0, round(_zcr_freq(ns[0], rate), 1))

        # ④ 与指标件的交叉校验（文件在隔壁 lab；不在就跳过，失败即红）
        metrics = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "audio-fixture-metrics.py")
        if os.path.isfile(metrics):
            import subprocess

            out = subprocess.run(
                [sys.executable, metrics, os.path.join(d1, "tone1k.wav"), "--channels", "1", "--split", "--thd"],
                capture_output=True, text=True, timeout=60)
            kv = dict(line.split("=", 1) for line in out.stdout.split() if "=" in line)
            chk("与 audio-fixture-metrics.py 交叉：WAV tone1k band_frac ≥ 0.99",
                out.returncode == 0 and float(kv.get("ch0.band_frac", 0)) >= 0.99, kv.get("ch0.band_frac"))
            out2 = subprocess.run(
                [sys.executable, metrics, os.path.join(d1, "noise.wav"), "--channels", "1"],
                capture_output=True, text=True, timeout=60)
            kv2 = dict(line.split("=", 1) for line in out2.stdout.split() if "=" in line)
            chk("与 audio-fixture-metrics.py 交叉：noise band_frac < 0.6（不是 1 kHz 带）",
                out2.returncode == 0 and float(kv2.get("band_frac", 1)) < 0.6, kv2.get("band_frac"))
            out3 = subprocess.run(
                [sys.executable, metrics, os.path.join(d1, "sweep.wav"), "--channels", "1", "--sweep"],
                capture_output=True, text=True, timeout=60)
            kv3 = dict(line.split("=", 1) for line in out3.stdout.split() if "=" in line)
            chk("与 audio-fixture-metrics.py 交叉：对数扫频频响在 ±3 dB 内（§4.2 T10）",
                out3.returncode == 0 and float(kv3.get("fr_200_4000_max_abs_dev_db", 99)) <= 3.0,
                kv3.get("fr_200_4000_max_abs_dev_db"))
        else:
            print("[gen-tones selftest] (找不到 %s：跳过交叉校验)" % metrics)

        # ⑤ 用法错要能被抓住（未知 kind）
        try:
            generate("no-such-kind", os.path.join(tmp, "x.wav"), ms=100)
            chk("未知 kind ⇒ UsageError", False)
        except UsageError:
            chk("未知 kind ⇒ UsageError", True)
    finally:
        shutil.rmtree(tmp, ignore_errors=True)

    print("== gen-tones selftest %d/%d PASS ==" % (ok, ok + bad))
    return 0 if bad == 0 else 1


def usage(code=2):
    print(__doc__)
    return code


def main(argv):
    if len(argv) < 2 or argv[1] in ("-h", "--help"):
        return usage(0 if len(argv) >= 2 else 2)
    if argv[1] == "--list":
        print("\n".join(KINDS))
        return 0
    if argv[1] == "--selftest":
        return selftest()
    kind = None
    out = None
    all_dir = None
    rate, ms, amp, freq, channels, seed = RATE_DEFAULT, MS_DEFAULT, AMP_DEFAULT, FREQ_DEFAULT, 2, SEED_DEFAULT
    f_start, f_end = FSTART_DEFAULT, FEND_DEFAULT
    i = 1
    while i < len(argv):
        a = argv[i]
        if a == "--all":
            if i + 1 >= len(argv):
                raise UsageError("--all 缺目录")
            all_dir = argv[i + 1]
            i += 2
            continue
        if a in ("--kind", "--out", "--rate", "--ms", "--amp", "--freq", "--channels", "--seed", "--f-start", "--f-end"):
            if i + 1 >= len(argv):
                raise UsageError("%s 缺值" % a)
            v = argv[i + 1]
            i += 2
            try:
                if a == "--kind":
                    kind = v
                elif a == "--out":
                    out = v
                elif a == "--rate":
                    rate = int(v)
                elif a == "--ms":
                    ms = int(v)
                elif a == "--amp":
                    amp = float(v)
                elif a == "--freq":
                    freq = float(v)
                elif a == "--channels":
                    channels = int(v)
                elif a == "--seed":
                    seed = int(v)
                elif a == "--f-start":
                    f_start = float(v)
                else:
                    f_end = float(v)
            except ValueError:
                raise UsageError("%s 的值不是数字：%r" % (a, v))
            continue
        raise UsageError("未知参数 %r（--help）" % a)
    kw = dict(rate=rate, ms=ms, amp=amp, freq=freq, channels=channels, seed=seed, f_start=f_start, f_end=f_end)
    if all_dir:
        return gen_all(all_dir, **kw)
    if not kind or not out:
        raise UsageError("需要 --kind 与 --out，或 --all <dir>")
    n, sha = generate(kind, out, **kw)
    print("wrote %s kind=%s frames=%d sha256=%s" % (out, kind, n, sha))
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main(sys.argv))
    except UsageError as e:
        print("gen-tones: %s" % e, file=sys.stderr)
        sys.exit(2)
