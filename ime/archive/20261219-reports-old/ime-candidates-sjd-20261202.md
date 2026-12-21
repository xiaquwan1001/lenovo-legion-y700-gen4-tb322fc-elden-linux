# 中文候选质量：简拼（`sj`/`sjd`）无候选的根因与修复（2026-12-02）

- 设备：TB322FC/elden，Debian trixie，phosh 0.59.0-elden1，OSK = 自编 `phosh-osk-stevia` 0.59.0
  （`/usr/local/bin/phosh-osk-stevia --allow-replacement`，现役 pid 1830，schema = `mobi.phosh.osk`）。
- **会话用户 = `xuqianhui1001`（uid 1001，`/home/xuqianhui1001`）**，不是 `xuqianhui`
  （`/home/xuqianhui` 只有 root 属主的 `y700-elden` 目录）。本轮所有 gsettings/引擎基测都按 1001 走。
- 本轮真机写操作只有两处：装 `/usr/local/bin/elden-pinyin-completer`（v4）与
  `/usr/share/elden-pinyin/aux/*.json`（新数据件）；**gsettings 一个也没改**（见 §5，现值本来就对）。
- 未按用户键、未重启会话/设备/OSK 进程（pipe completer 每键 spawn，换件即时生效）。

---

## 0. 结论（先看这段）

| 问题 | 结论 |
|---|---|
| 为什么“候选引擎是 `cat`” | **不是。** 父代理本轮读到的是 **root 的 dconf**：root 的 `/mobi/` 子树为空 ⇒ 三个键都读成 schema 默认值（`command='cat'`、`default=''`、`completion-mode=['hint']`），与实测值逐字相同（§1.2）。**会话用户**的真值是 `default='pipe'` + `command=/usr/local/bin/elden-pinyin-completer` + `['hint','manual']`——接线本来就是对的，`cat` 从未在用户会话生效。 |
| 为什么 `sj` 没有真候选 | **引擎能力缺口**：v3 只把「整串全拼」当 key（`shouji` → 收集），**简拼/首字母缩写完全没有匹配路径**，于是 `sj`/`sjd`/`zjk`/`dj` 全部返回 **0 行**（不是返回错的字，是 stdout 空）。日志里能看到用户真实按键正是这些简拼串（§3.2）。 |
| 第二个质量缺口 | **单字表整体错位**：`pypinyin.pinyin_dict` 的读音是**带调符号**的（`nǐ`/`cè`），v3 直接 `[^a-z]` 剥字符 ⇒ 元音被剥掉，读音退化成 `n`/`zh`/`bn`。实测 53177 条读音里 **52897 条被改坏**，425 个真音节里 **247 个整个缺失**，反而多出 217 个假音节键（`b`/`ch`/`zn`/`bio`…），这就是 `d` → 大/堤/低/嫡、`z` → 侧/姐/事/匝/咱 这类怪候选的来源。 |
| 修法 | 引擎升 v4（**一处文件**）：①声调归一化 ②按音节做「每音节可只打前缀」的匹配（全拼/简拼/混合一条路）③跨 key 排序用 aux 索引（音节边界 + 现代词频），删掉 v3 的两段拼接垃圾兜底。 |
| 效果 | `sj` → 20 个真词（世界/时间/世纪/设计/实际/…），`sjd` → 9 个（四季豆/松紧带/塑胶袋/…），`d` → 的/到/都/等/对/地/大，`wmen` → 我们（原来出「凹们」）。 |
| 仍缺 | `涉及到`/`收集到` **不在** CC-CEDICT 分片里（§7.1），要它们出现得换词库来源（数据都已就位，见 §7.1 的下一步）。 |
| 真机按键 | 未代按键 ⇒ 端到端「按键→候选条」未由本人复验；已做的替代验证 = 用 **OSK 进程真实 env/cwd** 复现 pipe 调用（§6.2）+ 引擎日志。用户验证步骤见 §8。 |

---

## 1. 现场：谁在读配置，读到什么

### 1.1 会话产物（用户身份读，`setpriv --reuid=1001 … HOME=/home/xuqianhui1001`）

