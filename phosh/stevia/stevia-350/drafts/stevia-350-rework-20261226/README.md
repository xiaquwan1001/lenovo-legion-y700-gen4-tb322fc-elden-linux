# stevia !350 整改备料（2026-12-26）— **未外发，待用户放行**

MR：https://gitlab.gnome.org/World/Phosh/stevia/-/merge_requests/350 （Draft，opened，源分支
`xuqianhui1001/stevia:osk-split-layouts`，远端当前 head `d9e43aa6`）
同题 issue：#72 https://gitlab.gnome.org/World/Phosh/stevia/-/work_items/72

本目录只备料：**未 push、未改 MR、未发评论**。工作分支在 `/tmp/stevia-rework-2626`
（`mr350-rework`，基于 main `ec0d0a7`，两枚提交）。

设备实测（2026-12-26，横屏 + 注入触摸）已完成并把读数回填到 MR 描述/回帖/本 README/`PUSH-COMMANDS.sh`；
报告见 `phosh/stevia/stevia-350/reports/stevia-350-rework-device-20261226.md`（证据在
`phosh/stevia/reports/artifacts/stevia-350-rework-device-20261226/`），未上机边界见下方 §1.1。

## 1 目录内容

| 文件 | 说明 |
|---|---|
| `0001-osk-widget-Support-spacer-keys-and-a-keyboard-width.patch` | 通用能力：spacer 键（`use: spacer`，可 `expand`）+ 布局级 `"width"`；单测 `test_spacer_keys` |
| `0002-layouts-Add-a-split-two-thumb-layout-for-us.patch` | `us-split.json` 改成 regular layout（spacer/spring）；surface 直接加载无 xkb keymap 的布局文件；`test-osk-split-layout.c`（4 子测） |
| `MR-DESCRIPTION.md` | !350 新描述（1189 字符 / 22 行，含真机读数、未上机边界、`Closes:`、`Signed-off-by:`、`Assisted-by:`） |
| `REPLY-design-20261226.md` | 回应 guidog note 2968109 / 设计线程的回帖草稿（22 行，含真机读数、未上机边界、`Assisted-by:`） |
| `PUSH-COMMANDS.sh` | 放行脚本：默认只打印说明退 2；`STEVIA_350_RELEASE=1` 才 push+改描述，另需 `STEVIA_350_REPLY=1` 才发回复 |
| `gate/` | upstream-gate 证据与 receipt：`dedup.json`、`flood.json`、`channel.json`、`receipt-mr.json`、`receipt-reply.json`（2026-12-26T04:27:18Z 重跑刷新） |
| `logs/` | 本地构建/测试原日志（`meson-setup*.log`、`ninja*.log`、`meson-tests-final.log`、`meson-test-log.txt`）与 `gate-preflight-20261226.log`（preflight 重跑原输出） |

补丁对 main `ec0d0a7` 纯树：`git apply 0001` → `git apply --check 0002` 均 rc=0（两枚按序）。
`0001` 单独可构建（worktree `wt1`：`meson setup` rc=0、`ninja` rc=0 / 0 warning、`test-osk-widget`
2/2 ok、`test-load-layouts` ok）。

### 1.1 设备实测读数与边界（2026-12-26；详见设备报告）

- 被测件：`e2b95db` + `1e2295d`（`mr350-rework`）的 aarch64 交叉构建物
  `phosh/stevia/reports/artifacts/stevia-350-rework-device-20261226/bin/phosh-osk-stevia.r350-1e2295d`
  sha256 `42acc13bd20643d5f5c94ae127582cd183171fb79e05a450c8afc2eeb59a3ff4`（2 307 728 B）；
  设备 TB322FC Linux 槽 `_b`（boot_id `9adb4b17-…`，横屏 Transform 270 / Scale 3.199219 ⇒ 逻辑 950.23×595.15），
  OSK MainPID 27987 全程未重启。
- 菜单与布局：菜单含 6 项，`English (US) (Split)` 可选并生效（`screenshots/06-layout-menu.png`、`07-split-selected.png`）。
- 横屏几何（`logs/03-geometry.log`，`scripts/measure_geometry.py`）：4 行；键距 55.9 logical（=950.23/17）、行距
  55.95；中央 spring 1267 px = 396.0 logical = **41.7%** 逻辑宽；row1 两簇各内缩 0.5u（27.9）；
  双 space 各 2u（106.9 / 107.2，以 spring 对称）；shift/backspace 1.5u（78.8）、enter 2u、123/menu 1u。
