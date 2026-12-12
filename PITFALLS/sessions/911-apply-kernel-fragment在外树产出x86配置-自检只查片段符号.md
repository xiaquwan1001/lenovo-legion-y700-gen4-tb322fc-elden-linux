# #911 `apply-kernel-fragment.sh` 在外树（`K=` 非默认）上返回 0，但 `.config` 已被改成 **x86**；它自己的「逐条核对」只查片段里的符号 ⇒ 假绿

## 症状

T130（Rust binder）在 S2 树（`K=~/elden-cache/wt/lts-74`）上跑：

```
FRAG=patches/config-s2-rust-binder-20261212.fragment K=~/elden-cache/wt/lts-74 \
  SNAP=patches/config-s2-rust-binder-20261212-snapshot bash scripts/apply-kernel-fragment.sh
→ [kconf] 3/3 符号逐条一致
→ rc=0
```

`CONFIG_RUST=y` / `CONFIG_ANDROID_BINDER_IPC_RUST=y` 确实在，但整份 `.config` 只剩 251 640 B（原 330 938 B），
首行是 `# Linux/x86 7.4.0-rc6 Kernel Configuration`，`CONFIG_ARM64` / `CONFIG_ARCH_QCOM` / `CONFIG_DRM_MSM` 全部消失。

若不是 `scripts/build-kernel.sh` 开头那道 `CONFIG_ARCH_QCOM=y` 守卫，这会**编出一份能过、上机全无 qcom 驱动**的死内核
（与 vk81/82/83、`PITFALLS #899` 同一类）。

## 为什么「自检绿」

脚本第 4 步只对**片段里出现的符号**逐条核对（本例 3 个：`RUST` / `ANDROID_BINDER_IPC_RUST` / `ANDROID_BINDER_DEVICES`）。
这份片段恰好是 arch 无关 + 纯可选项 ⇒ x86 配置里也能全绿 ⇒ **判据对「arch 被换掉」零判别力**。

同文件的 `repin()` 会回钉 `CONFIG_ARCH_QCOM` 等锚点，但它只在「片段合并前后值不同」时补，且锚点补进 x86 配置也无意义。

## 判据（下次怎么防）

- **任何改 `.config` 的操作，自检必须加 arch 锚点**：`head -3 .config | grep -q 'Linux/arm64'` +
   `grep -qE '^CONFIG_ARM64=y'` + `grep -qE '^CONFIG_ARCH_QCOM=y'`，三条缺一即判红（这次是我手动补的，脚本没有）。
- **不要在无 `ARCH=arm64` 的情况下跑 `make olddefconfig`**，即使是 `KCONFIG_CONFIG=/tmp/…` 的「副本」：
   实测同一命令在本树里跑过后，树内 `.config` 也会变成 x86（与 `#899` 的「裸 make 触发 oldconfig」同族）。
   只读复算用 `ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- make KCONFIG_CONFIG=<abs> olddefconfig`，并事后核首行。
- **恢复口径**：`apply-kernel-fragment.sh` 每次会在 `patches/config-before-fragment-<ts>.bak` 留前置快照 ——
   这次靠它回到 arm64（330 938 B）；回退后先核 `CONFIG_ARM64=y` / `CONFIG_ARCH_QCOM=y` 再继续。

## 关联

- 同族：`#899`（外树 worktree 裸 `make … qcom/<board>.dtb` ⇒ oldconfig 写坏 `.config`）
- 同族：`#896`（`LOCALVERSION=` 与 `CONFIG_LOCALVERSION` 叠加 ⇒ UTS 超 64 字符，本次第二轮重编即踩到：
  `7.4.0-rc6-debug-vk189-suspend-debug-vk189-suspend-rustbinder-g06781135fc2d exceeds 64 characters`）
- 本条目现场：`reports/droidloom-cellnet-r86-20261212.md`、`TASKS/next/T130.md`