```
$ gsettings get mobi.phosh.osk.Completers default
'pipe'
$ gsettings get mobi.phosh.osk.Completers.Pipe command
'/usr/local/bin/elden-pinyin-completer'
$ gsettings get mobi.phosh.osk completion-mode
['hint', 'manual']
$ dconf dump /mobi/phosh/osk/
[/]
completion-mode=['hint', 'manual']
ignore-hw-keyboards=true
osk-features=['key-indicator']
schema-migration=uint32 1

[completers]
default='pipe'

[completers/pipe]
command='/usr/local/bin/elden-pinyin-completer'
```

### 1.2 父代理本轮读到的那组值 = **root 的 dconf**（不是用户会话）

```
# root 身份
$ gsettings get "mobi.phosh.osk.Completers.Pipe command"   → 'cat'
$ gsettings get "mobi.phosh.osk.Completers default"        → ''
$ gsettings get "mobi.phosh.osk completion-mode"           → ['hint']
$ dconf dump /mobi/                                        → （空）
```

三个值 **逐字等于 `mobi.phosh.osk.gschema.xml` 的默认值**（`command` 默认 `'cat'`、`default` 默认 `''`、
`completion-mode` 默认 `['hint']`，设备 `/usr/local/share/glib-2.0/schemas/mobi.phosh.osk.gschema.xml`）。
这同 `archive/20261219-reports-old/osk-stevia-blank-row-20261202.md` §7.1 记的坑同源：**以 root 读 gsettings 读到的是 root 的 dconf**。
⇒ 「`cat` 是 12-02 排 blank-row 时的临时手段」这一假设 **不成立，也没必要找记录**：用户 dconf 里从来没有 `cat`。

### 1.3 引擎确实在被调用（不是「没接上」）

`/run/user/1001/elden-pinyin-calls.log`（v3 引擎自己写的日志）里就有用户真实按键：

```
16:30:02	8ms	warm	preedit='s'	out=['塞', '嘶', '司', '丝', '寺']
16:30:03	3ms	warm	preedit='sd'	out=[]
16:30:04	5ms	warm	preedit='d'	out=['大', '堤', '低', '嫡', '底']
16:30:04	3ms	warm	preedit='dj'	out=[]
16:30:05	3ms	warm	preedit='djs'	out=[]
16:30:09	3ms	warm	preedit='d'	out=['大', '堤', '低', '嫡', '底']
16:30:12	7ms	warm	preedit='z'	out=['侧', '姐', '事', '匝', '咱']
16:30:12	4ms	warm	preedit='zj'	out=[]
16:30:13	4ms	warm	preedit='zjk'	out=[]
```

⇒ 用户打的就是简拼（`sd`/`dj`/`djs`/`zj`/`zjk`），引擎每次都返回**空 stdout** ⇒ 候选条没东西可选。

---

## 2. 数字表（原始 stdout，`tr '\n' '/'` 只为排版；每条都是完整候选列表）

命令模板（设备侧，会话用户身份）：

```
printf '%s' '<preedit>' | <引擎>        # stdin = preedit，stdout = 每行一个候选
```

`ELDEN_PINYIN_LIMIT=20`（来自 `/etc/environment`，OSK 进程 env 里实读确认）。

