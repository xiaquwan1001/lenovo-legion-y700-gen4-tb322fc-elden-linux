# T99 词库富化：给 CC-CEDICT 补成语/固定短语（2026-12-03）

> 立项 = `TASKS/next/T99.md`；前情 = `archive/20261219-reports-old/osk-ui-path-and-candidates-20261203.md` §2（候选引擎 v5.1 五档匹配，`kkkk` 空 = 词库里根本没有 `坎坎坷坷`）。
> 本轮**只动词库与生成器**，`packaging/elden-userland/files/usr/local/bin/elden-pinyin-completer` 一行没改（匹配逻辑不动，T99 §边界）。

## 0 结论（一句话）

在现装分片上加了一层 jieba 的**四字格**条目（2 980 条，全是成语/习用语/状态词/拟声词），
`kkkk` 从「空」变成 `坎坎坷坷`，其余既有查询前 5 名不变（300 个既有 key 抽样只 2 个变，且都是新增高频成语插到第 2 位），
词库体积 **5 722 595 → 5 968 973 B（+4.31 %）**，宿主单次查询中位 19–30 ms / 最大 42 ms。
**设备侧尚未安装**（本任务禁止 ssh 写设备）：tar 已打好，安装命令见 §4。

## 1 判据（本轮现测；命令 + 原始输出）

宿主跑的是仓内 completer 源件（`packaging/elden-userland/files/usr/local/bin/elden-pinyin-completer`），
lex 目录分别指向「现装词库副本」与「富化后词库」，`ELDEN_PINYIN_LIMIT=20`（设备 `/etc/environment` 的值）：

```sh
C=packaging/elden-userland/files/usr/local/bin/elden-pinyin-completer
printf '%s' kkkk | ELDEN_PINYIN_LEX=out/pinyin-lexicon-20261203 \
  ELDEN_PINYIN_CACHE=/tmp/t99/cache-new/x.json ELDEN_PINYIN_LOG=- ELDEN_PINYIN_LIMIT=20 \
  PYTHONPATH=/tmp/t99/pylib python3 $C
```

（`PYTHONPATH=/tmp/t99/pylib` = 从设备 copy 来的 `pypinyin` 0.55.0，宿主没装；它只供单字索引，判据本身与它无关。）

| # | 判据（T99 §待办3） | 改前（现装词库） | 改后（富化词库） | 判定 |
|---|---|---|---|---|
| 1 | `kkkk` 命中 `坎坎坷坷` | **（空，一行都没有）** | `坎坎坷坷` | ✅ |
| 2 | `sjds` 仍命中 `神经毒素` | `神经毒素` | `神经毒素` | ✅ 不变 |
| 3 | `zhongguo` 前 5 不变 | `中国,中国共产党,中国科学院,中国地质大学,中国证监会` | 同上（逐字相同） | ✅ |
| 4 | 单次查询 < 60 ms | 中位 25.1 / 29.0 / 26.8 ms（kkkk/sjds/zhongguo） | 中位 19.2 / 30.0 / 29.8 ms，最大 42.3 ms | ✅ |
| 5 | 词库体积增幅 ≤ 30 % | 5 722 595 B | 5 968 973 B（**+246 378 B = +4.31 %**） | ✅ |

另外两条老行为（T99 §事实）也没回退：

```
dddd  -> 弹道导弹,单打独斗,叮叮当当,地地道道,点点滴滴          （前 5 与改前逐字相同；第 6 位新增 滴滴答答）
jjjj  -> 将计就计,斤斤计较                                    （不变）
kankankeke（坎坎坷坷 的全拼）-> 坎坎坷坷,看,刊,勘,喊,坎        （改前第 1 位是「看」）
```

### 1.1 计时原始输出（宿主 x86，每项 20 次，`time.perf_counter` 包 subprocess）

```
TIME BASE kkkk: median=25.1ms max=27.2ms n=20
TIME BASE sjds: median=29.0ms max=39.4ms n=20
TIME BASE zhongguo: median=26.8ms max=34.2ms n=20
TIME NEW kkkk: median=19.2ms max=26.0ms n=20
TIME NEW sjds: median=30.0ms max=42.3ms n=20
TIME NEW zhongguo: median=29.8ms max=41.1ms n=20
```

**设备侧 60 ms 判据的证据（只读测得，因为本任务不许写设备）**：

- 设备真实打字的既有开销（`/run/user/1001/elden-pinyin-calls.log`，177 行历史记录，现装词库）：
  `awk -F'\t' '{print $2}' … | sort -n | tail -5` → `18ms 18ms 20ms 21ms 22ms`（单键最大值 22 ms）。
