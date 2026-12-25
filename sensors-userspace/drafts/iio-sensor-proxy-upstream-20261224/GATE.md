# GATE — iio-sensor-proxy 上游评论草稿（upstream-gate 复核记录）

- 复核日期：2026-12-24（CST），独立 reviewer subagent（只读复核 + 仅改本目录草稿）
- 目标：GitLab `hadess/iio-sensor-proxy`（freedesktop）
  - `issue-378-comment.md` → issue #378 https://gitlab.freedesktop.org/hadess/iio-sensor-proxy/-/work_items/378
  - `mr-383-comment.md` → MR !383 https://gitlab.freedesktop.org/hadess/iio-sensor-proxy/-/merge_requests/383
- 边界：未发帖、未 commit/push、未改 phosh 代码/设备，未改本目录外的任何文件。

## 1. 最终草稿

| 文件 | 行数 | 字符数 | sha256 |
|---|---|---|---|
| `issue-378-comment.md` | 9 | 1333 | `70a7ee084c513c44092d9de566eda344477308d7e3754c517352aeb4285f2d99` |
| `mr-383-comment.md` | 5 | 855 | `1eda758d18f317713417b0ec03f586a2adbe7a5333240d24023ca5bd6d9024f6` |

两份都在 GitLab reply 软线（12 行 / 22 行硬线）内；各含单一问题、`file:line` 证据、AI 披露行；
无自动 Release / 锁屏自动释放建议，不新开 issue/MR。正文里没有本地路径、本地 commit、原始时间戳、表格或 emoji。

## 2. 门禁结果（`upstream-gate check`，rc=0，FAIL=0，SKIP=0）

Receipt：`receipt-378.json`、`receipt-383.json`（同目录 `latest.json` 为最后一次运行的同内容副本，属正常行为）。
TTL：`2026-12-24T06:21:17Z`（生成后 4h；投递前须重跑）。

关键参数（两份相同，除 draft/thread/placement/attach-decision）：

- 共同：`--channel gitlab --kind reply --repo hadess/iio-sensor-proxy`
  `--dedup-evidence /tmp/ug-iio-dedup.json`（29 hits）
  `--channel-evidence /tmp/ug-iio-probe.json`
  `--flood-evidence /tmp/ug-iio-flood.json`
  `--topic-count 1 --reviewed-by "xuqianhui (author)"`
  `--peer-review sensors-userspace/drafts/iio-sensor-proxy-upstream-20261224/peer-review.json`
  `--env "iio-sensor-proxy 3.9 (tag 0085ddf), Debian arm64 phone, SSC accel; source read at tag 3.9"`
  `--changes "comment only, no patch"`
  `--attribution-evidence "…file:line / #432 URL…"`
- issue #378：`--thread /tmp/ug-iio-thread-378.txt`（issue #378 正文）
  `--placement "iio-sensor-proxy: issue #378 is the open one-shot/sampling-interval request"`
  `--attach-decision "attach:https://gitlab.freedesktop.org/hadess/iio-sensor-proxy/-/work_items/378"`
  `--receipt-file …/receipt-378.json`
- MR !383：`--thread /tmp/ug-iio-thread-383.txt`（MR !383 描述）
  `--placement "iio-sensor-proxy: reply on MR !383 author proposal for global rate limiting"`
  `--attach-decision "attach:https://gitlab.freedesktop.org/hadess/iio-sensor-proxy/-/merge_requests/383"`
  `--receipt-file …/receipt-383.json`
- 环境注意：必须带 `CPG_MAIL_AUDIT=/home/xuqianhui/y700-elden/kernel/upstream/scripts/mail-style-audit.py`，
  否则 U13 走默认路径 `~/y700-elden/scripts/mail-style-audit.py`（重构后不存在）成为 SKIP；
  带 `--thread <issue/MR 正文>` 才能让 mail-style-audit 的 M1/M6 从 SKIP 变实检（结果为 GREEN）。
- `--issue` 两份都**故意省略**：这是既有 issue/MR 下的评论，不是新件；给 `--issue 378` 会因正文不自引
  `#378` 触发 U10 WARN "给了 --issue 但正文没有 Fixes/Closes/#378"。目标件由 `--attach-decision`/`--placement` 标明。

