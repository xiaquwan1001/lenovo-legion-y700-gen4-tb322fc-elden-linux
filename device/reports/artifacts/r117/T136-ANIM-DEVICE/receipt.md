# 回执 · r117 lane B · T136-ANIM-DEVICE（2026-12-16）

## 1. 结论

**PASS（v2 修订版稳定，在役）**；**v1（r116 草案原样）上机 FAIL**（断言中止，已自动回滚，不留在役）。

| 项 | 结论 |
|---|---|
| 构建（r116 0001 原样，v1） | 成功，0 新告警，件 `368d4372…`（843464 B） |
| 上机 v1 | **FAIL**：第 2 次旋转 `phoc: types/buffer/buffer.c:65: wlr_buffer_unlock: Assertion 'buffer->n_locks > 0' failed.`（19:48:47，SIGABRT，2 份 core）；`dmesg hangcheck=0 / recover_worker=0`（非 GPU lockup） |
| 回滚演练 | **PASS**：脚本按回滚门自动装回 `8e8b7219…` + 重启 greetd，`phoc=1 phosh=1 failed=0 hc=0 rec=0` |
| 修订（经父会话批准，3 处 `wlr_buffer_unlock`→`wlr_buffer_drop`）+ 重建 v2 | 成功，0 新告警，件 `2533c1f2…`（843464 B） |
| 上机 v2 验收 | **稳定 PASS**：静置 80 s + 10 次旋转（90/270/90/180/normal ×2）+ 观察 150 s + 300 s，deploy 后 ~13.9 min：`hc=0 rec=0 gres=0 to=0 atombusy 不增`、`phoc=1 phosh=1`、`failed=0`、无新 core、60 张 grim 全非黑 |
| R1 无黑屏 | PASS |
| R2 过渡动画 | **PARTIAL / 未证实**：过渡帧存在且非黑（f0≠f1，7.2–9.7% 像素差，含旧帧内容），但中间帧旧帧方向倒置/侧向（a2-f0 倒置半屏、a4-f0 侧向 90°、a5-f0/b5-f0 同型），视觉可接受性需目视；无逐帧录屏 |
| R3 输入坐标 | **未证实**（补丁只改 `src/output.c` 不触输入；未真手指标定、未注入 tap 校验） |
| R4 在役不破坏 | PASS |
| R5 回滚齐全 | PASS（备份 + 设备回滚件 + 已实际演练） |

**当前在役**：`/usr/bin/phoc` = `2533c1f225b33b5270b5d4d0b8647784efc4b748daaceaded117143c184b6bf8`（v2 动画件）；设备健康
（内核 `7.4.0-rc6-debug-vk189-…-g0c176e8fd5eb`、boot 18:08:33 未重启、`greetd=active`、`phoc=1 phosh=1`、`failed=0`、
`hangcheck=0`/`recover_worker=0`、`Transform: normal`、divert `elden-phoc-059-override` + `apt-mark hold phoc` 在位）。

回滚命令：
```sh
ssh root@192.168.7.1 'sh /tmp/phoc-install-r117.sh --install /tmp/phoc-r113-freeze; \
  systemctl stop greetd; sleep 3; systemctl start greetd'   # 或 --install /root/phoc-current-r96
```

## 2. 产物

- 补丁：`patches-userland/phoc-rotation-anim-r117-20261216/0001-output-rotation-animation-render-pass.patch`（`df6607b5…`，11371 B）、`delta-vs-r116-0001.patch`（`4de84a8f…`）、`README.md`
- 构建树/件：`out/t136-rot-anim-r117-20261216/phoc-src/`、`phoc-r117-anim`（v2 =`2533c1f2…`）、`phoc-r117-anim-v1-abort`（v1=`368d4372…`）
- 备份：`out/t136-rot-anim-r117-20261216/backup/{phoc-r113-freeze(8e8b7219…), phoc-r96-baseline(ac514cf3…)}`
- 日志：`out/t136-rot-anim-r117-20261216/logs/{build.log, build-v2.log, syntax-check-v2.log, device-run1.log, device-run2.log, journal-v1-crash.txt, sha256.txt}`
- 截图：`out/t136-rot-anim-r117-20261216/screenshots/r117-*.png`（60 张）
- 归档：`reports/artifacts/t136-r117-20261216/`（日志 + 7 张样本截图 + v2 件 + `sha256.txt`）
- 报告：`reports/t136-rot-anim-device-r117-20261216.md`

## 3. 关键数字

