# `qcom_battmgr` 充电阈值「静默成功」—— 上游备料（1 枚，未投递）

> 性质：**只备料**。未发信、未 `send-email`、未上机、未改 `TASKS/`/`INDEX.md`/`scripts/`、未 commit（仓内）。
> 产物目录 = `patches/upstream/sm8750-battmgr-silent-success-20261202/`。
> 立项来源 = `archive/20261219-reports-old/charge-threshold-ineffective-20261202.md` §1 Finding 5、`TASKS/dim/D11.md:24`、
> `archive/20261219-reports-old/power-thermal-audit-20261202.md` G7/Z2。
> 本轮窗口：2026-12-02 11:50–12:10 CST。

## 0. 结论（三句）

1. 两处「静默成功」里，**只有 0x48 应答不解析 `result` 这一处还没人修**；另一处
   （`set_charge_*_threshold` 无条件 `return 0`）**已于 2026-11-15 被 Sebastian Reichel 收进
   power-supply `for-next`**（commit `ffce9bb777f2`，patchwork `14981685`，作者 Hungyu Lin），
   diff 与我们要写的那两处 `return 0;` → `return ret;` 逐字相同 ⇒ **再发即重复**，本系列缩成 1 枚。
2. 剩这枚写成了 1 处（两个 callback 各一段）：0x48 的应答按本文件既有的 `resp->intval.result`
   口径判 `-EREMOTEIO`，长度不符按既有写法 `dev_warn` + `-EPROTO`；**基线取 for-next**，
   因为缺了 `ffce9bb777f2` 时本枚在 7.4-rc5 上是空操作（错误被 setter 吞掉）。
3. 门禁全绿（`git apply --check` rc=0、arm64 `W=1` 单目标编译 rc=0/0 warning、checkpatch
   0E/0W/0C、msg-style GREEN、`send-preflight.sh` `VERDICT: OK`），但**没有上机验证**，
   且 **0x48 应答的 payload 布局没有实测证据**（见 §5）——这是投递前唯一需要现场确认的点。

## 1. 两处的现状（逐行，两份 pristine 都看过）

### 1.1 基于哪份

| 树 | 取法 | commit | 说明 |
|---|---|---|---|
| **torvalds v7.4-rc5** | `git fetch --depth=1 origin tag v7.4-rc5` 到 `/tmp/upstream-74rc5`（git.kernel.org） | `fe6ff8d5d675c01793b9f051d16055dd4aa75244`（2026-11-29 14:20 -0800） | 任务指定的上游基线；`qcom_battmgr.c` 1773 行 |
| **power-supply for-next** | 浅取 `sre/linux-power-supply.git for-next` 到 `/tmp/sre-ps` | `d0ba35a63e51360030abaf5c28366244bb1a4ed4`（2026-12-02 03:52 +0100） | 本补丁**实际基线**（理由见 §2） |
| **在机 7.3.6** | `build/replay-20261129/pristine-7.3.6` | `a6726a2def8f`（分支 `baseline-736`） | **不是 pristine 上游**：`3a3f694f2` 打进了下游 vk64 payload（多了 SM8750 desc、`current_inverted`、可写 ICL 等） |

`v7.4-rc5` 与 `for-next` 的 `qcom_battmgr.c` 差异全部来自 for-next 已收的在飞件；
`v7.4-rc5` 与当日 torvalds master（`693c2e04e3f1`）该文件**逐字节相同** ⇒ 上游无人抢先做 0x48 这一处。

### 1.2 第一处：0x48 应答不解析 `result`

**v7.4-rc5**：`drivers/power/supply/qcom_battmgr.c:1383`（`qcom_battmgr_sc8280xp_callback`）

```c
	case BATTMGR_CHG_CTRL_LIMIT_EN:
		battmgr->error = 0;
		break;
```

同文件 `:1587`（`qcom_battmgr_sm8350_callback`，SM8750 走这条）把它与「通知请求」并在一起：

```c
	case BATTMGR_REQUEST_NOTIFICATION:
	case BATTMGR_CHG_CTRL_LIMIT_EN:
		battmgr->error = 0;
		break;
```

for-next 同样如此（`:1500` / `:1713`，后者多了并进来的 `case BATTMGR_USB_PROPERTY_SET`）。

**本文件已有的「判 `result`」口径**（照抄对象，不发明机制）：