### 逐条规则（两份一致，除 U1 文案）

| 规则 | 级别 | 说明 |
|---|---|---|
| U14 | PASS | `hadess/iio-sensor-proxy` 不在拒绝名单 |
| U1 | PASS | 落点已声明（组件名 `iio-sensor-proxy` 出现在正文：378 首行 "Data points from iio-sensor-proxy 3.9…"，383 首句 "In iio-sensor-proxy 3.9…"） |
| U2 | PASS | 动机已声明（rotation-only shell 无法请求 one-shot/更低间隔；固定 700 ms / ≥10 Hz） |
| U3 | PASS | 复用：既有 #378 / MR !383 线程 + 仓内文件:行 |
| U4 | PASS | 查重 29 hits，`attach:` 到既有线（不新开） |
| U5 | PASS | 非新功能，不要求先问 |
| U6 | PASS | probe：非归档，issues/MR 入口开启 |
| U7 | PASS | 长度/噪声：378=9 行/1333 字符；383=5 行/855 字符 |
| U8 | PASS | 证据锚点 file:line；回帖无本地 commit |
| U9 | PASS | 含 `Assisted-by: pi coding agent (LLM); reviewed and edited by the author.` |
| U10 | WARN | 评论无 Signed-off-by（非阻塞，见剩余问题） |
| U11 | PASS | 单主题 |
| U12 | PASS | 频率正常（prs_24h=0 comments_24h=0 merged_total=0） |
| U13 | PASS | mail-style-audit.py 绿（带 `--thread`） |
| U15 | PASS | 人工核对：xuqianhui (author) |
| U16 | PASS | 回帖不要求环境段（仍已给 `--env` 留档） |
| U17 | PASS | 回帖不强制最小复现 |
| U18 | （无行） | 回帖模式不输出 PASS 行；规则仍已执行：未命中超前承诺/下游私有痕迹 |
| U19 | PASS | 该仓未登记真人偏好（`upstream-gate prefs --repo hadess/iio-sensor-proxy` 无输出） |
| U20 | （无行） | 未给 `--files-changed-list`（评论无代码改动面），规则不输出行 |
| U21 | PASS | 回帖文本 lint：无 @/tmp、无家目录、无裸 sha、无原始时间戳 |
| U25 | PASS | peer 评审已归档（`peer-review.json`，reviewer ≠ `--reviewed-by`） |
| U26 | PASS | 无因果归因措辞（#432 只写 "the reporter in #432 describes that same stall"） |

两份 `receipt-*.json`：`rc=0`，`counts={"pass":20,"warn":1,"fail":0,"skip":0}`，`draft_sha256` 与当前草稿一致。

## 3. Reviewer 做的修改（仅两份草稿）

事实核对源：`/tmp/iio-fdo` tag `3.9` = `0085ddf8ecb173a1c5fcf2344aa40e561125354f`（工作树 HEAD `ca0d5b0` 仅差 `.gitlab-ci.yml`）；
libssc 核对 `/tmp/b34-fix/libssc044`（v0.4.4）。逐行确认：

- `src/drv-iio-poll-accel.c:90`、`src/drv-iio-buffer-accel.c:142` = `g_timeout_add (700, …)` ✔
- `src/iio-buffer-utils.c:653-657` = `iio_fixup_sampling_frequency()` 内 `< IIO_MIN_SAMPLING_FREQUENCY` 钳位分支
  （常量 10 Hz 在 `:25`；`:657` 是取整调用）✔
- `src/iio-sensor-proxy.c:529-536` = 首个 Claim 的 D-Bus invocation 延迟到首个读数 ✔
- `src/drv-ssc-accel.c:113-116` = 连接 libssc `measurement` 信号 + `ssc_sensor_accelerometer_open_sync()`；
  `:52-71` = `measurement_cb` 把每个上报直接转给回调 ✔

修改点：