- 按键流（`logs/04-input-flows.log`）：9 键点击 `ab` → `abqwyp  vm.` 逐字一致；shift `A` / backspace −1 字符 /
  shift `Z` / `123` 符号层 `1` → ABC 回层；enter 无换行无崩溃；跨键 q→w 取消、t→spring 取消、同键内 q 滑
dy=8 仍出 `q`（`osk-features=['key-indicator']` ⇒ KEY_DRAG 未开）。
- 中央空档：逻辑 (475,384)/(500,440)/(475,551) 三处 tap 无输入；journal `critical`=0、`assertion`=0；
  `coredumps`=0、`failed`=0；仅 3 条基线 warning（Glycin sandbox）。
- 恢复：测前在役件 sha `13b74d18…c909`（备份 `backup/phosh-osk-stevia.pre-13b74d18`、设备
  `/root/bak-stevia-pre-r350-20261226`）已装回并读回一致；布局回 `English (US)`；toplevels/临时件回测前；
  `failed`=0（`logs/06-restore.log`）。
- **未上机**：竖屏（transform 0/90/180）split 几何与拇指可达性；真手指观感（本轮为 uinput 注入触摸）；
  长按候选弹窗；`key-drag` 开启后的跨键滑动；landscape 自动切宽布局（未实现，设计待定）；
  `layouts.json` 的 `us-split` 在 pms 输入源对话框的实际显示；CI/alpine（未 push）。

## 2 待放行外发（精确命令）

```sh
# 0) 先核远端 fork 分支 sha 仍是 d9e43aa6（否则 --force-with-lease 会失败，要更新 EXPECTED_OLD_HEAD）
timeout 60 git ls-remote https://gitlab.gnome.org/xuqianhui1001/stevia.git refs/heads/osk-split-layouts

# 1) force-push fork 分支（只推 fork，不推上游 main）
cd /tmp/stevia-rework-2626
git push --force-with-lease=refs/heads/osk-split-layouts:d9e43aa63c94f8cf2a282e2030a08ea2b8d5e85c \
  ssh://git@ssh.gitlab.gnome.org/xuqianhui1001/stevia.git HEAD:refs/heads/osk-split-layouts

# 2) 改 MR 描述（直连 API；token 从 ~/.config/pi-auto/tokens.env 的 GITLAB_TOKEN_GNOME 读，不打印）
STEVIA_350_RELEASE=1 ./PUSH-COMMANDS.sh        # 只做 1+2

# 3) 发设计回帖（独立放行；只发到讨论 85a3932e0c8fde3e1827434a52de970396bff526）
STEVIA_350_RELEASE=1 STEVIA_350_REPLY=1 ./PUSH-COMMANDS.sh
```

或者手工（不用脚本时）：

```sh
# 改描述
python3 - <<'PY'
import json, os, urllib.request
tok = [l.split("=",1)[1].strip().strip('"\'') for l in open(os.path.expanduser("~/.config/pi-auto/tokens.env"))
       if l.startswith("GITLAB_TOKEN_GNOME=")][0]
body = json.dumps({"description": open("MR-DESCRIPTION.md").read().strip() + "\n"}).encode()
req = urllib.request.Request(
    "https://gitlab.gnome.org/api/v4/projects/World%2FPhosh%2Fstevia/merge_requests/350",
    data=body, method="PUT",
    headers={"PRIVATE-TOKEN": tok, "Content-Type": "application/json"})
op = urllib.request.build_opener(urllib.request.ProxyHandler({}))
with op.open(req, timeout=30) as r:
    mr = json.loads(r.read().decode())
print(mr["sha"], mr["draft"], len(mr["description"]))
PY
```

放行后要看：`git ls-remote … refs/heads/osk-split-layouts` == 本地 `git rev-parse HEAD`（`1e2295d`，即已上机件
`42acc13b…` 的源提交）；
CI pipeline（`sanity` / `check-po` / `test-layouts` / `test:native-debian-forky` / `format-check` /
`build:native-alpinelinux-edge`）。**alpine build 在 r107/r111 均为 allow_failure 基础设施红**
（`so:libxml2.so.2` 断链），不是本 MR 引入。

## 3 门禁 preflight（已跑，rc=0）

