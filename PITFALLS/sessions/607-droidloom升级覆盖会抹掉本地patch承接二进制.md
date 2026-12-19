# #768 droidloom 升级包覆盖会**抹掉本地 patch 承接二进制**（`/usr/bin/droidloomd`、`package-helper`）⇒ cell 起不来

- **日期**：2026-11-28（0.1.0-51 → 0.1.0-52 升级现场）
- **症状**：`droidloomctl status` = `Android cell exited with exit status: 1`；
  `journalctl -u droidloomd.service` 每 ~4 s 一条 `unshare: 未识别的选项 "--forward-signals"`。
- **判据链（三步定位，别猜）**：
  - **① 宿主 util-linux 版本**：本机 `util-linux 2.41.5-0+deb13u1`，`unshare --forward-signals true` = rc=1
    （`--forward-signals` 要 util-linux **≥ 2.42**；`dpkg` 账自 2026-11-18 未变 ⇒ 不是宿主动过）。
  - **② 谁还带这个选项**：`sudo grep -rl forward-signals /usr/bin /usr/lib/droidloom` = `droidloomd`、
    `droidloom-supervisor`（49/51/52 三版源码都在 `runtime/droidloom-supervisor/src/development.rs:493`）。
  - **③ 为什么之前能起**：T2 的**本地 patch 002「去 `--forward-signals`」承接件是 `/usr/bin/droidloomd`**
    （只换 supervisor 不生效，实测），004（`runuser` 走 `/usr/sbin`）承接件是
    `/usr/lib/droidloom/droidloom-package-helper`。升级 `tar --zstd -xf` 直接把这俩换回上游原件 ⇒ 补丁没了。
- **错误回滚陷阱（本轮实际踩到）**：先用 `runtime-51 + image-51` 覆盖回去 ⇒ **仍然起不来** ——
  51 的 runtime 包里也是**未打补丁的上游原件**（同一 sha）。「回滚版本」≠「回滚到可用状态」。
- **正解**：升级后**必须重打 002/003/004 并重编两个承接件**（`patches/local/droidloom-local-20261127/BUILD.md`
  §5「对 source-52 重打」；实测 `002`/`004` 在 52 上 `--fuzz=0` 直接过，`003` 仍需 `--fuzz=2` 且在 002 之后，
  交叉编 26.8 s）。另：`runtime-5x` 的 `usr/bin/*` 在 51↔52 **逐字节相同** ⇒ 升级只需 image 包时**不要**顺手覆盖
  `/usr/bin`（否则又得重打）。
- **验收**：`droidloomctl status` = `Android is ready`；`sha256sum /usr/bin/droidloomd` = 自编件
  （`de0f1dca…6501`，`grep -c forward-signals` = 0）；判据②「没有 `/usr/local/bin/unshare` shim 也能起」仍成立。
- **关联**：`PITFALLS #763`（同轮验证的 IME 修复）、`TASKS/NEXT.md` T2/T50、`archive/20261219-reports-old/droidloom-upgrade-52-763-20261128.md`。

---

## 补充（2026-11-29）：**不止 `droidloomd`/`package-helper`，4 个 runtime 件也会被覆盖**

- `droidloom-runtime-0.1.0-52-aarch64.pkg.tar.zst` 里的 `usr/bin/droidloom-{wayland,audio,devices,gpu-server}` 与设备上被覆盖后的 sha **逐字相同**（`wayland 01e3d30c…`），
  而 **T43/T38 的两条 `text_input` 补丁是打在 `droidloom-wayland` 上的** ⇒ 52 升级把这条本机缓解一并抹掉，且 52 源码里仍未含该修法
  （`build/droidloom-52-src/graphics/droidloom-wayland/src/text_input.rs:243` 依旧 `Some(editor.task) == focused_task`）。
- 判据（升级后必查）：`ssh elden-root sha256sum /usr/bin/droidloom-wayland` 是否等于 52 包内原件；等于 ⇒ 补丁已丢。
- 修法：从 52 源树重打两贴（`0001` 可直接用；`0002` 对 52 上下文 **hunk FAILED**，需重生成 = `0002b-…-for-52.patch`）后只重编/只换 `droidloom-wayland`，
  其余 3 件留 52 原件（我方无补丁、换了也无差异）。全过程 + 回滚命令 = `archive/20261219-reports-old/droidloom-52-wayland-t38-rebuild-20261129.md`。
