#!/usr/bin/env python3
"""audio-metrics.py — 把裸 PCM 录音算成可判的声学指标（T80 真空⑤「听见」的机器代理）

为什么单列一个件（而不是塞进 shell 里）：判据要能离线自证（合成夹具：静音 / 纯 1 kHz / 纯音+噪声
/ 全零 / 削顶），而 shell 里塞 numpy 只会把它变成不可测。

用法
  kernel/audio/scripts/audio-metrics.py <file.raw> [--rate 48000] [--channels 1] [--sample s16|f32]
                                   [--freq 1000] [--band 50] [--tail-ms 0]
  kernel/audio/scripts/audio-metrics.py --selftest          # 纯离线：合成夹具 + 变异（不碰设备、不读仓外文件）

输出（stdout = KEY=VALUE，一行一个）
  samples=<帧数>          dur_ms=<时长>
  rms_dbfs=<dBFS 满刻度=0>    peak=<|样本| 最大绝对值>
  band_frac=<f0±band 的能量 / 总能量>     band_dbfs=<该频带折算 dBFS>
  clip_frac=<|x| ≥ 0.999FS 的样本占比>
  headroom_db=<0 dBFS − peak_dbfs>       # 削顶代理：<0.1 dB 基本就是削顶了

判读口径（不在这里判，交给调用方）
  * 纯音的 band_frac 接近 1（实测设备侧 `pw-record` 采回 1 kHz 纯音 ≈ 0.98–1.00）；
  * 「有杂音/破音」= 同一声源下 band_frac 明显下降 或 clip_frac > 0；
  * `tail-ms` 只用于**丢掉起播/收音的瞬态**：分析末尾 tail，前段仍是静音/底噪。

退出码：0 = 算完；2 = 用法错/读不到文件；3 = 依赖缺失（numpy）。
"""

import sys

import numpy as np


