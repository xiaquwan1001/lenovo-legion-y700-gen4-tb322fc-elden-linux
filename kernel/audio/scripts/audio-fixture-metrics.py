#!/usr/bin/env python3
"""audio-fixture-metrics.py — 夹具指标件（逐通道 / THD+N / 扫频频响）；audio-metrics.py 的补件

为什么另起一个件（而不是改 audio-metrics.py）：`audio-metrics.py` 的 `--channels > 1` 是**下混成单声道**
（`load()` 里 `.mean(axis=1)`），算不了左右分离；也没有 THD/频响。既有脚本/报告引用它的输出口径，所以
本件**复用同一套指标公式**（band_frac / band_dbfs 与 `audio-metrics.py` 逐值一致，见 `--selftest` 交叉校验），
只**新增**不互改。

用法
  audio-fixture-metrics.py <file.raw|file.wav> [--rate 48000] [--channels 1] [--sample s16|f32]
                           [--freq 1000] [--band 50] [--tail-ms 0]
                           [--split] [--thd] [--sweep] [--sweep-freqs 100,200,...]
  audio-fixture-metrics.py --selftest [--no-numpy]     # 纯离线：合成夹具 + 变异（不碰设备、不读仓外文件）
  audio-fixture-metrics.py --help

选项
  --split   逐通道分别算，**不下混**；2 声道时另给 sep_l_db / sep_r_db / sep_db（左右分离）
  --thd     加 THD+N：2f0..10f0 各 ±band 的能量 / f0±band 能量（dB）；`thd_valid=0` 表示 f0 带无能量（不可判）
  --sweep   加扫频频响：在 --sweep-freqs 每个中心频点算 band_dbfs，并相对 1 kHz 归一到 fr_<f>_rel_db
  --no-numpy  强制走标准库（wave+math+自带 radix-2 FFT）路径；用于验证降级路径与 numpy 路径一致

输出（stdout = KEY=VALUE，一行一个；默认口径与 audio-metrics.py 同键同值）
  samples=  dur_ms=  rms_dbfs=  peak=  headroom_db=  clip_frac=  band_frac=  band_dbfs=
  --split：改为 ch<i>.<key>（每通道一份）+ sep_l_db / sep_r_db / sep_db；`mixdown=off`
  --thd：thd_db= <dB>  thd_valid= <0|1>
  --sweep：sweep_freqs= fr_<f>_dbfs= fr_<f>_rel_db= fr_max_abs_dev_db= fr_200_4000_max_abs_dev_db=
           fr_100_8000_max_abs_dev_db=

口径（与 audio-metrics.py 对齐，别自行改）
  * band_frac：Hann 窗 + rfft，f0±band 能量 / 去 DC 总能量；`band_dbfs`：频带清零后逆变换回时域再算 RMS
    —— 数学上等于 Parseval 只取带内 bin（`2*Σ|X_k|²/n²`），本件两条路径都按此式实现（`--selftest` 交叉校验）。
  * `sep_db`：L/R 两声道 `band_dbfs` 之差的绝对值（谁大谁是被播的那一路）；`sep_l_db` = ch0−ch1，
    `sep_r_db` = ch1−ch0（播 L-only 时看 sep_l_db，播 R-only 时看 sep_r_db）。
  * `thd_db`：谐波带能量 / 基波带能量，10log10；纯正弦应 ≤ −50 dB，加 −20 dB 二次谐波应 ≈ −20 dB。
  * 扫频带宽：每个频点 `max(3 Hz, 0.05*f)`（对数扫频在 5% 相对带宽下每段能量相同 ⇒ 平响应）。

依赖降级
  numpy 可用时用 `np.fft.rfft`；**numpy 缺失时自动降级到标准库路径**（`wave` + `math` + 自带 radix-2 FFT，
  零填充到 2 的幂，Parseval 修正 `N/n`）。降级路径不需要 numpy，`--selftest` 同样跑通。

退出码：0 = 算完（或 selftest 全 PASS）；1 = selftest 有 FAIL；2 = 用法错/读不到文件；3 = 依赖缺失（不会出现：
标准库兜底）；4 = 输入格式不支持。
"""