| 测试向量 | 改前（v3，git HEAD 件；`/root/elden-pinyin-completer-v3-20261202`） | 改后（v4，在役件） |
|---|---|---|
| `sj` | n=0 `` | n=20 `世界/时间/世纪/设计/实际/书记/事件/省级/数据/手机/随即/涉及/升级/上级/宋江/神经/三级/睡觉/赛季/收集` |
| `sjd` | n=0 `` | n=9 `四季豆/松紧带/塑胶袋/三角带/三角凳/时间点/数据段/司兼导/苏金达` |
| `zjk` | n=0 `` | n=3 `张家口/找借口/撞击坑` |
| `dj` | n=0 `` | n=20 `大家/打击/当即/大军/大街/东京/当局/等级/当今/登记/大将/道教/冬季/动静/代价/多久/道具/缔结/大局/度假` |
| `djs` | n=0 `` | n=13 `地级市/独居石/大奖赛/倒计时/胆结石/垫脚石/点金术/奠基石/独角兽/大祭司/点击数/点金石/地检署` |
| `sjw` | n=0 `` | n=3 `神经网/十进位/社交舞` |
| `sjdjs` | n=0 `` | n=0 ``（词库里没有 5 音节 s-j-d-j-s 词，见 §7.1） |
| `sjd.`（含标点） | n=0 `` | n=0 ``（引擎只接受 `[a-z]+`，与 v3 同口径） |
| `ni` | n=20 `你/呢/泥/尼/拟/逆/腻/妮/霓/倪/溺/匿/乃/内/哪/啮/奈/奶/孽/幸` | n=12 `你/呢/泥/尼/拟/逆/腻/妮/霓/倪/溺/匿` |
| `nihao` | n=1 `你好` | n=2 `你好/年号` |
| `zhongguo` | n=1 `中国` | n=1 `中国` |
| `women` | n=1 `我们` | n=1 `我们` |
| `wmen`（少打一个元音） | n=1 `凹们` ← 两段拼接垃圾 | n=4 `我们/威猛/王猛/外蒙` |
| `d` | n=16 `大/堤/低/嫡/底/地/帝/弟/堵/度/妒/勺/塌/塔/土/宅` | n=20 `的/到/都/等/对/地/大/道/得/但/多/当/打/带/点/党/段/东/定/队` |
| `xuexi` | n=2 `学习/血洗` | n=12 `学习/血洗/学校/血腥/血型/雪线/血象/学衔/雪鞋/雪蟹/血胸/宣恩县` |
| `shi` | n=18 `是/时/使/事/市/式/师/石/十/似/史/实/匙/晒/殖/筛/色/谁` | n=20 `是/时/使/事/市/式/师/石/十/似/史/实/世/什/仕/侍/势/匙/嗜/嘘` |
| `shijian` | n=9 `时间/事件/实践/始建/世间/识见/尸检/视奸/适间` | n=12 `时间/事件/实践/始建/世间/识见/尸检/视奸/适间/石匠/尸僵/时间囊` |

对照电脑上的参考行为（用户给的口径）：

- `sj` 期望「收集/涉及/数据…」⇒ 本机 **三个都在前 20**（#9 数据、#12 涉及、#20 收集），前三是 世界/时间/世纪。
- `sjd` 期望「涉及到/收集到」这类多字词 ⇒ 本机出的是同类 3 音节词（时间点/数据段/三角带…），
  但 **`涉及到`/`收集到` 本身不在词库里**（§7.1，这是词库覆盖问题，不是匹配问题）。

---

## 3. 根因（三条，逐条可复现）

### 3.1 单字索引被声调符号改坏（候选质量差的底层原因）

`pypinyin.pinyin_dict[ord('你')] = 'nǐ'`、`[ord('侧')] = 'cè,zè,zhāi'`。v3 的

```python
syl = re.sub(r"[^a-z]", "", part.strip().lower())     # 'nǐ' → 'n'，'cè' → 'c'
```

把带调元音当非法字符剥掉。设备上实测：

```
$ python3 -c "…按 v3/新口径各扫一遍 pinyin_dict…"
readings: unchanged 280 changed by tone-normalisation 52897
distinct syllables old 281 new 425
old-only sample ['b', 'bio', 'bn', 'bng', 'c', 'ch', 'chn', 'chng', 'cho', 'chung', 'cn', 'cng', 'co', 'd', 'dio', 'dn', 'dng', 'do', 'f', 'fi']
new-only count 247
```

即 425 个真音节里 247 个在 v3 索引里**完全不存在**，却长了 217 个假键（缓存件实例：
`$HOME/.cache/elden-pinyin/index.json` 里键数 217，含 `bn/cn/dn/zo/zh`）。

### 3.2 完全没有简拼匹配路径（`sj` 空候选的直接原因）

v3 的候选来源只有四条：`WORDS` 硬表 → `shards[<首字母>]` 的**整串全拼 key** → 单字索引 → 两段拼接。
分片是按「全拼音节串」做 key 的（`s.json` 里 `shouji`/`shiji`/`shuju` 都有，`sj`/`sjd` **没有**）：

```
$ python3 -c "import json;d=json.load(open('/usr/share/elden-pinyin/shards/s.json'));print(len(d),d.get('sj'),d.get('sjd'),d.get('shiji')[:4])"
6787 None None ['世纪', '实际', '时机', '事迹']
```

⇒ `sj` 走不到任何一条路径，直接 `return` 空 stdout。这也是 §1.3 日志里 `sd/dj/djs/zj/zjk` 全 `out=[]` 的原因。

### 3.3 排序没有跨 key 可比信号 + 垃圾兜底

