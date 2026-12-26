#!/usr/bin/env python3
"""gen-pinyin-aux.py — 给 elden-pinyin-completer 生成「音节切分 + 词频」辅助索引（aux）。

为什么需要（2026-12-02，`ime/archive/20261219-reports-old/ime-candidates-sjd-20261202.md`）：
`shards/<首字母>.json` 只有「整串全拼 → 词」和**同一 key 内**的词频序，缺两样东西：
  · **音节边界**：`shouji` 要切成 `shou ji` 才能做简拼（`sj` ↔ 收集/涉及/数据），
    CC-CEDICT 生成器里本来有边界但没落盘；
  · **跨 key 的可比词频**：简拼一命中就是几十个不同 key 的词，没有词频只能按字母序排（实测 `sj`
    第一位会是「赛季」，而电脑上第一屏是「涉及/收集/数据」）。
两者都能从设备已有的 distro 数据（`rime-data-luna-pinyin`）拿到，且无需引入 librime：
  · `/usr/share/rime-data/build/luna_pinyin.table.txt` = `词<TAB>拼音(空格分音节)<TAB>权重`
  · `/usr/share/rime-data/essay.txt` = `词<TAB>频次`（八股文预设词表，覆盖面更大）

**词频**却不能用 rime 的那两份：实测 rime 预设词表缺现代常用词（`数据`/`手机`/`时间`/`实际`/`世纪`
全是 0，`世界` 却有 84532）⇒ 带 `--freq` 时以现代词频表为准（jieba `dict.txt` 形状 `词 频次 词性`，
与 `ime/zh-ime/scripts/gen-pinyin-lexicon.py --freq` 同一份数据），没给才退回 rime 权重。

产出：`<out>/aux/<首字母>.json`：
  {"syl": {"shouji": "shou ji", ...}, "w": {"收集": 13379, ...}}
  · `syl` 只覆盖 shards 里出现过的 key（key 集合与分片一一对应）
  · `w` 只覆盖 shards 里出现过的词（未收录 = 词频 0，排最后）

用法（一律在设备上跑：rime 数据 + pypinyin 在设备；`--freq` 指向现代词频表）：
  scp /tmp/jieba_dict.txt root@192.168.7.1:/tmp/
  ssh root@192.168.7.1 'python3 gen-pinyin-aux.py --shards <shards 目录> --out /tmp/aux-out \
      --freq /tmp/jieba_dict.txt'
"""
import argparse
import json
import os
import sys


def norm_syl(s):
    table = str.maketrans({
        "ā": "a", "á": "a", "ǎ": "a", "à": "a",
        "ē": "e", "é": "e", "ě": "e", "è": "e",
        "ī": "i", "í": "i", "ǐ": "i", "ì": "i",
        "ō": "o", "ó": "o", "ǒ": "o", "ò": "o",
        "ū": "u", "ú": "u", "ǔ": "u", "ù": "u",
        "ǖ": "v", "ǘ": "v", "ǚ": "v", "ǜ": "v", "ü": "v",
    })
    out = []
    for tok in (s or "").replace("\t", " ").split():
        t = "".join(ch for ch in tok.translate(table).lower() if "a" <= ch <= "z")
        if t:
            out.append(t)
    return out


def load_table(path, word_syls, word_freq, sylls):
    """`词<TAB>拼音(空格分音节)<TAB>权重`。同一词多读音时保留全部读音，词频取最大。"""
    n = 0
    with open(path, encoding="utf-8", errors="replace") as f:
        for ln in f:
            if ln.startswith("#") or not ln.strip():
                continue
            parts = ln.rstrip("\n").split("\t")
            if len(parts) < 2:
                continue
            word, py = parts[0], parts[1]
            w = 0
            if len(parts) > 2:
                try:
                    w = int(float(parts[2]))
                except ValueError:
                    w = 0
            syls = norm_syl(py)
            if not syls or len(syls) != len(word):
                continue
            word_syls.setdefault(word, {})["".join(syls)] = " ".join(syls)
            if w > word_freq.get(word, 0):
                word_freq[word] = w
            sylls.update(syls)
            n += 1
    return n


