# qcom_battmgr 充电阈值「静默成功」—— 1 枚（原计划 2 枚，2/2 已上游化）

> 状态：**只备料**。未投递、未 send-email、未上机验证、未 commit（仓内）。
> 立项来源 = `archive/20261219-reports-old/charge-threshold-ineffective-20261202.md` §1 Finding 5、`TASKS/dim/D11.md:24`、
> `archive/20261219-reports-old/power-thermal-audit-20261202.md` G7/Z2。
> 本系列报告 = `archive/20261219-reports-old/battmgr-silent-success-prep-20261202.md`。

## 0. 一句话

原计划的「1/2 解析 0x48 的 `result` + 2/2 把 `ret` 返出去」**只剩 1/2**：
**2/2 已于 2026-11-15 被 Sebastian Reichel 收进 power-supply for-next（commit `ffce9bb777f2`，
patchwork `14981685`，作者 Hungyu Lin）**，diff 与我们要写的两处 `return 0;` → `return ret;` 逐字相同；
本目录因此只放 1 枚，且基线取 **power-supply `for-next`**——否则本枚在 7.4-rc5 上是空操作
（`battmgr->error` 被 setter 的 `return 0` 吞掉，见 §2）。

## 1. 基线（两份 pristine 都看过）

| 树 | 位置 | `set_charge_*_threshold` | 0x48 应答解析 |
|---|---|---|---|
| torvalds **v7.4-rc5**（`fe6ff8d5d675`，2026-11-29，本机 `/tmp/upstream-74rc5`，git.kernel.org 浅取） | `drivers/power/supply/qcom_battmgr.c:1383`（sc8280xp）/ `:1587`（sm8350） | `:707` / `:728` 无条件 `return 0` | `battmgr->error = 0;`（不解析 result） |
| **for-next**（`d0ba35a63e51`，2026-12-02T03:52+01） | `:1500` / `:1713` | `:790` / `:811` `return ret;`（= `ffce9bb777f2`） | `battmgr->error = 0;`（**本轮修**） |
| 在机 7.3.6（`build/replay-20261129/pristine-7.3.6`，**非 pristine 上游**，带 elden payload v2） | `:1462`（sc8280xp）/ `:1675`（sm8350） | `:717` / `:738` 无条件 `return 0` | `battmgr->error = 0;` |

- 7.3.6 那棵是「linux-7.3.6 + 下游 vk64 payload」（commit `3a3f694f2`），不是上游；本补丁按上游写。
- 7.4-rc5 与 for-next 的 `qcom_battmgr.c` 差异全部来自 for-next 已收的在飞件（`ffce9bb777f2`
  阈值返回值、`be5e7367bceb` USB 限流等），**没有**任何件动过 0x48 的应答解析：
  当日 torvalds master（`693c2e04e3f1`）与 v7.4-rc5 该文件逐字节相同，for-next 里那几处 0x48 case 也仍是
  `battmgr->error = 0;` ⇒ **无人抢先**。

## 2. 为什么 2/2 不能再发

- 待发内容（`return 0` → `return ret`，两处）与 `ffce9bb777f2` 逐字相同；patchwork `14981685`
  的 Maintainer 回复是 `Applied, thanks!` + `commit: ffce9bb777f28733e981928fb19f2d13be40b6b9`。
- 再发一遍 = 重复补丁，且在 for-next 上会直接冲突。
- 因此本枚的语义依赖 `ffce9bb777f2`：`battmgr->error` 只有在 setter 会 `return ret` 之后才到得了用户态。
  这也是基线选 for-next 的唯一理由（在 7.4-rc5 上本枚是空操作；对该两棵树的 `apply --check` 读数见 §4 G1b）。

## 3. 改法（照已有命令的风格，不发明机制）

`qcom_battmgr_sc8280xp_callback()` / `qcom_battmgr_sm8350_callback()` 里 0x48 的 case 从
「无条件 `error = 0`」改成「先查 payload 长度，再读 `resp->intval.result`」，
即 `BATTMGR_USB_PROPERTY_GET` / `BATTMGR_WLS_PROPERTY_GET` 同一套 `resp->intval` 结构、
同一套 `-EREMOTEIO` 口径；长度不符按本文件既有写法 `dev_warn` + `-EPROTO`。
`sm8350_callback` 里原本与 `REQUEST_NOTIFICATION`/`USB_PROPERTY_SET` 共用 `error = 0` 的分支需要拆开。

```diff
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
```

（`sm8350_callback` 同形；两处合计 +20/−2 行，见 0001 的 diff。）

## 4. 门禁（本目录实跑）

