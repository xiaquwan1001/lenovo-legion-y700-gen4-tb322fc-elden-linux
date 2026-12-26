#!/usr/bin/env python3
"""gen-pinyin-lexicon.py — 从 CC-CEDICT 生成「拼音 → 词」候选词库（供 elden-pinyin-completer 用）。

为什么不用 librime（2026-11-21 决策）：librime 走 one-shot 时每键都要建 session + 载词库
（实测同量级词库 ~150–300 ms/次），而 pipe completer 是**每键 spawn**；CC-CEDICT 把词库
预编译成「音节串 → 前 N 个词」的分片 JSON，单键只需读 ~200–600 KB 的一个分片（~5–10 ms）。

用法：
  python3 ime/zh-ime/scripts/gen-pinyin-lexicon.py --cedict /tmp/cedict.txt --out <dir> [--per-key 12] [--min-len 1]

产出：<dir>/shards/<首音节>.json（内容 = {"nihao": ["你好", ...], ...}）+ <dir>/META.json
  · 只保留简体、`GB2312` 可编码的字（与 helper 的单字过滤同口径，避免扩展区怪字）
  · 排序 = **词频降序**（给了 --freq 时，用 jieba dict.txt 的频次）→ 词长升序 → CEDICT 条目序

富化模式（T99，2026-12-03）：CC-CEDICT 只收 `坎坷`，不收 `坎坎坷坷` 这类成语/固定短语，
所以 `kkkk` 在 completer 里永远是空候选。富化 = 在**既有分片**上加一层 jieba 里的成语句：
  python3 ime/zh-ime/scripts/gen-pinyin-lexicon.py --from-jieba ~/y700-elden/kernel/cache/jieba_dict-*.txt \
      --base <现装 shards> --base-aux <现装 aux> --out <dir>
  · 只收 jieba 词性属于「成语 i / 习用语 l / 状态词 z / 拟声词 o」、频次 ≥ --extra-min-freq、
    **四字格**（长成语 5–6 字限高频，拟声词 3–4 字）、全为 GB2312 一级字、且不带口语尾
    （的地得着了儿…）与代词/疑问字（这那咱我你…）的条目 —— 这些是 jieba 里的**词条**，不是拼串，
    所以不会重蹈 v3「凹们」那类拼接垃圾；三字以下的 `l` 里混着大量「切开术/通话器/发行中心」这类
    派生词，四字格是成语/固定短语最干净的字面判据，所以默认按四字格收；
  · 拼音取 pypinyin `lazy_pinyin`（多字词走它的 phrases_dict，比逐字默认读音准）；音节数必须等于字数；
  · 合并口径：既有 key 的词表**保持原序**（零回归），新词按词频降序插入同 key 的既有词之间
    （既有词序本来就是词频降序，稳定排序对既有 key 是恒等变换，实测 80127 个 key 无一变序）；
  · 产出同时写 `shards/` 与 `aux/`（aux 直接沿用既有 aux，只补新 key 的音节切分和新词的词频），
    写完跑 `check_lexicon()`：key 首字母、字数=音节数、同 key 重复词、aux 缺项、一词多 key 全部过一遍，
    硬错误直接 rc≠0。
"""
import argparse
import hashlib
import json
import os
import re
import sys
from collections import defaultdict

TONE = str.maketrans({"ā": "a", "á": "a", "ǎ": "a", "à": "a",
                      "ē": "e", "é": "e", "ě": "e", "è": "e",
                      "ī": "i", "í": "i", "ǐ": "i", "ì": "i",
                      "ō": "o", "ó": "o", "ǒ": "o", "ò": "o",
                      "ū": "u", "ú": "u", "ǔ": "u", "ù": "u",
                      "ǖ": "v", "ǘ": "v", "ǚ": "v", "ǜ": "v", "ü": "v"})


def norm_syl(s):
    s = s.strip().translate(TONE).lower()
    s = re.sub(r"[0-9]", "", s)
    s = s.replace("u:", "v")
    return re.sub(r"[^a-z]", "", s)


