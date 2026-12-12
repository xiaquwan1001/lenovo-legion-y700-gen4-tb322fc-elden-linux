# droidloom #119 评论投递（r89, 2026-12-12）

任务：对 `denialwm/droidloom` issue #119 投递 `patches-userland/droidloom-camera-stub-20261212/UPSTREAM-NOTE.md` 的英文正文。
本轮**只做发帖 + 回读 + 台账**，未触设备、未动 droidloom 升级、未改 `TASKS/**`/`versions/**`、未 commit。

## §0 结论表

| 项 | 值 |
|---|---|
| 发出？ | **已发出**（一次，无重试） |
| issue | #119 `[Feature Request] Support Host Camera Forwarding on Desktop Linux`（`state=OPEN`，与草稿对题） |
| comment id | **7649240748** |
| comment URL | https://github.com/denialwm/droidloom/issues/119#issuecomment-7649240748 |
| 回读结论 | **实质逐字一致**（仅尾部多 1 个换行；`strip()` 后 byte-identical） |
| 正文 sha256 | `8c78b5e5c42ad801f22f7ad943ee47c24800f89c1a04d1c2b96f076726417f37`（2210 B / 17 行） |
| 硬线自查 | 三条全过（§2.2） |
| 台账 | `patches-userland/droidloom-camera-stub-20261212/SENT.md` |

## §1 发前查重读数（硬门）

```
$ gh auth status            → ✓ Logged in to github.com account xiaquwan1001 (keyring)
                              Token scopes: 'gist', 'read:org', 'repo', 'workflow'   (token 未打印)
$ gh issue view 119 -R denialwm/droidloom --json state,title,comments \
      --jq '{state, title, n:(.comments|length)}'
{"n":0,"state":"OPEN","title":"[Feature Request] Support Host Camera Forwarding on Desktop Linux"}
```

- 首次调用遇到传输层错误 `Post "https://api.github.com/graphql": EOF`（网络瞬断，非响应内容），原样重试只读查询后成功；投递前再次复核，仍是 `state=OPEN, n=0`。
- 判据：`state=OPEN` 且 `comments=0` ⇒ 无重复、无他人已给出同样做法 ⇒ 放行。

## §2 正文 sha 与硬线自查

### §2.1 正文抽取与 sha

正文 = `UPSTREAM-NOTE.md` 两条 `^---$` 之间的英文段（`sed -n '/^---$/,/^---$/p' | sed '1d;$d'`），仅裁掉首尾空行，**措辞零改动**。
草稿文件本体未修改，故无「改草稿再发」环节。

```
out/droidloom-119/comment-body.txt   2210 B / 17 行
sha256  8c78b5e5c42ad801f22f7ad943ee47c24800f89c1a04d1c2b96f076726417f37
```

结构：6 段叙述 + 1 个 3 条 bullet（`dumpsys` 三态读数）+ AI 披露行（无 fenced 代码块）。正文首行 `I hit this on a desktop-Linux host …`，末行 = AI 披露行。

### §2.2 三条硬线

| 硬线 | 判据 | 结果 |
|---|---|---|
| ① 无本机私有信息 | `xuqianhui`=0、`/home/`=0、`TB322FC`=0、`elden`=0、`Y700`/`y700`=0、`SM8750`=0、`Lenovo`/`legion`/`Legion`/`拯救者`=0、`TASKS/`=0、`droidloom-camera-stub`=0、内部编号 `h49`/`r88`/`r87`=0 | **通过** |
| ② AI 披露行在位 | 末行 `Note: this experiment was carried out by me with AI assistance; the measurements above are mine and reproducible.` | **通过** |
| ③ 只写直接相关 | 内容限于：cell 侧已完整、仅枚举缺失 → stub 做法与 API 面（`Properties.Get("org.braun.Camera1","Cameras")`、`Connect()` → `NotSupported`）→ 0/1/0 三态与 `dumpsys` 读数 → `RETRIES≈30×2 s` 时序 → 真缺的是数据面（libcamera/shared buffer/`SOCK_SEQPACKET`、`braun.rs`）。无其它无关工作、无产品/平台特例式表述 | **通过** |

## §3 回读 diff 原文

```
$ gh api repos/denialwm/droidloom/issues/comments/7649240748 --jq .body > out/droidloom-119/readback.txt
$ diff -u out/droidloom-119/comment-body.txt out/droidloom-119/readback.txt
--- out/droidloom-119/comment-body.txt  2026-12-12 17:34:42 +0800
+++ out/droidloom-119/readback.txt      2026-12-12 17:35:18 +0800
@@ -15,3 +15,4 @@
 … (unchanged context line 15) …
 Note: this experiment was carried out by me with AI assistance; the measurements above are mine and reproducible.
+
```

- 唯一差异 = 尾部一个换行（`jq` 打印 + 服务端已存尾换行）；正文字节长度 2210 → 2211 全部由该换行解释。
- 等价性判定：Python `a.strip() == b.strip()` → `True`（**实质逐字一致**）。
- 回读 sha256（文件形态，含该换行）：`6c7efff55a14d966c2a3e308529b9e3faa432c6ec21a8d39919703ec3fd280a1`。
- 服务端侧复核：`gh api … --jq '.body|length'` → **2210**，与发出原件字节数完全相等 ⇒ 存储侧无任何修改（纯 ASCII 正文，字符数=字节数）。
- 服务端元数据：`id=7649240748`、`user=xiaquwan1001`、`author_association=NONE`、`created_at=2026-12-12T09:35:14Z`。

## §4 台账指针

- `patches-userland/droidloom-camera-stub-20261212/SENT.md` —— 日期时间（UTC）、issue/comment id/URL、正文 sha256、回读结论、AI 披露行原文、发前查重读数。
- 正文副本 `out/droidloom-119/comment-body.txt`、回读副本 `out/droidloom-119/readback.txt`（`out/` 不入库）。
- 上游输入：`reports/h49-h50-land-r88-20261212.md`、`reports/droidloom-cam-sensor-feasibility-r87-20261212.md` §2.1。

## §5 改动文件与残留

改动文件：

- 新增 `reports/droidloom-119-comment-r89-20261212.md`（本文件）
- 新增 `patches-userland/droidloom-camera-stub-20261212/SENT.md`（台账）
- 改 `patches-userland/droidloom-camera-stub-20261212/UPSTREAM-NOTE.md`：仅头部状态块改为「已投递」并指向台账；正文段零改动（重抽 sha256 仍为 `8c78b5e5…7f37`）
- `out/droidloom-119/comment-body.txt`、`out/droidloom-119/readback.txt`（`out/` 已入 `.gitignore:53`，不入库）

残留：

- 正文末尾承诺「如需要可给出 stub 与 D-Bus policy 原文」；若 maintainer 索取，属**下一轮需批准**的动作（本轮不发件）。
- 未监控后续回复（本轮范围不含）。`TASKS/**`、`versions/**` 未改，未 commit（L0 做）；暂存区为空。