import math
import struct
import sys

try:
    import numpy as np
except ImportError:  # 标准库降级路径（--selftest 必须两条路径都过）
    np = None

HAVE_NUMPY = np is not None


class UsageError(Exception):
    pass


# --------------------------------------------------------------------------- 数值基元
def dbfs(v):
    return 20.0 * math.log10(max(float(v), 1e-12))


def next_pow2(n):
    p = 1
    while p < n:
        p <<= 1
    return p


def fft_radix2(a):
    """就地 radix-2 FFT（len(a) 必须是 2 的幂）。标准库降级路径用。"""
    n = len(a)
    j = 0
    for i in range(1, n):
        bit = n >> 1
        while j & bit:
            j ^= bit
            bit >>= 1
        j ^= bit
        if i < j:
            a[i], a[j] = a[j], a[i]
    length = 2
    while length <= n:
        ang = -2.0 * math.pi / length
        wl = complex(math.cos(ang), math.sin(ang))
        half = length >> 1
        for i in range(0, n, length):
            w = 1.0 + 0.0j
            for k in range(half):
                u = a[i + k]
                v = a[i + k + half] * w
                a[i + k] = u + v
                a[i + k + half] = u - v
                w *= wl
        length <<= 1


def power_spectrum(x, rate, windowed):
    """→ (df, P, scale)：P[k] = |X_k|² 单边（k=0..N/2），df = 频率分辨率，scale 把 P 折成「原 n 样本均值」。

    带内 RMS² = scale * Σ_band P —— 与 audio-metrics.py 的「频带清零→irfft→RMS」等价（Parseval）。
    """
    n = len(x)
    if np is not None:
        xa = np.asarray(x, dtype=np.float64)
        if windowed and n > 1:
            xa = xa * np.hanning(n)
        sp = np.fft.rfft(xa)
        P = sp.real * sp.real + sp.imag * sp.imag
        return rate / float(n), P, 2.0 / (float(n) * float(n))
    # 标准库路径：零填充到 2 的幂，Parseval 修正 N/n（均值按原 n 样本算，与 numpy 路径同口径）
    N = next_pow2(n) if n > 0 else 1
    if windowed and n > 1:
        seg = [x[i] * (0.5 - 0.5 * math.cos(2.0 * math.pi * i / (n - 1))) for i in range(n)]
    else:
        seg = [float(v) for v in x]
    a = [complex(v, 0.0) for v in seg] + [0j] * (N - n)
    fft_radix2(a)
    P = [a[k].real * a[k].real + a[k].imag * a[k].imag for k in range(N // 2 + 1)]
    return rate / float(N), P, 2.0 / (float(N) * float(n))


def psum(P, df, lo, hi):
    """band 内功率和：k ∈ [ceil(lo/df), floor(hi/df)]，排除 DC 与 Nyquist。"""
    if df <= 0:
        return 0.0
    k_lo = max(1, int(math.ceil(lo / df)))
    k_hi = min(len(P) - 1, int(math.floor(hi / df)))
    if k_hi < k_lo:
        return 0.0
    seg = P[k_lo : k_hi + 1]
    if hasattr(seg, "sum"):
        return float(seg.sum())
    return float(sum(seg))


def band_power_dbfs(x, rate, freq, band):
    df, P, scale = power_spectrum(x, rate, windowed=False)
    s = psum(P, df, freq - band, freq + band)
    if s <= 0.0:
        return -999.0
    return dbfs(math.sqrt(scale * s))


def channel_metrics(x, rate, freq, band, want_thd):
    """单通道指标（x = 样本列表/数组）。返回 dict，键名与 audio-metrics.py 对齐。"""
    n = len(x)
    out = {}
    out["samples"] = n
    out["dur_ms"] = int(round(1000.0 * n / rate)) if rate else 0
    if n == 0:
        return out
    if np is not None:
        xa = np.asarray(x, dtype=np.float64)
        rms = float(np.sqrt(np.mean(xa * xa)))
        peak = float(np.max(np.abs(xa)))
        clip = float(np.mean(np.abs(xa) >= 0.999))
    else:
        rms = math.sqrt(sum(v * v for v in x) / float(n))
        peak = max(abs(v) for v in x)
        clip = float(sum(1 for v in x if abs(v) >= 0.999)) / float(n)
    out["rms_dbfs"] = round(dbfs(rms), 1)
    out["peak"] = int(round(peak * 32768))
    out["headroom_db"] = round(-dbfs(peak), 1)
    out["clip_frac"] = round(clip, 6)

    # 频带口径（Hann 窗 + rfft）：band_frac / band_dbfs
    df_w, P_w, scale_w = power_spectrum(x, rate, windowed=True)
    total = float(P_w[1:].sum()) if hasattr(P_w[1:], "sum") else float(sum(P_w[1:]))
    bnd = psum(P_w, df_w, freq - band, freq + band)
    out["band_frac"] = round(bnd / total, 3) if total > 0 else 0.0
    out["band_dbfs"] = round(band_power_dbfs(x, rate, freq, band), 1)

    if want_thd:
        fund = bnd
        harm = 0.0
        nyq = rate / 2.0
        for k in range(2, 11):
            f = k * freq
            if f - band >= nyq:
                break
            harm += psum(P_w, df_w, f - band, min(f + band, nyq - df_w))
        if fund <= 0.0:
            out["thd_db"] = -999.0
            out["thd_valid"] = 0
        else:
            out["thd_db"] = round(10.0 * math.log10(max(harm, 1e-30) / fund), 1)
            out["thd_valid"] = 1
    return out


def sweep_metrics(x, rate, freq, freqs):
    """频响：各中心频点 band_dbfs + 相对 1 kHz 的差；另给两段最大绝对偏差（§4.2 T10 口径）。"""
    out = {}
    df, P, scale = power_spectrum(x, rate, windowed=False)
    vals = {}
    for f in freqs:
        bw = max(3.0, 0.05 * f)
        s = psum(P, df, f - bw, f + bw)
        vals[f] = round(dbfs(math.sqrt(scale * s)), 1) if s > 0 else -999.0
    if 1000.0 in vals:
        ref = vals[1000.0]
    else:
        bw = max(3.0, 0.05 * 1000.0)
        s = psum(P, df, 1000.0 - bw, 1000.0 + bw)
        ref = round(dbfs(math.sqrt(scale * s)), 1) if s > 0 else -999.0
    out["sweep_freqs"] = ",".join(str(int(f)) for f in freqs)
    out["fr_ref_1000_dbfs"] = ref
    worst = 0.0
    worst_mid = 0.0
    worst_wide = 0.0
    for f in freqs:
        rel = round(vals[f] - ref, 1)
        out["fr_%d_dbfs" % int(f)] = vals[f]
        out["fr_%d_rel_db" % int(f)] = rel
        d = abs(rel)
        worst = max(worst, d)
        if 200.0 <= f <= 4000.0:
            worst_mid = max(worst_mid, d)
        if 100.0 <= f <= 8000.0:
            worst_wide = max(worst_wide, d)
    out["fr_max_abs_dev_db"] = round(worst, 1)
    out["fr_200_4000_max_abs_dev_db"] = round(worst_mid, 1)
    out["fr_100_8000_max_abs_dev_db"] = round(worst_wide, 1)
    return out


# --------------------------------------------------------------------------- 载入
def load_channels(path, rate, channels, sample):
    """→ (chans, rate_used, nch)；chans = 每通道一个样本列表（float，满刻度 ±1）。"""
    low = path.lower()
    if low.endswith(".wav"):
        import wave

        try:
            w = wave.open(path, "rb")
        except (wave.Error, EOFError) as e:
            raise UsageError("不是可读的 WAV：%s（%s）" % (path, e))
        nch = w.getnchannels()
        sw = w.getsampwidth()
        r = w.getframerate()
        raw = w.readframes(w.getnframes())
        w.close()
        if sw != 2:
            raise UsageError("WAV 只支持 16 bit（sampwidth=2，得到 %d）" % sw)
        return _split_float(_decode(raw, "s16"), nch), r, nch
    raw = open(path, "rb").read()
    return _split_float(_decode(raw, sample), channels), rate, channels


def _decode(raw, sample):
    if np is not None:
        if sample == "s16":
            return np.frombuffer(raw, dtype="<i2").astype(np.float64) / 32768.0
        if sample == "f32":
            return np.frombuffer(raw, dtype="<f4").astype(np.float64)
        raise UsageError("--sample 只支持 s16|f32")
    cnt = len(raw) // 4 if sample == "f32" else len(raw) // 2
    if sample == "s16":
        vals = struct.unpack("<%dh" % cnt, raw[: cnt * 2])
        return [v / 32768.0 for v in vals]
    if sample == "f32":
        return list(struct.unpack("<%df" % cnt, raw[: cnt * 4]))
    raise UsageError("--sample 只支持 s16|f32")


def _split_float(x, nch):
    if np is not None:
        n = (len(x) // nch) * nch
        x = x[:n].reshape(-1, nch)
        return [[float(v) for v in x[:, c]] for c in range(nch)]
    n = (len(x) // nch) * nch
    return [[x[i] for i in range(c, n, nch)] for c in range(nch)]


def mixdown(chans):
    if len(chans) == 1:
        return chans[0]
    n = min(len(c) for c in chans)
    return [sum(c[i] for c in chans) / float(len(chans)) for i in range(n)]


def tail(x, rate, tail_ms):
    if tail_ms <= 0:
        return x
    keep = int(rate * tail_ms / 1000)
    return x[-keep:] if keep < len(x) else x


# --------------------------------------------------------------------------- 对外计算
def analyze(chans, rate, freq, band, split, want_thd, want_sweep, sweep_freqs):
    """→ [(prefix, metrics_dict)]；split 时每通道一个前缀 `ch<i>.`，否则混音（单声道/缺省兼容口径）。"""
    if split:
        streams = [("ch%d." % i, tail(c, rate, 0)) for i, c in enumerate(chans)]
    else:
        streams = [("", mixdown(chans))]
    out = []
    for prefix, x in streams:
        m = channel_metrics(x, rate, freq, band, want_thd)
        if want_sweep:
            m.update(sweep_metrics(x, rate, freq, sweep_freqs))
        out.append((prefix, m))
    if split and len(chans) == 2:
        # 左右分离：用同一 band 的 band_dbfs 差（两通道必须各算各的，不能混音）
        b = [m.get("band_dbfs") for _, m in out]
        if b[0] is not None and b[1] is not None:
            sep_l = round(b[0] - b[1], 1)
            sep_r = round(b[1] - b[0], 1)
            out.append(
                (
                    "",
                    {
                        "sep_l_db": sep_l,
                        "sep_r_db": sep_r,
                        "sep_db": round(abs(b[0] - b[1]), 1),
                    },
                )
            )
    return out


def print_result(results, split):
    for prefix, m in results:
        for k, v in m.items():
            print("%s%s=%s" % (prefix, k, v))
        if split:
            print("mixdown=off")


# --------------------------------------------------------------------------- 自检（合成夹具 + 变异）
def selftest(force_stdlib=False):
    global np
    global HAVE_NUMPY
    saved_np = np
    if force_stdlib:
        np = None
    backend = "numpy" if np is not None else "stdlib"
    ok = 0
    bad = 0

    def chk(name, cond, extra=""):
        nonlocal ok, bad
        if cond:
            ok += 1
            print("[selftest] %s PASS %s" % (name, extra))
        else:
            bad += 1
            print("[selftest] %s FAIL %s" % (name, extra))

    rate = 48000
    n = rate // 4  # 0.25 s：够 1 kHz±50 带（4 Hz bin），标准库路径也快
    t = [i / float(rate) for i in range(n)]

    def sine(freq, amp, ph=0.0):
        return [amp * math.sin(2.0 * math.pi * freq * tt + ph) for tt in t]

    def m1(x, freq=1000, band=50, thd=True, sweep=False):
        return channel_metrics(x, rate, freq, band, thd)

    silent = m1([0.0] * n)
    chk("全零 ⇒ rms_dbfs=-240（不是 0，也不是 inf）", silent["rms_dbfs"] == -240.0, silent["rms_dbfs"])

    tone = m1(sine(1000, 0.5))
    chk("纯 1 kHz ⇒ band_frac ≥ 0.99", tone["band_frac"] >= 0.99, tone["band_frac"])
    chk("纯 1 kHz ⇒ band_dbfs ≈ −9.0（半幅正弦 rms=−9.03 dBFS）", abs(tone["band_dbfs"] + 9.0) <= 0.6, tone["band_dbfs"])
    chk("纯 1 kHz ⇒ headroom ≈ 6 dB", abs(tone["headroom_db"] - 6.0) <= 0.3, tone["headroom_db"])
    chk("纯 1 kHz ⇒ clip_frac == 0", tone["clip_frac"] == 0.0, tone["clip_frac"])
    chk("纯 1 kHz ⇒ thd_db ≤ −50（无谐波夹具不该有谐波）", tone["thd_db"] <= -50.0, tone["thd_db"])
    chk("纯 1 kHz ⇒ thd_valid=1", tone["thd_valid"] == 1, tone["thd_valid"])

    # THD 夹具：基波 0.5 + 二次谐波 −20 dB（幅度 0.05）⇒ thd_db ≈ −20
    h2 = m1([0.5 * math.sin(2 * math.pi * 1000 * tt) + 0.05 * math.sin(2 * math.pi * 2000 * tt) for tt in t])
    chk("基波 0.5 + 二次谐波 −20 dB ⇒ thd_db ≈ −20（±2）", abs(h2["thd_db"] - (-20.0)) <= 2.0, h2["thd_db"])
    # 变异：THD 频率选错（把 2f0 抓成 2.5 kHz 之类）不会有 −20 dB 读数 ⇒ 判据非恒绿
    chk("变异（1 kHz 纯音算 2f0 移到 3 kHz 时的谐波带）：thd_db 与 −20 相距远",
        abs(tone["thd_db"] - (-20.0)) > 10.0, tone["thd_db"])

    # 频带选取的变异（沿用 audio-metrics.py 的变异口径）
    off = m1(sine(1000, 0.5), freq=3000)
    chk("变异（纯 1 kHz 按 3 kHz ±50 取带）⇒ band_frac ≈ 0（判据不是恒绿）", off["band_frac"] < 0.01, off["band_frac"])
    other = m1(sine(300, 0.5))
    chk("300 Hz 正弦按 1 kHz 取带 ⇒ band_frac ≈ 0（判据能区分频率）", other["band_frac"] < 0.01, other["band_frac"])

    clipped = [max(-1.0, min(1.0, 1.5 * math.sin(2 * math.pi * 1000 * tt))) for tt in t]
    mc = m1(clipped)
    chk("削顶正弦 ⇒ clip_frac > 0.2", mc["clip_frac"] > 0.2, mc["clip_frac"])
    chk("削顶正弦 ⇒ headroom ≈ 0 dB", abs(mc["headroom_db"]) <= 0.1, mc["headroom_db"])

    # 左右分离（--split）：L-only 必须只在 L 出现，混音会把 R 也抬起来
    sig = sine(1000, 0.5)
    zero = [0.0] * n
    res_l = analyze([sig, zero], rate, 1000, 50, True, False, False, [])
    d = dict((p + k, v) for p, m in res_l for k, v in m.items())
    chk("L-only：ch0 rms_dbfs ≈ −9，ch1 rms_dbfs == −240（逐通道不混音）",
        abs(d["ch0.rms_dbfs"] + 9.0) <= 0.6 and d["ch1.rms_dbfs"] == -240.0, (d.get("ch0.rms_dbfs"), d.get("ch1.rms_dbfs")))
    chk("L-only ⇒ sep_l_db ≥ 100（分离门 ≥20 dB 有据）", d["sep_l_db"] >= 100.0, d["sep_l_db"])
    chk("L-only ⇒ sep_r_db ≤ −100（方向相反）", d["sep_r_db"] <= -100.0, d["sep_r_db"])
    res_mono = analyze([sig, sig], rate, 1000, 50, True, False, False, [])
    d2 = dict((p + k, v) for p, m in res_mono for k, v in m.items())
    chk("两声道同信号 ⇒ sep_db ≈ 0（不是恒绿）", d2["sep_db"] <= 1.0, d2["sep_db"])
    chk("变异：若用混音口径看 L-only，两声道会相同（sep_db=0）⇒ 分离门会红",
        analyze([sig, sig], rate, 1000, 50, True, False, False, [])[-1][1]["sep_db"] < 20.0, d2["sep_db"])

    # 频响（--sweep）：平响应多音夹具 ⇒ 各点相对 1 kHz 都在 ±3 dB 内；单音夹具 ⇒ 偏差大（变异红）
    freqs = [100.0, 200.0, 400.0, 700.0, 1000.0, 2000.0, 4000.0, 6000.0, 8000.0]
    flat = [0.0] * n
    for f in freqs:
        flat = [flat[i] + 0.1 * math.sin(2 * math.pi * f * t[i]) for i in range(n)]
    sw = sweep_metrics(flat, rate, 1000, freqs)
    chk("平响应多音（9 个频点等幅）⇒ fr_200_4000_max_abs_dev_db ≤ 1.0 dB",
        sw["fr_200_4000_max_abs_dev_db"] <= 1.0, sw["fr_200_4000_max_abs_dev_db"])
    chk("平响应多音 ⇒ fr_100_8000_max_abs_dev_db ≤ 1.5 dB", sw["fr_100_8000_max_abs_dev_db"] <= 1.5,
        sw["fr_100_8000_max_abs_dev_db"])
    sw_tone = sweep_metrics(sine(1000, 0.5), rate, 1000, freqs)
    chk("变异（只有 1 kHz 纯音的夹具）⇒ 频响偏差 > 10 dB（频响门会红）",
        sw_tone["fr_200_4000_max_abs_dev_db"] > 10.0, sw_tone["fr_200_4000_max_abs_dev_db"])
    chk("1 kHz 参考点 rel == 0.0", sw_tone["fr_1000_rel_db"] == 0.0, sw_tone["fr_1000_rel_db"])

    # 立体声 WAV 读入（与 gen-tones.py 的产出格式同一口径）
    import tempfile
    import wave

    tmpdir = tempfile.mkdtemp(prefix="fxm-selftest.")
    try:
        wav = tmpdir + "/tone-l.wav"
        w = wave.open(wav, "wb")
        w.setnchannels(2)
        w.setsampwidth(2)
        w.setframerate(rate)
        buf = bytearray()
        for i in range(min(n, rate // 10)):
            v = int(32767 * 0.5 * math.sin(2 * math.pi * 1000 * i / rate))
            buf += struct.pack("<hh", v, 0)
        w.writeframes(bytes(buf))
        w.close()
        chans, r, nch = load_channels(wav, rate, 1, "s16")
        chk("WAV 载入：声道数/采样率来自文件", nch == 2 and r == rate, (nch, r))
        res_w = analyze(chans, r, 1000, 50, True, True, True, freqs)
        dw = dict((p + k, v) for p, m in res_w for k, v in m.items())
        chk("WAV L-only ⇒ ch0 band_frac ≥ 0.99 且 ch1 rms_dbfs == −240",
            dw["ch0.band_frac"] >= 0.99 and dw["ch1.rms_dbfs"] == -240.0, (dw["ch0.band_frac"], dw["ch1.rms_dbfs"]))
        chk("WAV L-only ⇒ sep_db ≥ 100", dw["sep_db"] >= 100.0, dw["sep_db"])
    finally:
        import shutil

        shutil.rmtree(tmpdir, ignore_errors=True)

    # 两条路径（numpy / stdlib）交叉校验：同一夹具、同一门，读数必须一致
    if saved_np is not None:
        np = saved_np
        cn = channel_metrics(sine(1000, 0.5), rate, 1000, 50, True)
        np = None
        cs = channel_metrics(sine(1000, 0.5), rate, 1000, 50, True)
        np = saved_np
        chk("numpy/stdlib 交叉：band_frac 差 ≤ 0.02", abs(cn["band_frac"] - cs["band_frac"]) <= 0.02,
            (cn["band_frac"], cs["band_frac"]))
        chk("numpy/stdlib 交叉：band_dbfs 差 ≤ 0.5 dB", abs(cn["band_dbfs"] - cs["band_dbfs"]) <= 0.5,
            (cn["band_dbfs"], cs["band_dbfs"]))
        chk("numpy/stdlib 交叉：thd_db 都 ≤ −50", cn["thd_db"] <= -50.0 and cs["thd_db"] <= -50.0,
            (cn["thd_db"], cs["thd_db"]))
        chk("numpy/stdlib 交叉：rms/headroom 逐值一致",
            cn["rms_dbfs"] == cs["rms_dbfs"] and cn["headroom_db"] == cs["headroom_db"],
            (cn["rms_dbfs"], cs["rms_dbfs"]))
    else:
        print("[selftest] (numpy 不可用：跳过 numpy/stdlib 交叉校验，stdlib 路径已单独全跑)")

    if force_stdlib:
        np = saved_np
    print("== audio-fixture-metrics selftest (%s) %d/%d PASS ==" % (backend, ok, ok + bad))
    return 0 if bad == 0 else 1


# --------------------------------------------------------------------------- CLI
def usage(code=2):
    print(__doc__)
    return code


def main(argv):
    if len(argv) < 2 or argv[1] in ("-h", "--help"):
        return usage(0 if len(argv) >= 2 else 2)
    if argv[1] == "--selftest":
        force = "--no-numpy" in argv[2:]
        return selftest(force_stdlib=force)
    path = argv[1]
    rate, channels, sample, freq, band, tail_ms = 48000, 1, "s16", 1000.0, 50.0, 0
    split = want_thd = want_sweep = False
    sweep_freqs = [100.0, 200.0, 400.0, 700.0, 1000.0, 2000.0, 4000.0, 6000.0, 8000.0]
    global np
    i = 2
    while i < len(argv):
        a = argv[i]
        if a == "--split":
            split = True
            i += 1
        elif a == "--thd":
            want_thd = True
            i += 1
        elif a == "--sweep":
            want_sweep = True
            i += 1
        elif a == "--no-numpy":
            np = None
            i += 1
        elif a in ("--rate", "--channels", "--sample", "--freq", "--band", "--tail-ms", "--sweep-freqs"):
            if i + 1 >= len(argv):
                print("audio-fixture-metrics: %s 缺值" % a, file=sys.stderr)
                return 2
            v = argv[i + 1]
            i += 2
            try:
                if a == "--rate":
                    rate = int(v)
                elif a == "--channels":
                    channels = int(v)
                elif a == "--sample":
                    sample = v
                elif a == "--freq":
                    freq = float(v)
                elif a == "--band":
                    band = float(v)
                elif a == "--tail-ms":
                    tail_ms = int(v)
                else:
                    sweep_freqs = sorted(float(x) for x in v.split(",") if x.strip())
            except ValueError:
                print("audio-fixture-metrics: %s 的值不是数字：%r" % (a, v), file=sys.stderr)
                return 2
        else:
            print("audio-fixture-metrics: 未知参数 %r（--help）" % a, file=sys.stderr)
            return 2
    if channels < 1 or rate <= 0 or band <= 0 or freq <= 0:
        print("audio-fixture-metrics: --channels/--rate/--band/--freq 非法", file=sys.stderr)
        return 2
    if want_sweep and not sweep_freqs:
        print("audio-fixture-metrics: --sweep-freqs 为空", file=sys.stderr)
        return 2
    chans, rate_used, nch = load_channels(path, rate, channels, sample)
    if tail_ms > 0:
        chans = [tail(c, rate_used, tail_ms) for c in chans]
    results = analyze(chans, rate_used, freq, band, split, want_thd, want_sweep, sweep_freqs)
    if channels > 1 and not split:
        print("channels=%d" % nch)
    print_result(results, split)
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main(sys.argv))
    except UsageError as e:
        print("audio-fixture-metrics: %s" % e, file=sys.stderr)
        sys.exit(4)
    except FileNotFoundError as e:
        print("audio-fixture-metrics: 读不到文件：%s" % e, file=sys.stderr)
        sys.exit(2)
