# 回执 · r117 · REVIEW（独立复核，2026-12-16）

## 结论

- **lane A · STEVIA-D5D6-DEVICE = PASS**：`scripts/device-ctl --selftest` 亲测 **100/100 PASS**（rc=0）；0003 基座 `git apply --check` rc=0；0004→0005 顺序 apply 后与在仓 `scripts/device-ctl` **逐字节一致**（`device-ctl-full-d6.diff` = `git diff HEAD`，45+/13−）；件 `8b13616a…19ab`（主机=设备）、备份 v3 `fc67b798…a439`；截图 05/06/13/15 亲验与报告一致；设备 `failed=0`、`phoc=1`、`stevia=1`、OSK+greetd active、内核 vk212、`boot_id` 未变。
- **lane B · T136-ANIM-DEVICE = PASS（OK with notes）**：`/tmp/t136-phoc-src` @ `5f666ae` 上 `git apply --check` rc=0；补丁 `df6607b5…`、delta `4de84a8f…`、v1 `368d4372…`、v2 `2533c1f2…`、备份 `8e8b7219…`/`ac514cf3…` 全部对上；v1 断言原文两行在 `journal-v1-crash.txt`；60 张 grim 全非黑（min mean 3.30）；设备 `/usr/bin/phoc`=`2533c1f2…`、`dmesg hangcheck/recover_worker/GPU reset/Timeout` 全 0、`core.phoc.*` 仅 v1 两份、divert+hold 在位、`failed=0`、`phoc=1`；R1 PASS / R2 PARTIAL / R3 未证实 / R4 PASS / R5 PASS 标注诚实。
- **越界检查 = PASS**：两 lane 写面只在 r117 白名单；并发 peer 与父会话收口文件非 lane 指纹；未 commit/push（`git log` 多出的 `a19ae44176`/`f58dc0e7ae` 只碰 `AGENTS.md` + dwc3 gate，非 lane 面；`main...github/main` 无 ahead）。
- **4 条 P2 文字更正**（不阻塞、不改测量结论）：B 的采样数「39」应为 50；B §4.1「a5-f0 与稳态相同」不成立（a5-f0=倒置中间帧，rot180 差 0.2%）；B 产物列了不存在的 `logs/git-apply.log`；B「无新 core」宜限定口径（另有 1 份 gnome-session 连带 core）。
- **总 verdict：OK with notes**。

## 产物

- 本复核报告：`reports/review-r117-20261216.md`
- 本回执：`reports/artifacts/r117/REVIEW/receipt.md`
- 复核对象（只读，未改）：`reports/stevia-d5d6-device-r117-20261216.md`、`reports/t136-rot-anim-device-r117-20261216.md`、`reports/artifacts/r117/{STEVIA-D5D6-DEVICE,T136-ANIM-DEVICE}/receipt.md`、`patches-userland/{stevia-split-kbd-r117-20261216,phoc-rotation-anim-r117-20261216}/`、`out/{stevia-d5d6-device-r117-20261216,t136-rot-anim-r117-20261216}/`、`scripts/device-ctl`

## 关键数字