def gb_level1(ch):
    try:
        b = ch.encode("gb2312")
    except UnicodeEncodeError:
        return False
    return len(b) == 2 and 0xB0 <= b[0] <= 0xD7


# ---- 富化模式（T99）：在既有分片上补 jieba 的成语/固定短语 -------------------------------
# 口语尾 = 副词化/语气词结尾（`小小的`/`静静地`/`一点儿`），这类是口语碎片不是成语；
# 代词/疑问字 = `这一下`/`很难说` 这类句子片段的主要来源。两条都是**字面**判据，不看上下文。
STOP_TAIL = set("的地得着了儿们吧呢啊呀嘛啦么呗咯")
STOP_CHARS = set("这那咱俺咋啥我你他她它您谁")
EXTRA_POS = "i,l,z,o"       # ICTPOS：i=成语 l=习用语 z=状态词 o=拟声词
FOUR_CHAR = 4               # 成语/固定短语的字面判据：四字格
LONG_IDIOM = (5, 6)         # 长成语（`兵家必争之地`）只收高频，低频那批多是句子碎片
LONG_IDIOM_MIN_FREQ = 20
ONOMATOPOEIA = (3, 4)


def lazy_pinyin_syls(word):
    """词 → 音节列表（`坎坎坷坷` → ['kan','kan','ke','ke']）。

    pypinyin 对多字词先查 `phrases_dict`、查不到才逐字取默认读音；`将计就计` 这类成语
    逐字默认读音就是对的，含多音字的成语要靠 phrases_dict 才准。
    """
    try:
        from pypinyin import lazy_pinyin
    except ImportError:
        sys.exit("富化模式需要 pypinyin（设备自带；宿主 `pip install pypinyin` 或 PYTHONPATH 指向设备件）")
    syls = [norm_syl(x) for x in lazy_pinyin(word)]
    return syls if all(syls) else None


def load_jieba_extras(path, pos_allow, min_freq, known_words):
    """jieba `dict.txt`（`词 频次 词性`）→ [(词, 频次, 词性)]，只留成语/固定短语口径的条目。"""
    out, skip = [], defaultdict(int)
    with open(path, encoding="utf-8", errors="replace") as f:
        for ln in f:
            parts = ln.split()
            if len(parts) < 3 or not parts[1].isdigit():
                skip["no-pos"] += 1
                continue
            word, freq, pos = parts[0], int(parts[1]), parts[2]
            n = len(word)
            if pos not in pos_allow:
                skip["pos"] += 1
                continue
            if pos == "o":
                if not ONOMATOPOEIA[0] <= n <= ONOMATOPOEIA[1]:
                    skip["onomatopoeia-len"] += 1
                    continue
            elif n != FOUR_CHAR and not (pos == "i" and LONG_IDIOM[0] <= n <= LONG_IDIOM[1]
                                         and freq >= LONG_IDIOM_MIN_FREQ):
                skip["not-four-char"] += 1
                continue
            if freq < min_freq:
                skip["freq"] += 1
            elif not all(gb_level1(c) for c in word):
                skip["not-gb2312-l1"] += 1
            elif len(set(word)) < 2:
                skip["single-char-repeat"] += 1
            elif word[-1] in STOP_TAIL:
                skip["colloquial-tail"] += 1
            elif any(c in STOP_CHARS for c in word):
                skip["pronoun"] += 1
            elif word in known_words:
                skip["already-in-base"] += 1
            else:
                out.append((word, freq, pos))
    return out, dict(skip)