def load(path, rate, channels, sample):
    raw = open(path, "rb").read()
    if sample == "s16":
        x = np.frombuffer(raw, dtype="<i2").astype(np.float64) / 32768.0
    elif sample == "f32":
        x = np.frombuffer(raw, dtype="<f4").astype(np.float64)
    else:
        raise SystemExit("audio-metrics: --sample 只支持 s16|f32")
    n = (len(x) // channels) * channels
    x = x[:n]
    if channels > 1:
        x = x.reshape(-1, channels).mean(axis=1)
    return x, raw


def dbfs(v):
    return 20.0 * np.log10(max(float(v), 1e-12))


def metrics(x, rate, freq, band):
    out = {}
    n = int(x.size)
    out["samples"] = n
    out["dur_ms"] = int(round(1000.0 * n / rate)) if rate else 0
    if n == 0:
        return out
    rms = float(np.sqrt(np.mean(x * x)))
    peak = float(np.max(np.abs(x)))
    out["rms_dbfs"] = round(dbfs(rms), 1)
    out["peak"] = int(round(peak * 32768))
    out["headroom_db"] = round(-dbfs(peak), 1)
    out["clip_frac"] = round(float(np.mean(np.abs(x) >= 0.999)), 6)
    # 频带能量占比：Hann 窗 + rfft；band_frac 是「信号有多纯」的代理（杂音/破音会把它压低）
    w = np.hanning(n)
    spec = np.abs(np.fft.rfft(x * w)) ** 2
    freqs = np.fft.rfftfreq(n, 1.0 / rate)
    total = float(spec[1:].sum())  # 去掉 DC
    sel = (freqs >= freq - band) & (freqs <= freq + band)
    bnd = float(spec[sel].sum())
    out["band_frac"] = round(bnd / total, 3) if total > 0 else 0.0
    # 频带幅度折算 dBFS：把频带以外的 bin 清零后**变换回时域**再算 RMS（比 bin 能量折算稳，含泄漏）
    sp = np.fft.rfft(x)
    sp[~sel] = 0.0
    xb = np.fft.irfft(sp, n)
    out["band_dbfs"] = round(dbfs(float(np.sqrt(np.mean(xb * xb)))), 1) if int(sel.sum()) else -999.0
    return out


def pcm_s16(x):
    return np.clip(np.round(np.asarray(x) * 32767.0), -32768, 32767).astype("<i2")


def synth_sine(n, rate, freq, amp):
    t = np.arange(n) / float(rate)
    return amp * np.sin(2 * np.pi * freq * t)


def selftest():
    rate = 48000
    n = rate  # 1 s
    ok = bad = 0

    def chk(name, cond, extra=""):
        nonlocal ok, bad
        if cond:
            ok += 1
            print("[selftest] %s PASS %s" % (name, extra))
        else:
            bad += 1
            print("[selftest] %s FAIL %s" % (name, extra))

    def m_from(x):
        return metrics(np.asarray(x, dtype=np.float64), rate, 1000, 50)

    silent = m_from(np.zeros(n))
    chk("全零 ⇒ rms_dbfs=-240（不是 0，也不是 inf）", silent["rms_dbfs"] == -240.0, silent["rms_dbfs"])

    tone = m_from(synth_sine(n, rate, 1000, 0.5))
    chk("纯 1 kHz（-6 dBFS 幅度） ⇒ band_frac ≥ 0.99", tone["band_frac"] >= 0.99, tone["band_frac"])
    chk("纯 1 kHz ⇒ band_dbfs ≈ −9.0（半幅正弦 rms=−9.03 dBFS）", abs(tone["band_dbfs"] + 9.0) <= 0.6, tone["band_dbfs"])
    chk("纯 1 kHz ⇒ headroom ≈ 6 dB（peak=−6.02 dBFS）", abs(tone["headroom_db"] - 6.0) <= 0.3, tone["headroom_db"])

    # 白噪声与纯音**等功率**（tone rms = 0.5/√2 ⇒ 功率 0.125 ⇒ σ=0.354）⇒ band_frac 应掉到 0.5 附近
    noise = np.random.default_rng(7).normal(0, 0.354, n)
    noisy = m_from(synth_sine(n, rate, 1000, 0.5) + noise)
    chk("纯音 + 等功率白噪声 ⇒ band_frac < 0.6（信号不再「纯」）", noisy["band_frac"] < 0.6, noisy["band_frac"])
    chk("…噪声只会抬高峰值 ⇒ headroom ≤ 6.05 dB", noisy["headroom_db"] <= 6.05, noisy["headroom_db"])

    off = m_from(synth_sine(n, rate, 300, 0.5))
    chk("300 Hz 正弦 ⇒ 1 kHz 带占比 ≈ 0（判据能区分频率）", off["band_frac"] < 0.01, off["band_frac"])

    clipped = np.clip(synth_sine(n, rate, 1000, 1.5), -1.0, 1.0)
    mc = m_from(clipped)
    chk("削顶正弦 ⇒ clip_frac > 0.2", mc["clip_frac"] > 0.2, mc["clip_frac"])
    chk("削顶正弦 ⇒ headroom ≈ 0 dB", abs(mc["headroom_db"]) <= 0.1, mc["headroom_db"])

    # 立体声下混 + 丢掉的半帧不能把结果带偏
    st = np.repeat(synth_sine(n, rate, 1000, 0.5), 2)
    m2 = metrics(st, rate, 1000, 50)
    chk("两声道同相下混 ⇒ 与单声道同值", abs(m2["rms_dbfs"] - tone["rms_dbfs"]) <= 0.1, m2["rms_dbfs"])
    with_tail = np.concatenate([np.zeros(rate // 2), synth_sine(rate // 2, rate, 1000, 0.5)])
    mt = metrics(with_tail[rate // 2 :], rate, 1000, 50)
    chk("只分析后半段 ⇒ 仍是纯音", mt["band_frac"] >= 0.99, mt["band_frac"])

    # 变异测试：把「频带选取」故意改成 ±10%（100 Hz）以外的错误带 ⇒ 纯音夹具必须失去 band_frac
    bad_band = metrics(synth_sine(n, rate, 1000, 0.5), rate, 3000, 50)
    chk("变异（把频带挪到 3 kHz）⇒ 纯音 band_frac 掉到 ≈0（判据不是恒绿）", bad_band["band_frac"] < 0.01, bad_band["band_frac"])

    print("== audio-metrics selftest %d/%d PASS ==" % (ok, ok + bad))
    return 0 if bad == 0 else 1


def main(argv):
    if len(argv) < 2 or argv[1] in ("-h", "--help"):
        print(__doc__)
        return 2
    if argv[1] == "--selftest":
        return selftest()
    path = argv[1]
    rate, channels, sample, freq, band, tail_ms = 48000, 1, "s16", 1000.0, 50.0, 0
    i = 2
    while i < len(argv):
        a = argv[i]
        if a in ("--rate", "--channels", "--sample", "--freq", "--band", "--tail-ms"):
            if i + 1 >= len(argv):
                print("audio-metrics: %s 缺值" % a, file=sys.stderr)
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
                else:
                    tail_ms = int(v)
            except ValueError:
                print("audio-metrics: %s 的值不是数字：%r" % (a, v), file=sys.stderr)
                return 2
        else:
            print("audio-metrics: 未知参数 %r（--help）" % a, file=sys.stderr)
            return 2
    if channels < 1 or rate <= 0:
        print("audio-metrics: --channels/--rate 非法", file=sys.stderr)
        return 2
    x, _ = load(path, rate, channels, sample)
    if tail_ms > 0:
        keep = int(rate * tail_ms / 1000)
        x = x[-keep:] if keep < x.size else x
    out = metrics(x, rate, freq, band)
    for k, v in out.items():
        print("%s=%s" % (k, v))
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main(sys.argv))
    except FileNotFoundError as e:
        print("audio-metrics: 读不到文件：%s" % e, file=sys.stderr)
        sys.exit(2)
    except ImportError:
        print("audio-metrics: 缺 numpy（apt install python3-numpy）", file=sys.stderr)
        sys.exit(3)