| 项 | 值 |
|---|---|
| `device-ctl --selftest`（当前，含 0004+0005） | **100/100 PASS**，rc=0 |
| HEAD 版 `scripts/device-ctl` sha | `28f8efc0…a3a6`；改后 `a58ac7cf…98e62`；diff = 45+/13− |
| 0004/0005 apply | 0004 rc=0；0005（叠后）rc=0；合体 == 在仓件（`diff -q` 一致） |
| 0005 行为（离线） | t=0 `(32,814)→(96,2442)`；`flipped` ⇒ rc=1；越界 ⇒ rc=2 |
| D5 件 / 回滚件 | `8b13616a04ace09d…a7319ab`（2 304 944 B）/ `fc67b798…e738a439`（2 303 480 B） |
| 几何门 | `u=53 half=285 gap=419 (41.4%)`，6 负控制全红 PASS |
| phoc 补丁 / delta | `df6607b5…88d7b9`（11371 B）/ `4de84a8f…61c983`（2840 B）；`git apply --check` rc=0 |
| phoc v1 / v2 / freeze / r96 | `368d4372…` / `2533c1f2…4b6bf8`（843464 B）/ `8e8b7219…3c95` / `ac514cf3…a78c` |
| v2 采样 | 实 **50** 条 SAMPLE（报告写 39 = 算错）；10 次 rotate，`hc=0 rec=0 gres=0 to=0`，`atombusy=1013`、`core.phoc=2` 恒 |
| grim 60 张 | mean min 3.30 / max 3.88，无近黑帧；f0 vs f1 差 7.2–9.7%；`a5-f0 ≈ rot180(a5-f1)`（0.2%） |
| 设备现态（20:3x 只读） | phoc=`2533c1f2…`、stevia=`8b13616a…`、failed=0、phoc=1、stevia=1、greetd=2、`Transform: normal`、`Scale 3`、`1904x3040@165`、内核 vk212、`boot_id bccdb0eb…` |
| 设备 dmesg | `hangcheck=0`、`recover_worker=0`、`GPU reset=0`、`Timeout (3000ms)=0` |
| 设备 core | `core.phoc.121026…`（358 506 496 B）+ `core.phoc.128752…`（252 424 192 B）= v1 遗留；另有 `core.gnome-session-i.131603…`（19:48，v1 连带） |
| log/截图计数 | lane A：logs 14 件（00–12 + lock-holder）、screenshots 15；lane B：logs 7 件（**无** `git-apply.log`）、screenshots 60 |

## 复现

```sh
# 主机侧（全部只读）
cd /home/xuqianhui/y700-elden
scripts/device-ctl --selftest                                     # 100/100 PASS
git show HEAD:scripts/device-ctl | sha256sum                      # 28f8efc0…a3a6
cd /tmp/t136-phoc-src && git apply --check /home/xuqianhui/y700-elden/patches-userland/phoc-rotation-anim-r117-20261216/0001-output-rotation-animation-render-pass.patch
sha256sum out/stevia-d5d6-device-r117-20261216/phosh-osk-stevia.d5-r117 \
  out/stevia-d5d6-device-r117-20261216/backup/phosh-osk-stevia.v3-fc67b798 \
  out/t136-rot-anim-r117-20261216/phoc-r117-anim \
  out/t136-rot-anim-r117-20261216/backup/phoc-r113-freeze \
  out/t136-rot-anim-r117-20261216/backup/phoc-r96-baseline
# 0004+0005 对账（临时 git 仓，不动本仓）
mkdir -p /tmp/rv-dc/scripts && git archive HEAD scripts/device-ctl | tar -x -C /tmp/rv-dc      # 路径：/tmp/rv-dc/scripts/device-ctl
cd /tmp/rv-dc && git init -q . && git add -A && git -c user.email=a@b -c user.name=r commit -qm base \
  && git apply /home/xuqianhui/y700-elden/patches-userland/stevia-split-kbd-r116-20261216/0004-device-ctl-touch-transform-generic.patch \
  && git apply /home/xuqianhui/y700-elden/patches-userland/stevia-split-kbd-r117-20261216/0005-device-ctl-normalize-wlr-randr-normal.patch \
  && diff -q scripts/device-ctl /home/xuqianhui/y700-elden/scripts/device-ctl
# 设备侧只读（必须先持锁）
timeout -k 10 120 scripts/device-lock.sh -w 300 bash -c '
  scripts/device-ctl ssh "sha256sum /usr/bin/phoc /usr/bin/phosh-osk-stevia"
  scripts/device-ctl ssh "systemctl --failed --no-legend | wc -l; ps -eo comm | grep -cx phoc; ps -eo comm | grep -cx phosh-osk-stevi"
  scripts/device-ctl ssh "dmesg | grep -cE \"hangcheck|recover_worker|GPU reset\""
  scripts/device-ctl ssh "ls -la /var/lib/coredump/core.phoc.*"
  scripts/device-ctl ssh "setpriv --reuid=1001 --regid=1001 --init-groups env HOME=/home/xuqianhui1001 XDG_RUNTIME_DIR=/run/user/1001 WAYLAND_DISPLAY=wayland-0 wlr-randr | grep -E \"Transform|Scale\""
'
```