1. **issue-378 第 2 条（P1 事实/归因）**：原句 "starts the firmware `continuous` stream with its fixed sample rate"
   把 `continuous` 当成所有 SSC 传感器的事实。实际（3.9 源码 + libssc 0.4.4）：`stream-type` 与单一只读
   `sample-rate` 都是固件 sensor attributes，libssc 原样写入 enable 配置；不能保证都是 `continuous`。
   改为「只连接 libssc `measurement` 信号并打开传感器；report stream type/rate 来自固件属性，客户端无法请求更低频率或 on-change」。
2. **issue-378 第 3 条（P1 归因 / U26）**：原句 "quiet sensors can delay the reply (similar to #432)" 是我方未复现的因果断言。
   改为只转述 #432 报告者描述："if the sensor stays quiet the reply waits; the reporter in #432 describes that same stall."
3. **issue-378 措辞/行号（P2）**："For unblank"（phosh 侧行话，且延迟针对首个 Claim 而非仅 unblank）改为 "The first Claim"；
   `src/iio-buffer-utils.c:657` 扩为 `:653-657`（钳位分支起点 653，含原 657）。
4. **mr-383 第 1 段（P1 事实）**：原句 "two separate fixed rates: a 700 ms userspace timer … and an >=10 Hz kernel buffer"
   混淆两条驱动路径：poll 驱动只有 700 ms 定时器；buffer 驱动是 700 ms 用户态读 + 内核 `sampling_frequency` ≥10 Hz 钳位；
   SSC 没有定时器且 `continuous` 非必然。改为按驱动分别陈述：
   poll/buffer 都是 700 ms 用户态定时器、buffer 另抬内核采样率到 ≥10 Hz；SSC 无定时器，每个 libssc 上报随到随转
   （`src/drv-ssc-accel.c:52-71`，打开在 `:116`）。
5. **mr-383 落点（P2/U1）**：正文加入 "In iio-sensor-proxy 3.9 …"，避免 U1 WARN "组件名未出现在正文"；
   同时核对 MR !383 描述原句（"applied on a global level in iio-sensor-proxy … instead of the per-driver level"），
   mail-style-audit M1/M6 无 parroting。
6. **两份披露行**：`Assisted-by: pi coding agent (LLM)` 补为 `…; reviewed and edited by the author.`（与本仓已发 phosh#966 评论一致）。

未改：自动 Release/锁屏自动释放相关内容（两份均零提及，符合用户裁定）；`README.md`（本目录操作单，未动）。

## 4. 剩余问题 / 投递前须做

1. **U10 WARN（非阻塞）**：两份评论均无 `Signed-off-by`。本仓此前所有已发 GitLab 评论 receipt 同样为 U10 WARN
   （phosh#966、stevia!350、wp#343 等）；给评论加 DCO trailer 不符合上游惯例，故接受 rc=0 的 WARN，不清零。
2. **U13 依赖环境变量**：默认 `~/y700-elden/scripts/mail-style-audit.py` 已不存在（脚本在 `kernel/upstream/scripts/`）。
   重跑必须带 `CPG_MAIL_AUDIT=…/kernel/upstream/scripts/mail-style-audit.py`，否则 U13 为 SKIP（SKIP 不算绿）。
3. **TTL**：两份 receipt `ttl_until=2026-12-24T06:21:17Z`（4h）。真正投递前重跑 gate（草稿一字节改动即需重跑，
   receipt 绑定 `draft_sha256`）；发后回读用 `--posted-body` 校验。
4. **证据文件在 /tmp**：`/tmp/ug-iio-probe.json`、`/tmp/ug-iio-dedup.json`、`/tmp/ug-iio-flood.json` 及两份
   `--thread` 正文 `/tmp/ug-iio-thread-{378,383}.txt` 均为临时文件；若需跨会话复核请先固化副本。
   flood 证据本身注明「gitlab flood 未接，手工统计我方该 repo 无历史 PR/评论」——证据强度为手工声明，非自动采集。
5. **未验证项（不影响发帖，但别在评论外扩写）**：未做功耗实测；设备当前各传感器精确 Hz 本轮未重测；
   #432 根因未由我们复现（评论只引用报告者描述）。
6. **仍需人工门**：用户二次确认 + 实际发帖（本轮禁止外发，未执行）。
