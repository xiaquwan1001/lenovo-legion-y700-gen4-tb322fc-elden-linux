# LANE-d2 — T120 上机部署 + uinput 虚拟键鼠验收（physical-exec）

> 2026-12-10。派工单 = 总管第七十三轮 T120 上机件；设备 = root@192.168.7.1（全程 device-lock 串行）。
> 报告（SSOT 候选）= `reports/t120-device-verify-r73-20261210.md`；探针 = `scripts/t120-drag-device-probe.sh`。

## 已完成
- **elden7 上机**：`repack-elden7.sh`（r72 配方）→ `phosh/phosh-common 0.59.0-1+b1+elden7`，
  `/usr/libexec/phosh` sha `573e57e1…`，`dpkg -V`（6 包）空，hold 补齐（dpkg -i 会清 hold，实测），
  dpkg 期间会话 PID 不变 → 受控重启（list-jobs 空 → restart greetd）。
- **uinput 虚拟鼠标全链路证明**：内核枚举（input173/event9）+ udev `ID_INPUT_MOUSE`/seat +
  独立 libinput 上下文 DEVICE_ADDED/POINTER_MOTION + 光标可见移动 + 点击行为生效。
- **判据三态**：② 折叠态底带上拖 240 → 展开 **PASS**（elden7，中心点 (504,628)；角点 y=633 为
  1px 边距伪影）；③ 鼠标点输入框 → OSK **PASS**（sm.puri.OSK0 Visible=true ×2 + 截图键盘在屏）；
  ① 展开态拖拽折叠 **SKIP**（>15 min：任务书手势与 phoc 把手几何/accept 方向矛盾——展开态把手在
  顶带被顶栏遮挡；实测「点击把手 toggle」才是指针折叠通路，on_home_released 非触摸即 toggle）。
- **基线（elden6 部署前同会话）**：展开态拖拽（底带上拖/顶带下拖）均无状态变化 = 造红符合预期；
  基线的②对照未量（角点伪影），已如实标注。
- **安全态**：uinput 进程/设备/临时件全清；profile.d、environment.d、greetd config、session-user
  脚本已还原原件；elden7 留守；回滚 = 重装 elden6 两枚 deb（out/phosh-abi21-r76/）+ hold + 受控重启。

## 新发现（待父会话收口）
1. **phoc 对 `G_MESSAGES_DEBUG=phoc…` 启动即退**（greetd 循环 → start-limit-hit，整机重启恢复）；
   debug 日志口径不可用，input 枚举行用 sysfs+udev+libinput 独立上下文替代。建议立 PITFALLS。
2. 任务书 T120 判据 ① 的手势（展开态底带+上拖=折叠）与源码几何矛盾（把手=展开态顶带/折叠态底带；
   展开态 accept 要求向下），且与 ② 字面互斥——建议改写为「点击把手折叠」或先定交互口径。
3. `dpkg -i` 清 apt hold（r72 配方里补 hold 步骤不能省）。
4. root ssh 每登录拉起 root ydotoold（既有 user service，非本轮残留）。

## 产物
- `reports/t120-device-verify-r73-20261210.md`（报告）
- `scripts/t120-drag-device-probe.sh`（三态探针 + `--selftest` 造红/造绿，自测 PASS）
- `patches-userland/phosh-T120-drag-r73/repack-elden7.sh` + `out/phosh-t120-r73/pkg-elden7/`（deb×2 + SHA256SUMS）
- `out/t120-probe-r73/**`（t120virt.c、backup/phosh-elden6-aadd2167、backup-elden-session-user、
  全部截图/journal 读数）、`out/t120-probe-elden7{,b}/`（探针运行读数）