- 富化只加「读分片 + 解析 JSON」的量：把新分片经 stdin 喂给设备 python（不落盘）测 `json.loads`：

```sh
cat out/pinyin-lexicon-20261203/shards/s.json | ssh root@192.168.7.1 'python3 -c "…json.loads 20 次取中位…"'
```

```
base  k.json keys=2240 median=0.64ms max=1.16ms   ->  new k.json keys=2298 median=0.64ms max=1.28ms
base  s.json keys=6787 median=1.93ms max=2.99ms   ->  new s.json keys=7047 median=2.01ms max=3.22ms   （最大分片，+0.08 ms）
```

⇒ 设备侧增量 < 0.1 ms 量级，`≤ 22 ms + 0.1 ms` 远低于 60 ms；**但富化词库在设备上的端到端实测仍待上机**（见 §6 风险 1）。

### 1.2 体积原始输出

```
shards base 2245676 new 2340980 delta +95304  (+4.24%)
aux    base 3476919 new 3627993 delta +151074 (+4.35%)
total  base 5722595 new 5968973 delta +246378 (+4.31%)
keys   base 80127   new 83041   (+2914)
words  base 104055  new 107035  (+2980)
```

（改前数字 = 设备 `/usr/share/elden-pinyin` 的逐文件字节和，见 §2 的 base 副本；改后 = `out/pinyin-lexicon-20261203/META.json` 的 `shard_bytes`/`aux_bytes`。）

### 1.3 零回归 sweep（300 个既有 key，随机种子 11）

```
sampled 300  first5 changed 2
  liulu : [流露, 流落, 流落他乡, 泵, 聊]        -> [流露, 流落, 流落江湖, 流落他乡, 泵]
  sisi  : [死死, 嘶嘶声, 丝丝小雨, 厕, 斯]      -> [死死, 丝丝入扣, 丝丝缕缕, 嘶嘶声, 丝丝小雨]
```

两处都是**新增成语按词频插到前缀续词那一档的既有词之间**（`流落江湖` 28 > `流落他乡` 3；`丝丝入扣` 31 > `嘶嘶声` 0），
不是既有词丢序（这两个 key 的**精确**词表都只有 1 个词：`sisi`→死死 164、`liulu`→流露 767，逐字未变）。
`zhongguo` 等常用串（判据 3）逐字不变 —— 合并规则本身保证：既有 key 的词表用稳定排序按「-词频」重排，
而现装分片的词序**本来就是** jieba 词频降序（实测 80 127 个 key 无一变序，见 §3 的恒等性论证）。

### 1.4 新词可达性（全量，不是抽样）

2980 个新词逐个用自己的全拼 key 查 completer，要求出现在前 5 名：

```
extras 2980  reachable-in-top5 2980  miss 0
```

## 2 数据源与收录口径

现装词库从设备只读拉回，落在 `out/pinyin-lexicon-20261203/base-from-device-20261203/{shards,aux}`
（= `/usr/share/elden-pinyin` 的 23 + 23 个文件，5 722 595 B；`du -sb` 一致）。

补词来源 = **jieba `dict.txt`**（`/home/xuqianhui/elden-cache/jieba_dict-20251121.txt`，sha256
`7197c3211ddd98962b036cdf40324d1ea2bfaa12bd028e68faa70111a88e12a8`，349 046 行 `词 频次 词性`）。

为什么不直接用 rime / pypinyin phrases_dict 当词源（T99 §待办1 的三候选，实测后排序）：

| 候选 | 实测 | 结论 |
|---|---|---|
| jieba dict.txt | 带 **ICTPOS 词性**（`i`=成语 25 583 条、`l`=习用语 17 721 条、`z`=状态词、`o`=拟声词），且**含 `坎坎坷坷`**（`坎坎坷坷 5 z`） | **主词源**（唯一能覆盖用户例子的源） |
| 设备 rime `luna_pinyin.dict.yaml` | 62 073 条，但 `坎坎坷坷`/`神经毒素`/`将计就计` 都**不在**里；只有 `坎坷`（`坎 kan`、`流行坎止 liu xing kan zhi`） | 只当拼音交叉校验（见下） |
| pypinyin `phrases_dict` | 47 111 条多字词读音，`坎坎坷坷`/`神经毒素` 均 **None** | 只当拼音频源，不当词源 |

**收录口径（全部是字面判据，无人工白名单）**：

