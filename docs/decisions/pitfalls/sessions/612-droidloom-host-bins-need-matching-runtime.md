# #776 droidloom 宿主件跨 release 升级被 image 侧 `input wire ABI` 挡住（54 件装上即 Cell 起不来）

- **日期**：2026-11-29（父代理按 T59 计划把 52→54 宿主件整批替换后实测）
- **现场**：8 件 54 宿主件全部装好、`droidloomd` active、无残留 failed unit，但 user 侧 `droidloom.service` 反复重启，
  journal 稳定停在 **`droidloom-wayland: Wayland transport failure: native input wire ABI 8 != 9`**；`cell is stopped`。
- **真因（源码级）**：`graphics/droidloom-wayland/src/input.rs:54-55` 硬判 `wire != PROTOCOL_MAJOR`；
  52→54 把 `graphics/droidloom-input-protocol/src/lib.rs` 的 `PROTOCOL_MAJOR` **8 → 9**；
  对端在 **Android runtime 包**（`/usr/lib/droidloom/runtime/framework/services.jar` + oat，包元数据
  `/usr/share/droidloom/package.json` 记 `release: 51`）⇒ 只换宿主件 = 协议两档。
- **判据（上机前可零风险判定）**：
  ```sh
  grep -h PROTOCOL_MAJOR build/droidloom-{旧,新}-src/graphics/droidloom-input-protocol/src/lib.rs
  ssh elden-root 'cat /usr/share/droidloom/package.json'    # release = 对端代次
  ```
  两者代次不一致 ⇒ **不要上机**（换了必挂，且挂法看起来像「件坏了」）。
- **处置**：整批回滚到备份（8 件 sha 全回 52 值）+ `systemctl start droidloomd` + `systemctl --user reset-failed/start droidloom` ⇒ 20 s 内 `Android is ready`。
- **可复用口径**：droidloom「release」= **宿主件 + runtime 包**两半；`package.json` 的 `release` 本身可能过期（本机记 51 实跑 52），
  所以判据要用「宿主件源码 PROTOCOL_MAJOR ↔ runtime 侧同常量/代次」而不是只看包元数据。
- **取证件**：`archive/20261219-reports-old/droidloom-54-device-window-20261129.md`（时间线、8 件 sha、回滚实测）。