| 命令 | 位置（v7.4-rc5） | 写法 |
|---|---|---|
| `BATTMGR_BAT_PROPERTY_GET` | `:1410` 起 | 先 `payload_len != sizeof(resp->intval)` → `dev_warn` + `-ENODATA`；再 `battmgr->error = le32_to_cpu(resp->intval.result); if (error) goto out_complete;` |
| `BATTMGR_USB_PROPERTY_GET` | `:1510` 起 | 同上（`-ENODATA` 长度门 + `result` 直传 + `goto out_complete`） |
| `BATTMGR_WLS_PROPERTY_GET` | `:1551` 起 | 同上 |
| 设备在跑的 7.3.6 里 `BATTMGR_USB_PROPERTY_SET`（本地 ICL 写） | `:1589-1595` | 长度门 + `property` 校验 → `-EPROTO`；`le32_to_cpu(resp->intval.result) ? -EREMOTEIO : 0` |

⇒ 本补丁采用的形状 = 上表第 4 行（**SET 类应答**的先例，就在本机内核里、同一固件）
＋ 本文件 `-EREMOTEIO` 的既有写法。

### 1.3 第二处：`set_charge_*_threshold` 无条件 `return 0`

**v7.4-rc5**：`:707`（start）/ `:728`（end）

```c
	mutex_lock(&battmgr->lock);
	ret = qcom_battmgr_set_charge_control(battmgr, end_soc, delta_soc);
	mutex_unlock(&battmgr->lock);
	if (!ret) {   /* 失败时不更新缓存，但仍返回 0 */
		battmgr->info.charge_ctrl_start = end_soc - delta_soc;
		battmgr->info.charge_ctrl_end = end_soc;
	}

	return 0;
```

返回值链路本身是通的：`qcom_battmgr_set_charge_control()`（`:662-675`）→
`qcom_battmgr_request()`（`:344-366`，`pmic_glink_send()` 失败直接返，1 s 无 ack 返 `-ETIMEDOUT`，
否则返 `battmgr->error`）；**能直接往上传，不需要改包构**。7.3.6 同形（`:672-685` → `:717`/`:738`）。

**这一处已上游化** ⇒ `for-next` 是 `return ret;`（`:790` / `:811`），证据见 §2。

## 2. 关键发现：2/2 已有人发过并被收（本系列从 2 枚缩成 1 枚）

| 事实 | 证据 |
|---|---|
| 2026-11-13，Hungyu Lin 发了 `power: supply: qcom_battmgr: return charge threshold write errors` | patchwork `14981685`（linux-pm），msgid `<20261113221732.97506-1-dennylin0707@gmail.com>` |
| 内容 = 与我们 2/2 逐字相同（`return 0;` → `return ret;` ×2，2 行） | `curl -sL https://patchwork.kernel.org/patch/14981685/raw/`（本轮实取） |
| 2026-11-15 Sebastian Reichel `Applied, thanks!` + `commit: ffce9bb777f28733e981928fb19f2d13be40b6b9` | patchwork 该 patch 的 comments API 原文 |
| 结果在 for-next 里可见，v7.4-rc5 里没有 | for-next `:790`/`:811` = `return ret;`；rc5 `:707`/`:728` = `return 0;` |

⇒ 两条处理：

1. **不发 2/2**（重复件 + 在 for-next 上会冲突）。本目录只放 1/2。
2. **基线改用 for-next**：0x48 的 `-EREMOTEIO` 只有经 setter 的 `return ret` 才能到用户态；
   若基在 7.4-rc5，本枚是空操作（改完 `battmgr->error` 仍被吞）。
   代价 = 本补丁对 v7.4-rc5 / 7.3.6 两棵树**不能干净应用**（hunk#2 上下文差一行，见 §4 G1b）；
   等 `ffce9bb777f2` 随 v7.5-rc1 进 torvalds，本枚在那类 tag 上即可干净应用。

## 3. 改法（1 枚补丁，+20/−2）

`0001-power-supply-qcom_battmgr-report-rejected-charge-con.patch`：

```diff
--- a/drivers/power/supply/qcom_battmgr.c
+++ b/drivers/power/supply/qcom_battmgr.c
@@ -1498,7 +1498,15 @@ static void qcom_battmgr_sc8280xp_callback(struct qcom_battmgr *battmgr,
 	case BATTMGR_CHG_CTRL_LIMIT_EN:
-		battmgr->error = 0;
+		if (payload_len != sizeof(resp->intval)) {
+			dev_warn(battmgr->dev,
+				 "invalid payload length for charge control request: %zd\n",
+				 payload_len);
+			battmgr->error = -EPROTO;
+			break;
+		}
+
+		battmgr->error = le32_to_cpu(resp->intval.result) ? -EREMOTEIO : 0;
 		break;
@@ -1710,10 +1718,20 @@ static void qcom_battmgr_sm8350_callback(struct qcom_battmgr *battmgr,
 	case BATTMGR_REQUEST_NOTIFICATION:
-	case BATTMGR_CHG_CTRL_LIMIT_EN:
 	case BATTMGR_USB_PROPERTY_SET:
 		battmgr->error = 0;
 		break;
+	case BATTMGR_CHG_CTRL_LIMIT_EN:
+		if (payload_len != sizeof(resp->intval)) {
+			dev_warn(battmgr->dev,
+				 "invalid payload length for charge control request: %zd\n",
+				 payload_len);
+			battmgr->error = -EPROTO;
+			break;
+		}
+
+		battmgr->error = le32_to_cpu(resp->intval.result) ? -EREMOTEIO : 0;
+		break;
```