| 门 | 命令 | 结果 |
|---|---|---|
| G1 落树 | `git -C /tmp/sre-ps apply --check <patch>`（for-next `d0ba35a63e51`） | **rc=0** |
| G1b 旧基线对照 | 同上，对 v7.4-rc5 与 7.3.6 | **rc=1**：hunk#1 应用（偏移 / −117 / −38 行），hunk#2 找不到上下文（那两棵树 sm8350_callback 里还没有 `case BATTMGR_USB_PROPERTY_SET`）——预期，非缺陷 |
| G2 claim | `scripts/send-preflight.sh` 内 `patch-claim-check.sh --patch` | rc=0 |
| G3 checkpatch | 空目录 + `perl /tmp/sre-ps/scripts/checkpatch.pl --strict --no-tree *.patch` | **0 errors, 0 warnings, 0 checks**，37 lines |
| G3b 编译 | `make -j8 ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- O=/tmp/kb-battmgr-for-next W=1 drivers/power/supply/qcom_battmgr.o` | **rc=0 / 0 warning**，`ARM aarch64` 对象 |
| G5 msg-style | `python3 scripts/msg-style-check.py <series>` | `VERDICT: GREEN` |
| preflight | `scripts/send-preflight.sh --series … --tree /tmp/sre-ps --no-rcpt` | `VERDICT: OK` + `PREFLIGHT_OK`（G6 因无 `SEND.sh` 记 `[warn] rc=2`，不计入 verdict） |
| preflight（默认 v7.3.6 基线） | 同上不带 `--tree` | `VERDICT: FAIL`（只有 G1 红，即 §4 G1b 那条）——同名收据带 `-v736probe` 后缀，不是本系列的投递收据 |

收据：`reports/artifacts/send-preflight/sm8750-battmgr-silent-success-20261202-20261202T040609Z.txt`（绿）、
`…-v736probe-20261202T040623Z.txt`（红，仅作「基线为何不是 7.3.6」的证据）。
注意绿收据里 `baseline_tag: v7.3.6` 只是 `send-preflight.sh` 在 `PRISTINE_SRC` 里解析到的**标签名**；
真正被 `apply --check` 的 `tree:` 字段 = `/tmp/sre-ps`（for-next `d0ba35a63e51`）。

## 5. 诚实边界（投递前必须知道）

1. **没有上机验证**。本机在跑的是 7.3.6 基线（无 `return ret`、0x48 应答是另一份代码），本轮改的是
   上游 for-next；真机验证要等下次换内核。
2. **0x48 应答的 payload 布局没有实测证据**。本轮只确认「上游/厂商四个实现都写了 `error = 0`」这一点，
   没有抓到过 0x48 应答的原始字节。判据链（写进报告 §5）：同一固件上同协议族的 **SET** 应答
   （`BATTMGR_USB_PROPERTY_SET` 0x33）在设备在跑的树里就是按 `resp->intval.result` + `property` 校验的
   （7.3.6 `:1589-1595`），所以 `intval` 口径有先例；但 **0x48 是否也回 `intval` 结构、`result` 是否
   真带拒绝码，只能用一次 `dev_dbg`/`dev_warn` 现场确认**。补丁自带的长度检查在布局不符时会打
   `invalid payload length for charge control request` 并把写操作判失败（不会静默读越界）。
   **建议：投递前先做一次这条路（或先只把长度检查发出去试探）**。
3. **基线不是 torvalds tag**。若父代理要求「必须基于 pristine tag 发」，则须等 `ffce9bb777f2` 进入
   某个 `v7.5-rcN`（那时本补丁在该 tag 上也应能干净应用；hunk 上下文依赖 `be5e7367bceb` 已在树里）。

## 6. 复跑（4 条）

```sh
cd /home/xuqianhui/y700-elden
P=patches/upstream/sm8750-battmgr-silent-success-20261202/0001-power-supply-qcom_battmgr-report-rejected-charge-con.patch
TREE=/tmp/sre-ps    # git.kernel.org/pub/scm/linux/kernel/git/sre/linux-power-supply.git for-next
git -C $TREE apply --check $P && echo APPLY-OK
TMPSER=$(mktemp -d); cp $P "$TMPSER"/; (cd "$TMPSER" && perl $TREE/scripts/checkpatch.pl --strict --no-tree *.patch)
cd $TREE && make -j8 ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- O=/tmp/kb-battmgr-for-next defconfig \
  && make -j8 ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- O=/tmp/kb-battmgr-for-next W=1 \
     drivers/power/supply/qcom_battmgr.o; echo "compile rc=$?"
cd /home/xuqianhui/y700-elden && bash scripts/send-preflight.sh --series patches/upstream/sm8750-battmgr-silent-success-20261202 --tree /tmp/sre-ps --no-rcpt
```

## 7. 文件

- `0001-power-supply-qcom_battmgr-report-rejected-charge-con.patch` —— 唯一一枚；正文后带
  `*** AI-assistance disclosure ***` 段（体例同 `../aw88461-20261201-v3/`），`Signed-off-by: Qianhui Xu`。
- 无 `SEND.sh`（本轮不发信；投递须 `scripts/send-approval.sh --request/--approve` + 用户核对）。