1. 词性 ∈ `i,l,z,o`（成语 / 习用语 / 状态词 / 拟声词）；
2. **四字格**（`len == 4`）——三字以下的 `l` 里混着 `切开术/通话器/发行中心/切割器` 这类派生词，
   四字格是成语/固定短语最干净的字面判据；长成语（`i`，5–6 字）只收 `频次 ≥ 20`（例外的多是句子碎片：
   `灯亮了/设备陈旧/打扰到` 也被 jieba 标成 `i`，但频次只有 3）；拟声词放宽到 3–4 字（`轰隆隆/乒乒乓乓`）；
3. 频次 ≥ **5**（`--extra-min-freq`）：把 `i` 里那一大坨频次 3（15 729 条）的未登录条目挡在外面；
4. 全部字属 **GB2312 一级字**（与 completer 单字表同口径，挡扩展区怪字/生僻字）；
5. 不含**口语尾** `的地得着了儿们吧呢啊呀嘛啦么呗咯`（挡 `小小的/静静地/一点儿` 这类副词化碎片）；
6. 不含**代词/疑问字** `这那咱俺咋啥我你他她它您谁`（挡 `这一下/很难说` 这类句子片段）；
7. 至少两种不同字符（挡 `哈哈哈`），且**不在现装词库里**（词级去重）。

逐条淘汰计数（`META.json` 的 `skipped`，来源 349 046 行）：

```
pos 302871 / freq 27638 / not-four-char 10236 / already-in-base 4528 / not-gb2312-l1 459 /
onomatopoeia-len 175 / colloquial-tail 110 / pronoun 48 / single-char-repeat 1   => 收录 2980
```

拼音 = **pypinyin `lazy_pinyin`**（多字词走它的 `phrases_dict`，比逐字默认读音准），
音节数必须等于字数（`extras_rejected = 0`，2980 条全部对齐）。
交叉校验：2980 条里有 **32 条**同时出现在 rime 词典，其中 **31 条拼音一致**，1 条不一致：
`舒筋活血`（rime `shu jin huo xie` vs pypinyin `shu jin huo xue`）——
`血` 在「舒筋活血」里按普通话规范读 `xuè`（rime 那份 `xie` 是口语/古音残留），**保留 pypinyin**。

条目样本（`out/pinyin-lexicon-20261203/extras.tsv`，列 = 词 / 频次 / 词性 / key / 音节）：

```
坎坎坷坷	5	z	kankankeke	kan kan ke ke
丝丝入扣	31	i	sisirukou	si si ru kou
流落江湖	28	l	liuluojianghu	liu luo jiang hu
白浪滔天	8	i	bailangtaotian	bai lang tao tian
好心好意	18	i	haoxinhaoyi	hao xin hao yi
一哄而上	28	i	yihongershang	yi hong er shang
如入无人之境	49	i	ruruwurenzhijing	ru ru wu ren zhi jing
相对主义	34	l	xiangduizhuyi	xiang dui zhu yi
```

词性分布：`i` 1588 / `l` 1266 / `z` 116 / `o` 10。

> 口径边界（说清楚，不粉饰）：`l`（习用语）这一档里仍有 `通信接口/发行中心/交换文件` 这类「技术复合词」，
> 它们是真词条（jieba 语料里被标成习用语）而不是拼接垃圾，但严格说不算成语。要更窄就跑
> `--extra-pos i,z,o`（只留成语/状态词/拟声词）。

## 3 脚本变更（`scripts/gen-pinyin-lexicon.py`，只加一条「富化模式」，CC-CEDICT 全量重建路径未改）

```
python3 scripts/gen-pinyin-lexicon.py --from-jieba ~/elden-cache/jieba_dict-20251121.txt \
    --base out/pinyin-lexicon-20261203/base-from-device-20261203/shards \
    --base-aux out/pinyin-lexicon-20261203/base-from-device-20261203/aux \
    --out out/pinyin-lexicon-20261203
```

原始输出（`| grep -v '^  note:'` 略去 23 个分片的 keys/words 行）：

```
base words: 103733
jieba extras: 2980 skipped: {"already-in-base": 4528, "colloquial-tail": 110, "freq": 27638,
  "not-four-char": 10236, "not-gb2312-l1": 459, "onomatopoeia-len": 175, "pos": 302871,
  "pronoun": 48, "single-char-repeat": 1}
enrich: {"extras_merged": 2980, "extras_rejected": 0, "keys_colliding_with_base": 66,
  "keys_touched": 2963, "max_words_per_key": 12, "per_key_overflow": 0, "rejected_sample": []}
CHECK OK: 无硬错误
```