commit message（按 `.pi/skills/upstream-kernel-style/SKILL.md`：写给人看、只写直接相关、无产品/平台名）：

```
power: supply: qcom_battmgr: report rejected charge control requests

qcom_battmgr_sc8280xp_callback() and qcom_battmgr_sm8350_callback()
handle BATTMGR_CHG_CTRL_LIMIT_EN by completing the request with success
and never look at the result code carried by the response.  A charge
control request that the firmware rejects is therefore indistinguishable
from an accepted one, and the cached thresholds are updated from a value
the firmware did not take.

Read the result code like the USB and wireless property responses do, so
that a rejected request returns -EREMOTEIO.  Check the payload length
before dereferencing the response, as the other handlers in this file do.

Signed-off-by: Qianhui Xu <xiaqinghuan@mail.ustc.edu.cn>
```

`---` 之后带 `*** AI-assistance disclosure ***` 段（体例照 `patches/upstream/aw88461-20261201-v3/0002-*.patch`）。

## 4. 门禁读数（本轮实跑，原始输出）

### G1 `git apply --check`

```
$ cd /tmp/sre-ps   # for-next d0ba35a63e51，工作区 clean
$ git apply --check patches/…/0001-…-report-rejected-charge-con.patch
正在检查补丁 drivers/power/supply/qcom_battmgr.c...
rc=0
```

对照（**预期失败，非缺陷**）：

```
$ cd /tmp/upstream-74rc5   # v7.4-rc5
正在检查补丁 drivers/power/supply/qcom_battmgr.c...
块 #1 成功应用于 1381（偏移 -117 行）
error: 在搜索： … case BATTMGR_REQUEST_NOTIFICATION: / case BATTMGR_CHG_CTRL_LIMIT_EN: /
       case BATTMGR_USB_PROPERTY_SET: …
error: 打补丁失败：drivers/power/supply/qcom_battmgr.c:1710
rc=1

$ cd build/replay-20261129/pristine-7.3.6      # 同形，块 #1 偏移 -38 行，块 #2 同样失败
rc=1
```

原因 = 那两棵树的 `sm8350_callback` 里还没有 `case BATTMGR_USB_PROPERTY_SET`
（`be5e7367bceb` 只在 for-next/7.5）。**干净应用面 = for-next（以及将来的 v7.5-rc1+）。**

### G3 checkpatch（空目录 + `--no-tree --strict`，PITFALLS #725 口径）

```
$ TMPSER=$(mktemp -d); cp <patch> "$TMPSER"/; (cd "$TMPSER" && perl /tmp/sre-ps/scripts/checkpatch.pl --strict --no-tree *.patch)
total: 0 errors, 0 warnings, 0 checks, 37 lines checked
0001-power-supply-qcom_battmgr-report-rejected-charge-con.patch has no obvious style problems and is ready for submission.
rc=0
```

### G3b arm64 `W=1` 单目标编译

```
$ cd /tmp/sre-ps && make -j8 ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- O=/tmp/kb-battmgr-for-next defconfig
defconfig rc=0            # CONFIG_BATTERY_QCOM_BATTMGR=m（defconfig 自带）
$ git apply <patch> && make -j8 ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- O=/tmp/kb-battmgr-for-next W=1 \
      drivers/power/supply/qcom_battmgr.o
  CC [M]  drivers/power/supply/qcom_battmgr.o
compile rc=0   （日志里 warning/error 计数 = 0）
$ file /tmp/kb-battmgr-for-next/drivers/power/supply/qcom_battmgr.o
ELF 64-bit LSB relocatable, ARM aarch64, version 1 (SYSV), with debug_info, not stripped
```

（编译后已 `git reset --hard` 复原 `/tmp/sre-ps`；构建槽位 `build-slot take y700-elden:battmgr-silent-success --jobs 8`。）

### G5 msg-style + send-preflight