`gate/receipt-mr.json`（`gitlab/mr rc=0`，PASS 21 / WARN 1 / FAIL 0；WARN = files-changed=11 > 10）与
`gate/receipt-reply.json`（`gitlab/reply rc=0`，PASS 18 / WARN 2 / FAIL 0 / SKIP 1；WARN：U7 22 行软线、U10 无
Signed-off-by；U1 已清）是因设备测试回填后于 **2026-12-26T04:27:18Z** 重跑的（原输出见
`logs/gate-preflight-20261226.log`，draft sha256: MR `17f40ef2…`、reply `eaed5793…`）；
**receipt TTL 到 2026-12-26T08:27:18Z**，放行前重跑同一条命令即可刷新：

```sh
# MR 描述
upstream-gate check --draft MR-DESCRIPTION.md --channel gitlab --kind mr \
  --repo World/Phosh/stevia --issue 350 \
  --asked-first "https://gitlab.gnome.org/World/Phosh/stevia/-/issues/72" \
  --placement "stevia osk-widget: layout geometry belongs to the layout data/OSK widget, no new GSettings" \
  --motivation "wide (two thumb) layouts make thumb typing reachable on phones (closes #72)" \
  --reuse "PosOskKey expand (src/pos-osk-key.c), row expansion in parse_rows (src/pos-osk-widget.c), layout menu menu_add_layout (src/pos-input-surface.c)" \
  --dedup-evidence gate/dedup.json \
  --attach-decision "attach:https://gitlab.gnome.org/World/Phosh/stevia/-/merge_requests/350" \
  --channel-evidence gate/channel.json --flood-evidence gate/flood.json \
  --reviewed-by "Qianhui Xu" --files-changed 11 --feature \
  --env "stevia main ec0d0a7, Debian sid aarch64 cross sysroot, qemu-aarch64, GTK 3.24, meson 1.10" \
  --changes "osk-widget: spacer key use + declared layout width; us-split.json regular wide layout; surface loads non-xkb layouts directly; new spacer and us-split tests" \
  --receipt-file gate/receipt-mr.json

# 回帖（同上参数，kind reply，去掉 --feature/--env/--changes/--asked-first/--files-changed）
upstream-gate check --draft REPLY-design-20261226.md --channel gitlab --kind reply \
  --repo World/Phosh/stevia --issue 350 \
  --placement "stevia osk-widget: layout geometry belongs to the layout data/OSK widget, no new GSettings" \
  --motivation "wide (two thumb) layouts make thumb typing reachable on phones; this rework answers the review to keep split a regular layout plus spring" \
  --reuse "PosOskKey expand (src/pos-osk-key.c), row expansion in parse_rows (src/pos-osk-widget.c), layout menu menu_add_layout (src/pos-input-surface.c)" \
  --dedup-evidence gate/dedup.json \
  --attach-decision "attach:https://gitlab.gnome.org/World/Phosh/stevia/-/merge_requests/350" \
  --channel-evidence gate/channel.json --flood-evidence gate/flood.json \
  --reviewed-by "Qianhui Xu" --receipt-file gate/receipt-reply.json
```

注意：`upstream-gate dedup`/`flood` 的 gitlab 后端在本机跑不通（`dedup` 用 `glab api -f` 发 POST 到
`/search` 得 404；`flood` 的 gitlab 分支未实现），`gate/dedup.json`、`gate/flood.json` 是用
`glab api` 的 GET 查询按工具 schema 手工落盘的，查询口径见文件里的 `backend`/`source` 字段：
- dedup：`projects/19269/search?scope=issues|merge_requests&search=<5 组同义词>`（不限时间）+ 分支表；
  命中 6 条（含 #72 与 !350 自身），按 `--attach-decision` 贴入已有 !350。
- flood：项目内我方 MR（3 枚：350/348/344）+ `users/xuqianhui1001/events` 近 24h/7d：0/0。

## 4 未放行前的状态

- 上游 MR 仍停在 `d9e43aa6`（3 提交：NULL-symbol fix + derivable + split widget）。
- 本地 fork 分支 `/tmp/stevia-rework-2626 mr350-rework` = `e2b95db` + `1e2295d`（基于 main ec0d0a7）。
- 设备侧已回测前在役件 `13b74d18…`（OSK active、布局 `English (US)`、`failed`=0、无残留临时件）；
  本阶段无设备写入、无 push、无 MR/issue/评论改动。
