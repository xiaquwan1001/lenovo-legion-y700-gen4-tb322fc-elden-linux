## #899 在外树 worktree 里裸跑 `make … qcom/<board>.dtb` ⇒ 触发 oldconfig 交互，`.config` 被写坏（`# CONFIG_ARCH_QCOM is not set`）

**症状（2026-12-11，S2 7.4 树 `~/elden-cache/wt/lts-74`）**

想单跑 dtbs_check，直接：

```sh
cd ~/elden-cache/wt/lts-74 && make -s W=1 CHECK_DTBS=y qcom/sm8750-lenovo-elden.dtb
# 第一次：没有规则可制作目标（忘了 ARCH/CROSS）⇒ 补上后：
make -s ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- W=1 CHECK_DTBS=y qcom/sm8750-lenovo-elden.dtb
#   * CoreSight Tracing Support (CORESIGHT) [N/m/y/?] (NEW)  Error in reading or end of file.
```

`stdin` 是 EOF ⇒ kconfig `oldconfig` 拿不到回答，却已经**把 `.config` 写成默认/半成品**：
`CONFIG_` 行数 10 183 → **7 206**，`ARCH_QCOM` 从 `=y` 变成 `# … is not set`，`.config.old` 也一起被覆盖
（同一分钟，所以「从 .config.old 恢复」这条路也是死的）。下一次 `build-kernel.sh` 报
`ERROR: CONFIG_ARCH_QCOM missing in .config (corrupted by olddefconfig?)`。

**为什么会在 build 之前触发**：kbuild 发现 `.config` 相对 Kconfig 需要重新 `syncconfig`（本树 `.config` 是
`olddefconfig` 静默生成的，缺 symbol 时 `oldconfig` 会**交互提问**）⇒ 任何裸 `make <target>` 都可能踩。
`build-kernel.sh`/`env-build.sh` 不会踩：它们走 `kbuild()`，且在 `make` 前有 `CONFIG_ARCH_QCOM` 断言。

**恢复（实测 5 s）**

```sh
cp ~/elden-cache/wt/lts-738/.config ~/elden-cache/wt/lts-74/.config      # 同族上一版树的 .config
cd ~/elden-cache/wt/lts-74 && make -s ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- olddefconfig </dev/null
grep -E '^CONFIG_(ARCH_QCOM|DRM_MSM|SND_SOC_QDSP6)=' .config              # 必须都是 =y
```

`olddefconfig` 静默、不写交互；与上一版配置的差异实测 86 行（跨版本正常漂移），
关键本地件（`LEDS_QCOM_FLASH=m`、`QCOM_FASTRPC=m`、`ATH12K=y`、erratum `ARM64_ERRATUM_2738461=y`）都在。

**判据（别只看「编过了」）**

- 动手前 `grep -c '^CONFIG_' .config`（同族树数量级 ~10 k，掉到 7 k 就是被写坏）；
- 任何 `[N/m/y/?] (NEW)` 提示 = **立刻 Ctrl-C**，不要在 EOF 下让 oldconfig 收尾；
- 改 dtb 后单跑检查：用 `scripts/build-kernel.sh dtbs`（Kbuild 走 kbuild()，不会交互），
  dtbs_check 用 `make -s ARCH=arm64 CROSS_COMPILE=… W=1 CHECK_DTBS=y <target>` **但先确认 `.config` 在期**，
  并把 stdout 末尾 `Error in reading or end of file` 当红。

**教训一句话**：外树 worktree 里没有「只读的 make」——`make <path>` 也会先 `syncconfig`。