```
$ python3 scripts/msg-style-check.py patches/upstream/sm8750-battmgr-silent-success-20261202/
   subject: power: supply: qcom_battmgr: report rejected charge control
   长度: 正文 10 行(不含 2 行 trailer) / 最长行 73 列 / 3 段
   OK
VERDICT: GREEN          rc=0

$ bash scripts/send-preflight.sh --series patches/upstream/sm8750-battmgr-silent-success-20261202 --tree /tmp/sre-ps --no-rcpt
[ok]   G1 applies clean on v7.3.6          ← 实际树 = /tmp/sre-ps（见下）
[ok]   G2 claim check rc=0
[ok]   G3 checkpatch 无 ERROR
[ok]   G5 msg-style 绿
[warn] G6 rc=2（无 SEND.sh/表缺失等，订阅状态未判定）——不计入 verdict，人工复核
VERDICT: OK（全部门绿，可进入 SEND 流程）
PREFLIGHT_OK sm8750-battmgr-silent-success-20261202 reports/artifacts/send-preflight/sm8750-battmgr-silent-success-20261202-20261202T040609Z.txt …
rc=0
```

**收据口径注意**：绿收据里 `baseline_tag: v7.3.6` 只是脚本在 `PRISTINE_SRC`（`elden-cache/src/geekidos-linux`）
里解析到的标签名——脚本没有 for-next 这个 ref；真正被 `apply --check` 的 `tree:` 字段是 `/tmp/sre-ps`。
为了把「基线不是 7.3.6」这件事也留成证据，另跑了一次默认基线（不带 `--tree`）：

```
[FAIL] G1 git apply --check        ← 唯一红门
VERDICT: FAIL（存在 [FAIL] 门 ⇒ 拒发）
PREFLIGHT_FAIL sm8750-battmgr-silent-success-20261202-v736probe reports/artifacts/send-preflight/…-v736probe-20261202T040623Z.txt …
rc=1
```

该红收据用 `--name …-v736probe` 隔离，**不是本系列的投递收据**。

## 5. 诚实边界（投递/后续验证前必读）

1. **没在真机验证过**。本机在跑 7.3.6（无 `return ret`、0x48 分支是本地 payload 版），本轮改的是
   上游 for-next；真机验证要等下次换内核（届时可验「写阈值失败时 `echo` 返回 `EIO`」）。
2. **0x48 应答的 payload 布局没有实测证据**（本轮最重要的一条）。四个实现（厂商 `qti_battery_charger`、
   在机 7.3.6 payload、v7.4-rc5、for-next）**都写 `battmgr->error = 0`**、都不解析 0x48 的 `result`；
   本轮也没抓到过 0x48 应答的原始字节。支撑 `intval` 口径的是**同协议族 SET 应答的先例**：
   同一固件、同一 `pmic_glink` 客户端上，0x33（`BATTMGR_USB_PROPERTY_SET`）的应答在设备在跑的树里
   就是按 `resp->intval.result` + `resp->intval.property` 校验的（7.3.6 `:1589-1595`），且那条路
   在设备上可用（ICL 写入可回读）。
   **风险** = 若 0x48 的应答其实是「回显请求」（`enable,target_soc,delta_soc`），则 `intval.result`
   会读到 `delta_soc`（5/10）⇒ 阈值写入**恒失败**。补丁自带的长度检查只能挡住长度不符，
   挡不住「12 字节回显」这种同尺寸情况。
   **处置建议（投递前，二选一）**：
   (a) 先在设备上加一条 `dev_info` 打印 0x48 应答的 `payload_len` + 前 12 字节（一次写入即可定性），
       再发；或 (b) 先只发「长度门 + `dev_warn`」（不读 `result`）探路，拿到现场日志后再补 `result`。
   **本轮不做**（不碰设备）。
3. **基线不是 torvalds tag**（§2）。若父代理要求「必须对 pristine tag 发」，等 `ffce9bb777f2` 进
   v7.5-rc1 后重生成（届时 `git apply --check` 应绿；届时只需改 `index` 行）。
4. **本补丁不解决「阈值到底生效没有」**。它只让「固件拒绝」从不可见变成 `-EIO`；
   `archive/20261219-reports-old/charge-threshold-ineffective-20261202.md` §4 的 A/B（放到 <78% 再充）仍然是唯一判据。
5. **两份树的对应关系不是同一份代码**：7.3.6 是「7.3.6 + elden payload v2」（`3a3f694f2`），
   本地多了 SM8750 desc / 可写 ICL；本补丁按上游 for-next 写，**不保证在 7.3.6 上语义等价**
   （7.3.6 的 0x48 分支即便改了也会被 `:717`/`:738` 的 `return 0` 吞掉 ⇒ 在机树要验就得两个改动一起打）。