| 项 | 值 |
|---|---|
| 基座 | `/tmp/t136-phoc-src` @ `5f666ae5`（r96 + r113 0001..0003） |
| r116 原补丁 sha | `8a6d85a13f273c810fa94609c5a57e359a71f45e2bcefbea57117c8552187488` |
| r117 完整补丁 sha | `df6607b598bd997b675bb8650645030128bea2166152ffec8b61f9f38988d7b9` |
| 编译器 / 构建 | chroot Debian sid `aarch64-linux-gnu-gcc-16`；meson + ninja 1.13.2；715 targets |
| 构建耗时 | v1 113.8 s、v2 95.2 s（rc=0；0 新告警，仅既有 `input-popup.h:45 -Wredundant-decls`） |
| v2 件 | `2533c1f2…`（843464 B，RUNPATH `$ORIGIN:/opt/elden-phoc-059`）；构建树原件 `ba785f08…`（两次构建同 sha） |
| v1 件（失败） | `368d4372…`（843464 B）；构建树原件 `01f93926…` |
| 上机前在役 | `8e8b72197b32d3acb9f4586d61eaa88d8d083532c0765bad25320d884ecb3c95`（freeze）；回滚 r96 `ac514cf35644baa4b86edd0bb0b0517cd2891a8484590903db736665aeefa78c` |
| v1 崩溃 | 19:48:47 / 19:48:50 两次 `wlr_buffer_unlock: Assertion 'buffer->n_locks > 0' failed`（`types/buffer/buffer.c:65`），core 2 份（358 MB + 252 MB） |
| v2 观察 | 静置 80 s（8 采样）+ 旋转 10 次（2 pass ×5）+ 观察 150 s（10）+ 300 s（20）= 50 条 SAMPLE（含 pre/final 各 1）；自 greetd 起到末次核查 ~13.9 min |
| v2 计数 | `hc=0 rec=0 gres=0 to=0`，`atombusy` 恒 1013，`core` 恒 2（v1 遗留），`phoc=1 phosh=1` |
| 截图 | 60 张全非黑（实测 mean 3.30–3.88，bright% 4.54–5.23%）；中间帧 f0 与稳态 f1 像素差 7.2–9.7% |
| 回滚件（设备） | `/tmp/phoc-r113-freeze`、`/root/phoc-current-r96`、`/tmp/phoc-install-r117.sh`（=`scripts/phoc-install.sh`，`894a87a5…`） |

## 4. 复现

```sh
# 1) 主机侧：补丁 apply 检查 + 构建（aarch64 release，0 新告警）
cd /tmp/t136-phoc-src && git apply --check \
  /home/xuqianhui/y700-elden/patches-userland/phoc-rotation-anim-r117-20261216/0001-output-rotation-animation-render-pass.patch
sudo -n /usr/local/sbin/elden-chroot-build \
  /home/xuqianhui/y700-elden/out/t136-rot-anim-r117-20261216/phoc-src \
  --name t136-rotation-anim-r117 \
  --subprojects-from /opt/elden/arm64-sid/build-phoc-src0580/phoc -- \
  -Dbuildtype=release -Dembed-wlroots=enabled -Dgtk_doc=false -Dman=false \
  -Dwlroots:renderers=gles2 -Dtests=false -Dxwayland=disabled
# 2) 件：cp /opt/elden/arm64-sid/build-t136-rotation-anim-r117/build/src/phoc out/t136-rot-anim-r117-20261216/phoc-r117-anim
#    sha256sum = ba785f08…；patchelf --set-rpath '$ORIGIN:/opt/elden-phoc-059' → 2533c1f2…
# 3) 上机（先取锁 scripts/device-lock.sh -w 3600 …）
#    scp phoc-r117-anim → /tmp/phoc-r117-anim-v2; scp backup/phoc-r113-freeze → /tmp/phoc-r113-freeze
#    scp scripts/phoc-install.sh → /tmp/phoc-install-r117.sh; scp out/.../device-rot-anim-test.sh → /tmp/r117-rot-anim-test.sh
#    ssh root@192.168.7.1 'sh /tmp/phoc-install-r117.sh --install /tmp/phoc-r117-anim-v2; \
#      systemctl stop greetd; sleep 3; systemctl start greetd'
#    ssh root@192.168.7.1 'sh /tmp/r117-rot-anim-test.sh'    # 内含回滚门（自动回滚 + 退出码 2）
# 4) 证据：scp 'root@192.168.7.1:/tmp/r117-*.png' out/.../screenshots/；日志见 logs/device-run{1,2}.log
```

（未 git commit / push；未写 `TASKS/**`、`versions/**`、`INDEX.md`、其他 lane/peer 文件。）