def enrich(base_shards, base_aux, extras, per_key):
    """既有 shards + aux 上合并 extras；返回 (shards, aux, rows, stats)。既有 key 词序零改动。"""
    shards, aux, touched = {}, {}, defaultdict(set)
    for letter_file in sorted(os.listdir(base_shards)):
        if not letter_file.endswith(".json"):
            continue
        letter = letter_file[:-5]
        with open(os.path.join(base_shards, letter_file), encoding="utf-8") as f:
            shards[letter] = json.load(f)
        p = os.path.join(base_aux, letter_file)
        aux[letter] = json.load(open(p, encoding="utf-8")) if os.path.exists(p) else {"syl": {}, "w": {}}
        aux[letter].setdefault("syl", {})
        aux[letter].setdefault("w", {})
    rows, rejected, key_collisions = [], [], 0
    for word, freq, pos in extras:
        syls = lazy_pinyin_syls(word)
        if not syls or len(syls) != len(word):
            rejected.append((word, "syllable-count"))
            continue
        key = "".join(syls)
        letter = key[0]
        if letter not in shards:
            rejected.append((word, "no-shard"))
            continue
        bucket = shards[letter]
        if key in bucket:
            if word in bucket[key]:
                continue                      # 同 key 同词：去重
            key_collisions += 1
        bucket.setdefault(key, []).append(word)
        if key not in aux[letter]["syl"]:
            aux[letter]["syl"][key] = " ".join(syls)
        aux[letter]["w"][word] = freq
        touched[letter].add(key)
        rows.append((word, freq, pos, key, " ".join(syls)))
    for letter, keys in touched.items():
        for key in keys:
            # 稳定排序：既有词本来就按词频降序，下标在前 ⇒ 旧词先、新词按词频落到对应档位
            shards[letter][key].sort(key=lambda w: -aux[letter]["w"].get(w, 0))
    stats = {"extras_merged": len(rows), "extras_rejected": len(rejected),
             "keys_touched": sum(len(v) for v in touched.values()),
             "keys_colliding_with_base": key_collisions,
             "max_words_per_key": max((len(v) for d in shards.values() for v in d.values()), default=0),
             "per_key_overflow": sum(1 for d in shards.values() for v in d.values() if len(v) > per_key),
             "rejected_sample": rejected[:10]}
    return shards, aux, rows, stats


def seen_words(shard):
    return {w for words in shard.values() for w in words}


def check_lexicon(shards, aux, base_shards=None):
    """去重/冲突/对齐检查。返回 (problems, notes)。

    `base_shards` 给了就把**既有**条目的瑕疵降级成 note（现装分片里有一批儿化词 `挨个儿`/`倍儿`
    是 key 三音、aux 单音的旧账，与本次富化无关，别让它挡住新词入库）；新增条目一律硬判。
    """
    base_keys = {k for d in (base_shards or {}).values() for k in d}
    base_pairs = {(k, w) for d in (base_shards or {}).values() for k, ws in d.items() for w in ws}
    problems, notes = [], []
    legacy_problems = 0
    word_keys = defaultdict(set)
    for letter in sorted(shards):
        d = shards[letter]
        a = aux.get(letter) or {}
        syl, wfreq = a.get("syl") or {}, a.get("w") or {}
        seen = set()
        for key, words in d.items():
            def flag(msg):
                nonlocal legacy_problems
                if base_shards is not None and key in base_keys:
                    legacy_problems += 1
                else:
                    problems.append(msg)
            if not key or key[0] != letter:
                flag("%s: key %r 与分片首字母不符" % (letter, key))
            if key in seen:
                flag("%s: key %r 重复" % (letter, key))
            seen.add(key)
            s = syl.get(key)
            if not s:
                flag("%s: key %r 缺 aux 音节切分" % (letter, key))
                n = None
            else:
                n = len(s.split())
                if s.split()[0][0] != key[0]:
                    flag("%s: key %r 首个音节 %r 与 key 首字母不符" % (letter, key, s.split()[0]))
            if len(set(words)) != len(words):
                flag("%s: key %r 同 key 重复词" % (letter, key))
            for w in words:
                if n is not None and len(w) != n:
                    if base_shards is not None and (key, w) in base_pairs:
                        legacy_problems += 1
                    else:
                        problems.append("%s: key %r 词 %r 字数 %d != 音节数 %d"
                                        % (letter, key, w, len(w), n))
                word_keys[w].add(key)
                if w not in wfreq:
                    flag("%s: key %r 词 %r 缺 aux 词频" % (letter, key, w))
        stray = set(wfreq) - seen_words(d)
        if stray:
            flag("%s: aux.w 有 %d 个词不在任何 key 下" % (letter, len(stray)))
        notes.append("%s: keys=%d words=%d" % (letter, len(d), sum(len(v) for v in d.values())))
    multi = {w: sorted(ks) for w, ks in word_keys.items() if len(ks) > 1}
    if multi:
        notes.append("一词多 key（多音，允许）: %d 条，例 %s" % (
            len(multi), ", ".join("%s→%s" % (w, "/".join(ks)) for w, ks in list(multi.items())[:3])))
    if legacy_problems:
        notes.append("既有条目的存量瑕疵（非本轮新增，计数跳过）: %d 处" % legacy_problems)
    return problems, notes