## 6. 与 D11 / 其它记账的对应关系

| 记账处 | 原文/口径 | 本件对应 |
|---|---|---|
| `TASKS/dim/D11.md:24`（缺口 10 条里的一条） | 「**真缺陷（驱动侧两处静默成功）**：① 解析 `BATTMGR_CHG_CTRL_LIMIT_EN(0x48)` 应答时不看 `result`；② `set_charge_*_threshold` 无条件 `return 0` ⇒ 任何失败对用户不可见（3–6 行补丁，可上游化）」 | ① = 本目录 0001（新提交物）；② = **已上游化** `ffce9bb777f2`（本件不再发）⇒ D11 这条在下次同步时可把 ② 改写成「已由 `ffce9bb777f2` 修，待 backport」，① 指向本目录 |
| `archive/20261219-reports-old/power-thermal-audit-20261202.md` G7 | 「`charge_control_end_threshold=80` 与实际不符…阈值语义未生效（可能是仅对下一次充电生效，也可能 battmgr 未实现）」 | 本件**不改语义**，只让失败可见；G7 的定性仍要靠 §5 的 A/B |
| 同报告 Z2 | 只读核实 `charge_control_end_threshold` 语义 | 不变；本件为其提供「失败会被报出来」的前置能力 |
| `archive/20261219-reports-old/charge-threshold-ineffective-20261202.md` §1 Finding 5 / §4 改法表第一行 | 同两处 | 本件的立项书；§4 表里「上游（可做，代价小）」那一行的 ① 已产出，② 已被他人产出 |
| `TASKS/dim/D14.md` | 「电池充满后 ICL 写返回 EINVAL（静默）」的跨旋钮通则 | 本件是该通则在上游侧的第一次落地（写操作不再静默），但只覆盖阈值链条；ICL 链的 ack 处理属 `be5e7367bceb` 面，不在本件 |

**没做**：没改 `TASKS/`、`INDEX.md`、`scripts/`、`archive/20261219-reports-old/charge-threshold-ineffective-20261202.md`
（口径收敛按项目规则由父代理/后续轮处理）；没改 `PITFALLS`。

## 7. 后续建议

1. **投递前**先做 §5 第 2 条的一次现场取证（不碰设备的前提下可由后续任务排期）。
2. 投递走 `scripts/send-approval.sh --request --series …` → 用户核对 → `--approve --by <user>` → `SEND.sh`；
   本目录**故意没有 `SEND.sh`**（preflight 的 G6 因此记 `[warn] rc=2`，符合「只备料」）。
3. 若要现在就发，收件人建议 `linux-pm@vger.kernel.org` + `Sebastian Reichel` + `linux-arm-msm@vger.kernel.org`
   + `linux-kernel@vger.kernel.org`（与 `ffce9bb777f2` 同路）；这条只是建议，未落任何 SEND 脚本。

## Sources

- `drivers/power/supply/qcom_battmgr.c`：v7.4-rc5 `fe6ff8d5d675`（`:344-366`, `:662-675`, `:677-730`,
  `:1383`, `:1410-1600`, `:1587`）；for-next `d0ba35a63e51`（`:790`, `:811`, `:1500`, `:1713`）；
  在机 7.3.6 `a6726a2def8f`（`:672-739`, `:1462`, `:1589-1595`, `:1675`）。
- patchwork `14981685` + 其 comments（Sebastian Reichel 2026-11-15 `Applied`：
  `ffce9bb777f28733e981928fb19f2d13be40b6b9`）；raw diff。
- patchwork `14231383`（`[v4,7/8] … Add charge control support`，0x48 与该分支的出处）。
- `patches/upstream/aw88461-20261201-v3/0002-*.patch`（AI 披露段体例）。
- 本轮命令与原始输出见 §4；`/tmp/sre-ps`（for-next）、`/tmp/upstream-74rc5`（v7.4-rc5）、
  `/tmp/kb-battmgr-for-next`（arm64 构建目录）为一次性临时物，收尾未清（不在仓内）。

Rejected：
- 厂商 `qti_battery_charger.c`（`out/mail-trash-20261102/battmgr-gh/`）对 `BC_CHG_CTRL_LIMIT_EN` 的
  「Always ACK」处理 —— 只用于佐证「没人解析过 0x48」这一事实，不作为实现依据（那是另一套驱动/另一套消息结构）。
- `out/mail-20261028/battmgr-verify/qcom_battmgr.c` —— 旧快照，版本与在机/上游均不同，未采用。