def load_freq_tsv(path, word_freq):
    """`词<TAB>频次`；只补 table.txt 里没有（或更低）的词频。"""
    n = 0
    with open(path, encoding="utf-8", errors="replace") as f:
        for ln in f:
            if ln.startswith("#") or not ln.strip():
                continue
            parts = ln.rstrip("\n").split("\t")
            if len(parts) < 2:
                continue
            try:
                w = int(float(parts[1]))
            except ValueError:
                continue
            if w > word_freq.get(parts[0], 0):
                word_freq[parts[0]] = w
                n += 1
    return n


def segment(key, n, sylls):
    """把无分隔全拼切成恰好 n 个合法音节（长者优先 + 回溯）；切不开返回 None。"""
    best = {}

    def walk(i, left):
        if left == 0:
            return [] if i == len(key) else None
        slot = (i, left)
        if slot in best:
            return best[slot]
        best[slot] = None
        for ln in range(min(len(key) - i, 6), 0, -1):
            piece = key[i:i + ln]
            if piece not in sylls:
                continue
            rest = walk(i + ln, left - 1)
            if rest is not None:
                best[slot] = [piece] + rest
                break
        return best[slot]

    return walk(0, n)


def load_freq_jieba(path, word_freq):
    """jieba `dict.txt`：`词 频次 词性`（空格分列）。命中就覆盖。"""
    n = 0
    with open(path, encoding="utf-8", errors="replace") as f:
        for ln in f:
            parts = ln.split()
            if len(parts) < 2 or not parts[1].isdigit():
                continue
            word_freq[parts[0]] = int(parts[1])
            n += 1
    return n


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--shards", required=True, help="shards 目录（read-only）")
    ap.add_argument("--out", required=True, help="输出根目录；写 <out>/aux/<letter>.json")
    ap.add_argument("--rime", default="/usr/share/rime-data", help="rime 数据目录")
    ap.add_argument("--freq", help="现代词频表（jieba dict.txt 形状 `词 频次 词性`）；不给则用 rime 权重")
    a = ap.parse_args()

    table = os.path.join(a.rime, "build", "luna_pinyin.table.txt")
    essay = os.path.join(a.rime, "essay.txt")
    word_syls, word_freq, sylls = {}, {}, set()
    n_tab = load_table(table, word_syls, word_freq, sylls) if os.path.exists(table) else 0
    n_ess = load_freq_tsv(essay, word_freq) if os.path.exists(essay) else 0
    n_jie = 0
    if a.freq:
        word_freq.clear()                    # 现代词频优先：rime 的八股文词表缺现代常用词
        n_jie = load_freq_jieba(a.freq, word_freq)
    print("table entries: %d (syllables: %d), rime freq entries: %d, jieba freq entries: %d, words: %d"
          % (n_tab, len(sylls), n_ess, n_jie, len(word_freq)))
    if not word_freq:
        print("ERROR: 没有词频来源（%s / %s 都读不到）" % (table, a.freq or essay), file=sys.stderr)
        return 1
    if not sylls:
        print("ERROR: 没有音节来源（%s 读不到）" % table, file=sys.stderr)
        return 1

    os.makedirs(os.path.join(a.out, "aux"), exist_ok=True)
    tot_keys = tot_words = miss = 0
    for fn in sorted(os.listdir(a.shards)):
        if not fn.endswith(".json"):
            continue
        letter = fn[:-5]
        with open(os.path.join(a.shards, fn), encoding="utf-8") as f:
            shard = json.load(f)
        syl_out, freq_out = {}, {}
        for key, words in shard.items():
            tot_keys += 1
            cut = None
            for w in words:
                cand = word_syls.get(w, {}).get(key)
                if cand:
                    cut = cand
                    break
            if cut is None:
                cut = " ".join(segment(key, len(words[0]), sylls) or [key])
                miss += 1
            syl_out[key] = cut
            for w in words:
                tot_words += 1
                freq_out[w] = word_freq.get(w, 0)
        blob = {"syl": syl_out, "w": freq_out}
        p = os.path.join(a.out, "aux", fn)
        with open(p, "w", encoding="utf-8") as f:
            json.dump(blob, f, ensure_ascii=False, separators=(",", ":"))
        print("%s: keys=%d words=%d bytes=%d" % (fn, len(syl_out), len(freq_out), os.path.getsize(p)))
    print("TOTAL keys=%d words=%d rime-missed-keys=%d" % (tot_keys, tot_words, miss))
    return 0


if __name__ == "__main__":
    sys.exit(main())