简拼一命中就是几十个不同 key 的词（`sj` = 世纪/实际/涉及/收集/数据/世界/手机…），
分片里只有「同一 key 内」的词频序，没有跨 key 词频 ⇒ 只能按字母序排（实测原型版本 `sj` 第一位是
「赛季」，因为 `saiji` 字母序在 `sheji` 前面）。同时 v3 的兜底把 preedit 劈两半各取首字拼起来，
`wmen` 因此出「凹们」。

---

## 4. 改动

### 4.1 引擎 `/usr/local/bin/elden-pinyin-completer`（v3 → v4，单文件）

| 项 | 值 |
|---|---|
| 仓内源 | `packaging/elden-userland/files/usr/local/bin/elden-pinyin-completer`（= 设备件唯一副本） |
| 大小 | 8938 B → **13760 B** |
| sha256 | `d7392e918163692d034f9451ebff3504ae544a9a571ba6330112f5472e3c4cec` → **`7e79eb1880dc5399e3c574839f1312db361dd03be23903cdd40e7a46acdefac5`** |
| 设备备份（回退件） | `/root/elden-pinyin-completer-v3-20261202`（8938 B，sha `d7392e91…`） |

三处改动，逐条对应 §3：

1. `norm_syl()`：先过声调表（`āáǎà…ü→v`，与 `scripts/gen-pinyin-lexicon.py` 的 `TONE` 同表）再剥字符 ⇒ 修 §3.1。
2. `match_syllables()` + aux 音节切分：preedit 按「每音节至少打 1 个前缀字母」匹配
   （`sj` = `sh`+`j` 前缀、`shouji` 全打、`wmen` = `wo` 的前缀 `w` + `men` 全打）⇒ 全拼/简拼/混合一条路，修 §3.2。
3. 排序：`(松散度, -词频, 音节数, key)`，松散度 = 没打全的音节吃掉的字母数（保证 `xuexi` 先出「学习」而不是
   频次更高但只糊弄上前缀的「学校」）；删除两段拼接兜底 ⇒ 修 §3.3。
4. 缓存版本位 `VERSION = 4`，单字表缓存改名 `index-v4.json`、现场切分缓存改名 `segs-v4-<字母>.json`
   ⇒ 旧缓存（被 3.1 污染的 `index.json`）不会被继续读取（旧件已删，见 §6.4）。

### 4.2 新数据件 `/usr/share/elden-pinyin/aux/*.json`（23 个，3.4 MB）

内容：`{"syl": {"shouji": "shou ji", …}, "w": {"收集": 13379, …}}` —— 每首字母一片，与 `shards/` 一一对应。

| 项 | 值 |
|---|---|
| 覆盖 | 80127 个 key / 104055 个词条（= 分片全集） |
| 音节来源 | `/usr/share/rime-data/build/luna_pinyin.table.txt`（rime luna，`词<TAB>拼音(空格分音节)<TAB>权重`）命中 2290/6787（s 片）；未命中 53270 个 key 用「合法音节集 + 恰好 N 个音节」DP 切分兜底（合法音节集 = rime 表里出现过的 423 个音节） |
| 词频来源 | jieba `dict.txt`（`词 频次 词性`，349046 行，sha256 `7197c3211ddd98962b036cdf40324d1ea2bfaa12bd028e68faa70111a88e12a8`，与 `gen-pinyin-lexicon.py --freq` 同一份；原件已从 `/tmp` 存到 `~/elden-cache/jieba_dict-20251121.txt`，sha 同上，便于重生成） |
| **不用** rime 自带词频的原因 | rime 预设词表（`essay.txt`）缺现代常用词：`数据`/`手机`/`时间`/`实际`/`世纪` 全 0，而 `世界` 84532 ⇒ 按它排序 `sj` 首位是「世界」且「数据」进不了榜（实测过一版） |
| 逐个 sha256 | 见 `packaging/elden-userland/MANIFEST.tsv`（23 行 `…/elden-pinyin/aux/*.json`，`kind=data`）；`s.json` = `79fef66c844c175d6cc2ae26855ff9ba89e11c52c423702642aa65eff1e3e2d2` |

生成器（新）：`scripts/gen-pinyin-aux.py`。设备上跑：

```
scp /tmp/jieba_dict.txt root@192.168.7.1:/tmp/
ssh root@192.168.7.1 'cd /tmp && python3 gen-pinyin-aux.py \
    --shards /usr/share/elden-pinyin/shards --out /tmp/aux-out --freq /tmp/jieba_dict.txt'
# → /tmp/aux-out/aux/*.json（23 件）；耗时 3896 ms；stats:
#   table entries: 498853 (syllables: 423), rime freq entries: 427, jieba freq entries: 349046
#   TOTAL keys=80127 words=104055 rime-missed-keys=53270
```