变更点：

1. **`--from-jieba` 富化模式**（新增 argparse 组）：`--base`/`--base-aux`（现装分片与 aux 只读）、
   `--extra-pos`（默认 `i,l,z,o`）、`--extra-min-freq`（默认 5）。`--cedict` 从必填改成「二选一」，全量重建路径的逻辑一行未动。
2. **输出格式沿用既有两件**：`<out>/shards/<首字母>.json` + `<out>/aux/<首字母>.json`
   （aux = `{"syl": {key: "音节 音节"}, "w": {词: 词频}}`，与 `scripts/gen-pinyin-aux.py` 同格式），
   另外 `META.json`（计数/字节/口径/输入 sha256）+ `extras.tsv`（逐条审计：词/频次/词性/key/音节）。
3. **同 key 多词按词频排**：合并后对**被动过的 key** 做稳定排序 `key=-词频`。稳定排序是安全的恒等变换 ——
   现装 aux 的 `w` 覆盖全部 104 055 个词，且现装分片词序本来就是 jieba 词频降序（实测 80 127 个 key 用
   `sorted(words, key=-w)` 重排后**无一个变序**），所以既有词相对次序不动、新词按词频落到对应档位。
   新增词只追加到同 key 尾部再排序，`max_words_per_key` 仍是 12（`per_key_overflow = 0`）。
4. **去重/冲突检查 `check_lexicon()`**（硬错误 rc≠0）：
   key 首字母 vs 分片名、key 内重复词、词字数 ≠ aux 音节数、aux 缺 key/缺词频、aux.w 里有词不在任何 key 下、
   一词多 key（多音，只记 note 不判错，实测 305 条如 `凹→ao/wa`）。
   现装分片本身有 **681 处存量瑕疵**（儿化词 `挨个儿`/`倍儿`：key 三音、aux 单音），
   所以检查器会拿 `--base` 对照，**既有条目降级成 note，只有新增条目硬判** —— 不让旧账挡住新词入库。
   本轮结果：`CHECK OK: 无硬错误`（存量 681 处已在 note 里如实计数）。
5. CC-CEDICT 路径回归：拿 2 行合成 cedict 跑了一遍老模式，
   `{"source": "CC-CEDICT", "keys": 2, "shards": 2, "bytes": 37, "per_key": 12, "entries_used": 2, "lines_skipped": 0}`，
   `shards/m.json = {"mao":["猫"]}` / `shards/g.json = {"gaoxing":["高兴"]}` —— 老输出形状没变。

## 4 产物

| 路径 | 说明 |
|---|---|
| `out/pinyin-lexicon-20261203/pinyin-lexicon-20261203.tar.gz` | **交付 tar**，2 253 231 B，sha256 `a75c9a04be632f5fa552ecef3caa6dcd4ef811f9a3aa0b99cda8cb6af8d47ea0`，内含 `shards/` `aux/` `META.json` `extras.tsv`（50 个条目） |
| `out/pinyin-lexicon-20261203/{shards,aux}` | 展开后的新词库（23 + 23 文件，5 968 973 B） |
| `out/pinyin-lexicon-20261203/META.json` | 计数/字节/口径/输入 sha256 |
| `out/pinyin-lexicon-20261203/extras.tsv` | 2980 条新增词逐条审计 |
| `out/pinyin-lexicon-20261203/base-from-device-20261203/` | 改前词库副本（设备 `/usr/share/elden-pinyin` 只读拉回，供复现基线与回滚） |
| `scripts/gen-pinyin-lexicon.py` | 生成器（富化模式） |

安装（**本轮未执行**，本任务禁止写设备；tar 覆盖的是同 23 个文件、文件内容整体替换，不会留旧 key）：

```sh
scp out/pinyin-lexicon-20261203/pinyin-lexicon-20261203.tar.gz root@192.168.7.1:/tmp/
ssh root@192.168.7.1 'tar -C /usr/share/elden-pinyin -xzf /tmp/pinyin-lexicon-20261203.tar.gz && \
    printf kkkk | ELDEN_PINYIN_LIMIT=20 /usr/local/bin/elden-pinyin-completer'
# 期望第一行 = 坎坎坷坷；回滚 = 解 open 前的 base 副本或重装旧词库包
```

装完**不需要重启会话**（completer 每键重 spawn 且每键重读分片；单字索引缓存 `index-v4.json` 与分片无关）。