def write_lexicon(out, shards, aux, meta):
    sdir, adir = os.path.join(out, "shards"), os.path.join(out, "aux")
    os.makedirs(sdir, exist_ok=True)
    os.makedirs(adir, exist_ok=True)
    size = {"shards": 0, "aux": 0}
    for letter in sorted(shards):
        for kind, d in (("shards", shards[letter]), ("aux", aux[letter])):
            blob = json.dumps(d, ensure_ascii=False, separators=(",", ":")).encode()
            open(os.path.join(out, kind, letter + ".json"), "wb").write(blob)
            size[kind] += len(blob)
    meta = dict(meta, shard_bytes=size["shards"], aux_bytes=size["aux"],
                total_bytes=size["shards"] + size["aux"],
                keys=sum(len(d) for d in shards.values()),
                words=sum(len(v) for d in shards.values() for v in d.values()))
    with open(os.path.join(out, "META.json"), "w", encoding="utf-8") as f:
        f.write(json.dumps(meta, ensure_ascii=False, indent=1) + "\n")
    return meta


def enrich_main(a):
    pos_allow = set(x.strip() for x in a.extra_pos.split(",") if x.strip())
    base_words = set()
    for fn in sorted(os.listdir(a.base)):
        if fn.endswith(".json"):
            with open(os.path.join(a.base, fn), encoding="utf-8") as f:
                base_words |= seen_words(json.load(f))
    print("base words:", len(base_words))
    extras, skip = load_jieba_extras(a.from_jieba, pos_allow, a.extra_min_freq, base_words)
    print("jieba extras:", len(extras), "skipped:", json.dumps(skip, ensure_ascii=False, sort_keys=True))
    shards, aux, rows, stats = enrich(a.base, a.base_aux, extras, a.per_key)
    print("enrich:", json.dumps(stats, ensure_ascii=False, sort_keys=True))
    base_shards = {}
    for fn in sorted(os.listdir(a.base)):
        if fn.endswith(".json"):
            with open(os.path.join(a.base, fn), encoding="utf-8") as f:
                base_shards[fn[:-5]] = json.load(f)
    problems, notes = check_lexicon(shards, aux, base_shards)
    for n in notes:
        print("  note:", n)
    if problems:
        for p in problems[:40]:
            print("  PROBLEM:", p)
        print("CHECK FAILED: %d 条" % len(problems), file=sys.stderr)
        return 1
    print("CHECK OK: 无硬错误")
    meta = write_lexicon(a.out, shards, aux, {
        "source": "base(%s) + jieba(%s)" % (a.base, os.path.basename(a.from_jieba)),
        "jieba_sha256": hashlib.sha256(open(a.from_jieba, "rb").read()).hexdigest(),
        "extra_pos": sorted(pos_allow), "extra_min_freq": a.extra_min_freq,
        "extra_four_char": FOUR_CHAR, "extra_long_idiom": list(LONG_IDIOM),
        "extra_long_idiom_min_freq": LONG_IDIOM_MIN_FREQ,
        "extra_onomatopoeia": list(ONOMATOPOEIA),
        "per_key": a.per_key, **{k: v for k, v in stats.items() if k != "rejected_sample"},
        "skipped": skip})
    print(json.dumps(meta, ensure_ascii=False, sort_keys=True))
    with open(os.path.join(a.out, "extras.tsv"), "w", encoding="utf-8") as f:
        f.write("word\tfreq\tpos\tkey\tsyllables\n")
        for row in rows:
            f.write("\t".join(str(x) for x in row) + "\n")
    return 0


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--cedict")
    ap.add_argument("--out", required=True)
    ap.add_argument("--per-key", type=int, default=12)
    ap.add_argument("--freq", help="词频表（jieba dict.txt 形状：`词 频次 词性`）；给了就按词频频次降序排序")
    ap.add_argument("--min-len", type=int, default=1)
    ap.add_argument("--max-len", type=int, default=6)
    g = ap.add_argument_group("富化模式（T99）")
    g.add_argument("--from-jieba", help="jieba dict.txt；给了就走富化模式（在 --base 分片上补成语/固定短语）")
    g.add_argument("--base", help="既有 shards 目录（现装 = 设备 /usr/share/elden-pinyin/shards）")
    g.add_argument("--base-aux", help="既有 aux 目录（现装 = …/aux）；新 key 的音节切分与新词词频补进去")
    g.add_argument("--extra-pos", default=EXTRA_POS, help="允许的 jieba 词性（默认 %s）" % EXTRA_POS)
    g.add_argument("--extra-min-freq", type=int, default=5,
                   help="新词最低 jieba 频次（默认 5；调低会把低频语料碎片也收进来）")
    a = ap.parse_args()
    if a.from_jieba:
        for need in ("base", "base_aux"):
            if not getattr(a, need):
                ap.error("富化模式需要 --%s" % need.replace("_", "-"))
        return enrich_main(a)
    if not a.cedict:
        ap.error("要么 --cedict（CC-CEDICT 全量重建），要么 --from-jieba + --base + --base-aux（富化）")

    freq = {}
    if a.freq:
        with open(a.freq, encoding="utf-8", errors="replace") as f:
            for ln in f:
                parts = ln.split()
                if len(parts) >= 2 and parts[1].isdigit():
                    freq[parts[0]] = int(parts[1])
        print("freq entries:", len(freq))

    key_words = defaultdict(list)
    seen = defaultdict(set)
    line_re = re.compile(r"^(\S+)\s+(\S+)\s+\[([^\]]+)\]\s+/(.*)/$")
    n_ok = n_skip = 0
    with open(a.cedict, encoding="utf-8") as f:
        for ln in f:
            if ln.startswith("#"):
                continue
            m = line_re.match(ln.strip())
            if not m:
                n_skip += 1
                continue
            _trad, simp, py, _defs = m.groups()
            if not (a.min_len <= len(simp) <= a.max_len):
                continue
            if not all(gb_level1(c) for c in simp):
                continue
            syls = [norm_syl(x) for x in py.split()]
            if not syls or not all(syls):
                continue
            key = "".join(syls)
            if len(simp) != len(syls):      # 只收「一字一音」的对齐条目（避免比例错位）
                continue
            if simp in seen[key]:
                continue
            seen[key].add(simp)
            fr = freq.get(simp, 0)
            key_words[key].append((-fr, len(simp), len(key_words[key]), simp))
            n_ok += 1

    shards = defaultdict(dict)
    total = 0
    for key, items in key_words.items():
        items.sort()
        words = [w for _fr, _l, _i, w in items[: a.per_key]]
        first = key[0]
        shards[first][key] = words
        total += 1

    sdir = os.path.join(a.out, "shards")
    os.makedirs(sdir, exist_ok=True)
    size = 0
    for first, d in shards.items():
        p = os.path.join(sdir, first + ".json")
        blob = json.dumps(d, ensure_ascii=False, separators=(",", ":")).encode()
        open(p, "wb").write(blob)
        size += len(blob)
    meta = {"source": "CC-CEDICT", "keys": total, "shards": len(shards),
            "bytes": size, "per_key": a.per_key, "entries_used": n_ok, "lines_skipped": n_skip}
    open(os.path.join(a.out, "META.json"), "w", encoding="utf-8").write(
        json.dumps(meta, ensure_ascii=False, indent=1) + "\n")
    print(json.dumps(meta, ensure_ascii=False))
    return 0


if __name__ == "__main__":
    sys.exit(main())