⚠️ 生成器**必须在设备上跑**（rime 数据 + `python3-pypinyin` 在设备；宿主没有 pypinyin、也没有 rime 数据），
产出的 `aux/*.json` 已随仓入库（`packaging/elden-userland/files/usr/share/elden-pinyin/aux/`）。

### 4.3 其它仓内改动

| 文件 | 改动 |
|---|---|
| `packaging/elden-userland/MANIFEST.tsv` | 引擎行 sha/size 更新；新增 23 行 aux（`kind=data`, mode 644）。`tools/verify.sh` §A 复核 **146 行全 ok**。 |
| `scripts/gen-pinyin-aux.py` | 新件（§4.2） |
| `scripts/check-ime-candidates.sh` | 新件：本报告 §2 判据的可重跑门（简拼必须 ≥1 候选 + 期望词必须出现 + gsettings 接线），`bash scripts/check-ime-candidates.sh` ⇒ `FAIL=0` |
| `scripts/README.md` | 由 `gen-scripts-index.py` 重新生成（新增 `gen-pinyin-aux.py` 条目） |
| `archive/20261219-reports-old/ime-candidates-sjd-20261202.md` | 本报告 |

未碰：`patches/upstream/`、`/usr/local/bin/phosh-osk-stevia`（0.59 二进制）、任何 gsettings 键、`/etc/environment`。

---

## 5. gsettings：**未做任何改动**（原值 = 现值）

| 键（会话用户 1001） | 改前 | 改后 | 回退命令 |
|---|---|---|---|
| `mobi.phosh.osk.Completers default` | `'pipe'` | `'pipe'`（未改） | 若被误改：`gsettings set mobi.phosh.osk.Completers default 'pipe'` |
| `mobi.phosh.osk.Completers.Pipe command` | `'/usr/local/bin/elden-pinyin-completer'` | 同（未改） | `gsettings set mobi.phosh.osk.Completers.Pipe command '/usr/local/bin/elden-pinyin-completer'` |
| `mobi.phosh.osk completion-mode` | `['hint', 'manual']` | 同（未改） | `gsettings set mobi.phosh.osk completion-mode "['hint', 'manual']"` |
| `mobi.phosh.osk.Completers sources` | `['emoji', 'keyword']` | 同（未改） | 无需动 |

（在用户会话里执行要带环境：`setpriv --reuid=1001 --regid=1001 --init-groups env DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1001/bus XDG_RUNTIME_DIR=/run/user/1001 HOME=/home/xuqianhui1001 gsettings …`）

`completion-mode` 已含 `manual`，所以 `pos-input-surface.c:2343-2370` 不会因 manual 存在而把
`completion_enabled` 强关；候选条的**显隐**仍是独立问题（`completion_enabled` 需要客户端声明
`CONTENT_HINT_COMPLETION`，`completer_composes_by_itself()` 只认名字 `"Rime"`）——见 §7.2。

---

## 6. 验证

### 6.1 离线基测（用户身份，独立缓存目录，改前/改后各跑一遍）

见 §2 的表。命令（改前用 git HEAD 件，改后用在役件）：

```
$ git show HEAD:packaging/elden-userland/files/usr/local/bin/elden-pinyin-completer > /tmp/v3.py
$ printf 'sj' | setpriv --reuid=1001 … python3 /tmp/v3.py         → （空）
$ printf 'sj' | setpriv --reuid=1001 … /usr/local/bin/elden-pinyin-completer → 世界/时间/世纪/…
```

### 6.2 用 OSK 进程的真实 env/cwd 复现 pipe 调用（不代按键）

`pos-completer-pipe.c` 用 `g_shell_parse_argv` 取 argv、`g_subprocess_*` 继承 OSK 的 env，stdin=preedit、stdout=逐行候选。
于是直接取 OSK 进程的环境复现：

