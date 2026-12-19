# 升级波次总账（2026-11-29 收尾）— 六路并行产物 + 上机进度

> 用户 2026-11-29 裁决：「全部允许；2 走尽量能升就升；安卓没有用户数据」。
> 本文件 = **这一波的总账**（谁产出了什么、上机到哪一步、下一步怎么接）。逐件细节在各分报告里。

## 0. 总账表

| # | 目标 | 主机侧产物 | 上机状态 | 分报告 |
|---|---|---|---|---|
| 1 | **droidloom 54**（宿主件 + runtime + image） | `scripts/droidloom-54-upgrade.sh`（三态）+ 两包解包 + 8 件补丁宿主件 | ✅ **已上机成功**（`package.json` release=54、cell ready、adb 在线、`--failed` 空、grim 81 KB） | `droidloom-54-pkg-prep-20261129.md`、`droidloom-54-device-window-20261129.md` §6 |
| 2 | **phoc 0.59**（静态嵌 wlroots 0.20.2 + 5 枚在役补丁） | `out/phoc059-bundle/`（`phoc` sha `61507bfa…` + 6 私有库）+ `scripts/phoc-059-deploy.sh` | ⛔ **单件替换不成立，已回滚**：手动起得来（165 Hz modeset），greetd 下 20 s 内退出 ⇒ **必须与 phosh 0.59 同批** | `phoc-059-device-bundle-20261129.md`、`phoc-059-patched-rebuild-20261129.md`、`phoc-059-device-window-20261129.md` |
| 3 | **stevia 0.59** | `patches-userland/stevia-059-20261129/`（7 补丁 + overlay + `deploy.sh`），二进制 sha `baa34fe2…`（GLIBC 2.34、NEEDED 22/0 缺） | ⬜ 未上机（与 phosh 0.59 同批，因 schema 从 `sm.puri.phosh.osk` 改 `mobi.phosh.osk`，仓内 15 个脚本要同改） | `stevia-059-build-20261129.md` |
| 4 | **phosh 0.59 依赖三件** | `out/phosh059-stage/`：`gsettings-desktop-schemas 51.0-2`、`gnome-settings-daemon 49.1-0elden1`、`xdg-desktop-portal-phosh 0.59.0`（+19 件传递依赖，共 283 项依赖/NEEDED 全满足） | ⬜ 未上机 | `phosh059-stage-20261129.md`、`phosh059-deps-completion-20261129.md` |
| 5 | **phosh 0.59 本体** | `out/phosh059-stage/phosh_0.59.0_arm64.deb`（+ 真拆出的 `phosh-common_0.59.0-elden1_all.deb`），带 reclaim 0001/0002 + report-scale， 导出符号零删除，GLIBC 2.39 | ⬜ 未上机（等 2+3+4 同批） | `phosh-059-build-20261129.md` |
| 6 | **内核 LTS 基线**（P5 裁决 = 落 LTS） | `build/replay-20261129/pristine-7.2.15/`（tag `v7.2.15-base`）+ `patches/replay-20261229-lts/` 3 枚；`Image.gz` 20 781 190 B、DTB 149 098 B、**1494 .ko**（在机 1505，差 11 项已逐条登记） | ⬜ 未上机（`fastboot boot` 零写盘验证需一次 BL 窗口） | `kernel-lts-replay-20261129.md` |

## 1. 这一波得到的三条硬结论（写进口径，下轮直接用）

1. **phoc / phosh 必须同批**：phoc 0.59 单独上会「起得来但会话活不过 20 s」，因为它带的 shell 是 phosh 0.46。分层升的边界在 gmobile/stevia 这一层为止，再往上要整批。
2. **私有 bundle 库只放「系统没有且真用到」的**：本机 phoc 0.59 一个 pixman 0.46 都不需要（36 个符号 0.44 全有）；而按 sid 编的 pixman 会带 `sqrtf@GLIBC_2.43`，因为交叉工具链的 `LIBRARY_PATH` 把宿主 glibc 2.43 排在 sysroot 前面。
3. **droidloom 的 release = 宿主件 + runtime + image 三件套，且 `image-NN` 是增量包**（只带可写 `vendor.raw.img`，只读系统镜像来自 base 包）。换的时候不能把 `images/` 整目录删掉。

## 2. 下一轮的执行顺序（物料都在盘上，一条命令一件事）

```sh
# A. 桌面栈整批（一次 greetd 重启，失败按 phosh-059 报告的回滚矩阵逐件退）
sh scripts/phosh059-stage-check.sh                 # 期望：283 checked / 0 missing
#   → 装 schemas 51 → gsd 49.1 → xdp-phosh 0.59 → phosh-common 0.59 → phosh 0.59
#   → phoc: sh /root/phoc059-bundle/phoc-059-deploy.sh --apply
#   → stevia: sh /root/stevia-059/deploy.sh --apply（同批改 schema 名引用）
# 判据：桌面起 + grim >60KB + cell ready + systemctl --failed 空 + ime-single-stack C1–C9

# B. 内核 LTS（零写盘先验）
#   用 patches/replay-20261229-lts + 在机 .config 出 boot.img → fastboot boot → uname -r 断言
#   （模块要整套 /lib/modules/<UTS> 同步部署；回退 = boot_b 不动）

# C. 收尾清理
rm -rf /root/droidloom-54 /root/phoc059-bundle        # 设备侧临时物料
```

## 3. 已知缺口（登记，不在本轮）

- `xdg-desktop-portal-phrosh 0.59`（Rust portal）**已移入 `out/phosh059-stage/deferred/`**：它要 sid 的 glib 2.88+/gtk4 4.20+/adwaita 1.10 核心栈 ⇒ 违背「不动 trixie 核心库」边界，单独立项。
- phosh 0.59 的 weather 插件：gsd 49.1 的 `libgweather-4-4t64` 实际 NEEDED 只需 `libgweather-4.so.0`（trixie 已有）⇒ Depends 已改正，功能不丢。
- 内核 LTS 的 `.ko` 差 11 项（7.3 新 SoC 模块 / =m→=y / config 改名），已逐条登记在 `kernel-lts-replay-20261129.md`。