## 5 边界（没做什么）

- **没改 completer 匹配逻辑**（`packaging/elden-userland/files/usr/local/bin/elden-pinyin-completer` 未动；
  v5.1 五档匹配足够，T99 §边界明确不许动）。
- 没复活「按首字母猜单字」兜底（v5.1 已因噪音删除）。
- 没引入新依赖到设备：completer 仍只用 `shards/` + `aux/`；`pypinyin` 只在**生成期**用到。
- 没动 rime / essay 词频（`aux/w` 沿用现装 jieba 词频表，只补新词的频次）。

## 6 风险 / 待办

1. **设备侧端到端未实测**（禁写设备）：判据 1/2/3 与计时都是宿主跑仓内源件 + 设备只读的解析增量拼出来的。
   上机一条命令即可收口（§4），并把 §1.1 的宿主数字换成设备实测。
2. **`dddd` 第 6 位多了 `滴滴答答`**（前 5 不变）——新增拟声词，符合预期但会改变「完全一致」的严格口径。
3. **多音字读音**：拼音取 pypinyin 默认读音，长尾里若有读错的成语，key 会指向一个非规范拼写
   （不影响既有词，只是那个词用规范全拼查不到）；32 条 rime 交叉样本里 1 条不一致已按普通话规范取舍（§2）。
4. **`l`（习用语）档偏宽**：含 `通信接口/发行中心` 这类技术复合词；更窄见 §2 末。
5. **既有词库的 681 处儿化词瑕疵**（key 三音 / aux 单音）本轮只记账未修 —— 修它要改 key 或 aux，
   属于独立一笔（会动既有词的可达性），不在 T99 范围。
6. **两个文档索引门本轮未刷新**（`reports/README.md` 超出本任务允许的文件域，不许我改）：
   `scripts/reports-index.py --check` → `reports/README.md 过期：重新跑 scripts/reports-index.py`；
   `scripts/reports-orphan-check.py --check` 的孤儿清单里本报告在列（同批还有另外 3 篇 20261203 的 lane 报告：
   `bot-review-sweep-20261203.md`/`d10-monitor-20261203-b.md`/`device-regression-topbar-orientation-20261203.md`，
   这三篇同样不在 `reports/README.md` 里 ⇒ 即使不收我这篇，索引也已经需要重新生成一次）。
   `out/` 两道账本门现测是绿的：`out-manifest-check.py` = WARN 1（与本目录无关）、`out-status.py --check` = 缺登记 0。

---

## 6 设备上机（父代理，2026-12-03T09:1xZ）

安装（回滚件先做）：`tar -C /usr/share -cf /root/pinyin-backup-20261203.tar elden-pinyin`（5 765 120 B）→
`device-ctl put out/pinyin-lexicon-20261203/pinyin-lexicon-20261203.tar.gz /tmp/`（sha `a75c9a04…` 两侧一致）→
`tar -C /usr/share/elden-pinyin -xzf /tmp/pinyin-lexicon-20261203.tar.gz`；`du -sh` 5.6 M → **6.0 M**，`du -sb` = **6 111 233 B**。

| 判据 | 设备实测（`ELDEN_PINYIN_LIMIT=20`，日志关） |
|---|---|
| `kkkk` | **坎坎坷坷**（改前 = 空） |
| `sjds` | 神经毒素（不变） |
| `zhongguo` 前 5 | 中国, 中国共产党, 中国科学院, 中国地质大学, 中国证监会（**不变**） |
| `dddd` 前 5 | 弹道导弹, 单打独斗, 叮叮当当, 地地道道, 点点滴滴（不变；第 6 = 滴滴答答） |
| `jjjj` | 将计就计, 斤斤计较（不变） |
| `kankankeke` | **坎坎坷坷** 居首，其余单字照旧 |
| 单次耗时（设备本机，各 5 次均值） | kkkk **26 ms** · sjds **42 ms** · zhongguo **40 ms**（门槛 < 60 ms） |
| 体积增幅 | shards+aux +4.31%（lane 读数）；设备整目录 `du -sb` 6 111 233 B（含 `extras.tsv`/`META.json`），< 30% 门槛 |

**未单独验收**：OSK 里逐键打出 `kkkk` 的端到端（pipe 补全器路径未改，且 completer 每键重 spawn、直接调用即同一二进制）；如需目视归下一窗。
回滚 = `tar -C /usr/share -xf /root/pinyin-backup-20261203.tar`（或重装旧词库包）。