```
$ P=$(pgrep -f "[p]hosh-osk-stevi")      # comm 截断到 15 字符，pkill -x 永不命中
$ tr '\0' '\n' < /proc/$P/environ | grep -E 'ELDEN|HOME|LANG'
HOME=/home/xuqianhui1001
LANG=zh_CN.UTF-8
ELDEN_PINYIN_LIMIT=20
…
$ printf 'sj' | setpriv --reuid=1001 … env <上面那份 env> /usr/local/bin/elden-pinyin-completer
世界/时间/世纪/设计/实际/书记/事件/省级/数据/手机/随即/涉及/升级/上级/宋江/神经/三级/睡觉/赛季/收集
$ printf 'sjd' | …（同）
四季豆/松紧带/塑胶袋/三角带/三角凳/时间点/数据段/司兼导/苏金达
```

### 6.3 TTFT（spawn 到 stdout，含 python 启动）

| 场景 | 耗时 |
|---|---|
| 冷启动（删 `index-v4.json` 后第一次；重建单字表并写回） | 229 ms，仅一次 |
| 热 `sj`（20 候选，s 片 305 KB aux） | 33–38 ms（引擎内部 3–19 ms，日志口径） |
| 热 `sjd` | 36–43 ms |
| 热 `ni`（单字路径） | 22 ms |
| 改前 v3 同向量 | 17–27 ms |

⇒ 每键多 ~10–20 ms，仍在「按键到候选条刷新」无感区间。

### 6.4 缓存与权限

```
$ ls -l /home/xuqianhui1001/.cache/elden-pinyin/
-rw-r--r-- 1 xuqianhui1001 xuqianhui1001 27668  12月 2 17:08 index-v4.json     ← v4 建（用户属主）
（v3 时代的 index.json 已删：v4 不再读它，留着只会在排障时误判）
$ ls -ld /var/cache/elden-pinyin/          → root 属主空目录（引擎写不进就降级到用户缓存，v3/v4 同行为）
$ ls -l /usr/share/elden-pinyin/aux | head → root:root 644
```

### 6.5 仓库侧门禁

```
$ bash scripts/check-ime-candidates.sh
check-ime: user uid=1001 home=/home/xuqianhui1001 target=root@192.168.7.1
check-ime: aux 分片 23 个
check-ime: ok   'sj' n=20 前3=世界 时间 世纪
check-ime: ok   'sjd' n=9 前3=四季豆 松紧带 塑胶袋
check-ime: ok   'djs' n=13 前3=地级市 独居石 大奖赛
check-ime: ok   'zjk' n=3 前3=张家口 找借口 撞击坑
check-ime: ok   'wmen' n=4 前3=我们 威猛 王猛
check-ime: ok   'd' n=20 前3=的 到 都
check-ime: ok   'nihao' 首选=你好
check-ime: ok   'zhongguo' 首选=中国
check-ime: ok   'shouji' 首选=手机
check-ime: ok   'xuexi' 首选=学习
check-ime: gsettings default='pipe' command='/usr/local/bin/elden-pinyin-completer' completion-mode=['hint', 'manual']
==== check-ime: FAIL=0 ====
```

（`scripts/check-ime-candidates.sh` 是本轮新增的可重跑门；它按**会话用户身份**跑在役件，
只断言「简拼有候选 + 期望词出现」，不断言排序，所以换词库后仍可用。）

```
$ bash packaging/elden-userland/tools/verify.sh
[A. MANIFEST ↔ files/ 自洽]  ok  146 行已核对
…（F 段两条 FAIL 与本次无关，见 §7.4）
==== verify: FAIL=2 WARN=0 ====
```

---

## 7. 剩余缺口（按影响排序）

### 7.1 词库覆盖：`涉及到`/`收集到` 根本不在分片里（**本报告未修**）

```
$ python3 -c "import json;d=json.load(open('/usr/share/elden-pinyin/shards/s.json'));print(d.get('shejidao'),d.get('shoujidao'))"
None None
```

`sjd` 只有 9 个候选，因为 CC-CEDICT 里符合 s-j-d 的 3 音节词就这 9 个。电脑上能出「涉及到/收集到」是因为
它的词库（sogou/fcitx5-libime/rime）收了这些现代词。**下一步（需要另立一项）**：
用现成数据重造词库 —— jieba `dict.txt`（349046 词，已在手）+ `pypinyin` 反查读音，产 `shards` 覆盖现代词汇
（`涉及到`/`收集到`/`手机号`/`数据库`…），`aux` 一并重生成。注意这条会换掉「词库来源」这个变量，
也会让分片体积上升（估 3–5×），要做体积/加载时间预算，所以本轮**没有**顺手做。

### 7.2 候选条显隐（独立问题，已有定因报告）

`pos_input_surface_is_completer_active()` 在「客户端不声明 `CONTENT_HINT_COMPLETION`」（Firefox 地址栏这类）
且 completer 名字不是 `"Rime"` 时返回 FALSE ⇒ 完成条整条不显示。定因与「重编 1 行」的修法见
`archive/20261219-reports-old/osk-stevia-blank-row-20261202.md` §0/§2.2（本轮不动 OSK 二进制）。

### 7.3 单字母/标点/退格语义

- `sjd.`（preedit 带标点）返回空 —— 与 v3 同口径（引擎只接 `[a-z]+`）。
- 空格选首选 / 数字选词 / 退格音节语义 **pipe 拿不到键事件**，属 §`patches-userland/stevia-059-20261129/README.md` §3 记的结构性限制。
- `d` 这类单字母查询现在走简拼路径（`的/到/都/…`，20 候选），不再走单字表 ⇒ 单字表里更少见的字只有在
  preedit 是该音节全拼（`de`/`dao`）时才出现。

### 7.4 与本轮无关的存量漂移（verify.sh 的两条 FAIL）

`/init` 与 `/usr/share/applications/elden-keyboard-settings.desktop` 设备与仓内副本不一致（本轮未触碰），
另有 `elden-ime-focusd`/`ffrumble`/`reboot2` 三个 ELF DIFF。**不是本轮引入**，按既有流程另案 sync+评审。

### 7.5 建议登记 PITFALLS（本轮未动 `PITFALLS/`，避免与并行 lane 抢编号）

1. **`pypinyin.pinyin_dict` 的读音带调符号**（`'nǐ'`、`'cè'`）：任何 `[^a-z]` 式清洗都会把元音剥掉，
   把 52897/53177 条读音、247/425 个音节改坏；必须先用声调表（`āáǎà…ü→v`）归一化。
2. **`gsettings get` 必须用会话用户身份读**（`setpriv --reuid=<uid> … DBUS_SESSION_BUS_ADDRESS` / `XAUTHORITY`）：
   root 读到的 `cat`/`''`/`['hint']` 全是 schema 默认值 —— 本轮父代理的第一版结论就是这么来的。

---

## 8. 用户按键最小验证（30 秒）

1. 解锁后点任意能出候选条的应用（终端 `xterm` 也行，先点一下 OSK 布局菜单里的「Word completion」把它切到 manual 也不是必须——`completion-mode` 已含 manual）。
2. 打 `sj` ⇒ 应看到 `世界 时间 世纪 设计 实际 …`（横向滑动可翻到 数据/手机/涉及/收集，共 20 个）。
3. 打 `sjd` ⇒ `四季豆 松紧带 塑胶袋 三角带 三角凳 时间点 数据段 司兼导 苏金达`。
4. 打 `d` ⇒ `的 到 都 等 对 地 大 道 得 但 …`（不再出现 堤/嫡/勺/宅）。
5. 打 `wmen` ⇒ 首选 `我们`（原来只有「凹们」）。
6. 想复看引擎日志：`ssh root@192.168.7.1 'tail -5 /run/user/1001/elden-pinyin-calls.log'`
   （每键一行，含 preedit 与前 5 个候选）。

---

## 9. 回退

```sh
# 1) 引擎回退到 v3（本轮装前件，已备份在设备）
ssh root@192.168.7.1 'install -m 755 -o root -g root \
    /root/elden-pinyin-completer-v3-20261202 /usr/local/bin/elden-pinyin-completer'

# 2) 回退后清缓存（v3 会自己重建旧的 index.json；v4 的 index-v4.json 留着也无害）
ssh root@192.168.7.1 'rm -f /home/xuqianhui1001/.cache/elden-pinyin/index-v4.json'

# 3) aux 数据件回退（v4 引擎不在时无消费者；删掉不影响 v3）
ssh root@192.168.7.1 'rm -rf /usr/share/elden-pinyin/aux'

# 4) 仓内回退（父代理统一提交前）
git checkout -- packaging/elden-userland/files/usr/local/bin/elden-pinyin-completer \
                packaging/elden-userland/MANIFEST.tsv scripts/README.md
rm -rf packaging/elden-userland/files/usr/share/elden-pinyin/aux scripts/gen-pinyin-aux.py
```

gsettings 无回退动作（本轮未改，§5）。
