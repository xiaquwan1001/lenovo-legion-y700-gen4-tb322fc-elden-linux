---
status: active
verified_at: 2026-12-22
review_after: 2027-03-22
source_commit: f34a574a45ee26088e0e3ec2c6c309b33c1fff8d
---
# armlinux-waydroid — TRAJECTORY（方向 / 判据 / 未决）

> 本文只保留方向决策、判据与未决；提交/文件/报告计数与阶段流水不入本文，统一用 `git log` / `git ls-files` 现场生成。
> 旧版流水可从 git 历史复核：`git log -p -- TRAJECTORY.md`。

## 1. 方向与边界

- Waydroid / Android 容器通用跟进仓（冷备定位）：容器相机、传感器、触觉、音频探针及 Debian 根搬移脚本。
- 设备 vendor 镜像、OTA zip、真机镜像证据留源仓（见 `MIGRATION.md` 与 `README.md` 边界节）；G2 主线已切 droidloom，本仓冷备跟进、不阻塞主线。

## 2. 关键决策与路线

1. **传感器路线 A/B/C 取舍（C4）**：路线 A（上游 sensorfw）因宿主无 SSC adaptor 确定性不可用；路线 B（自编 HIDL service 进 `/vendor`）会让容器卡 boot；最终选路线 C — 上游注册设计 + 宿主 gbinder 注入 + SSC→UDP 真值中继。
2. **容器网络 C1 治本**：放弃用户态 `ip route replace` workaround，改为内核开启 `IP_ADVANCED_ROUTER` / `IP_MULTIPLE_TABLES` / `IPV6_MULTIPLE_TABLES` 让 netd 自建 per-network 路由表，去 workaround 后验收通过。
3. **马达透传 C10 形态演进**：一期假 sysfs ↔ 宿主 daemon ↔ aw86927；二期自编 AIDL V2 HAL；三期把 HAL + rc + vintf fragment + 静态 RRO 固化进 `vendor.img`，运行期零 bind 挂载；内核侧 leds-class ABI 方案只登记未实施。
4. **容器相机 C5 双层路线**：先走 64-bit external camera provider 自编并烘入 `vendor.img`；再走 U7（V4L2 loopback + MJPEG 源 + gralloc YV12 布局修复）打通预览写端，遗留问题归容器 GPU/SurfaceFlinger 合成层。
5. **用户态去 Alpine 化**：Debian trixie 根替代 Alpine 根；device 侧 musl 静态/动态件 glibc 兼容问题用 `rootfs/debian/import-waydroid.sh` 检测并 glibc 重编 `sensord` 解决。
6. **G2 主路线切换**：主路线转向 droidloom，本仓按 README 定位为冷备跟进。
7. **红线治理**：冻结迁移基线 allowlist，ratchet 只允许减少、不允许新增命中；设备侧已安装的二进制/服务/包名/AIDL 服务名与历史 reports 证据不纳入改名范围。

## 3. 判据与红线

- 功能面以报告读数与复现命令闭环（`reports/c1-*`、`c3-*`、`c4-*`、`c5-u7-*`、`waydroid-*`、`wd-net-*`）。
- 红线检查：`python3 tools/redline-check.py` 必须 rc=0（基线见 `tools/redline-allowlist.tsv`，只减不增）。
- 轨迹时效：`python3 tools/trajectory-check.py`（front-matter 必填/active 过期），`--selftest` 阴性样本必红。

## 4. 未决与后续

- **容器相机 GPU/合成层**：U7 的 `SkImage::MakeFromTexture` SIGABRT 还差 B 相最小复现（相机 format/usage 直接值），以及是否在 AOSP RenderEngine 侧加兜底改动（见 `reports/c5-u7-sf-skimage-20261029.md` §8/§9）。
- **马达内核侧固化**：是否在 aw86927 驱动实现 AOSP leds-class vibrator ABI 以去掉宿主 daemon 与最后一条 sysfs bind（待裁决，见 `reports/waydroid-haptics-20261013.md` §9）。
- **C3 身份/Play Integrity**：实测三档全红（`deviceRecognitionVerdict=[]`），后续投入取决于 droidloom 需求。
- **droidloom 侧未验证项**：aarch64 自构建、Adreno 830 + freedreno DRM 实测、camera-provider 复用性、宿主触觉 daemon 的 socket 输入必要性等（见 `reports/waydroid-droidloom-userland-interface-20261026.md` §6）。
- **红线清理尾部**：历史 `reports/`、补丁源码设备名/服务名、设备专用集成脚本仍保留 allowlist 命中；在可证明安全时逐项收紧（不确定的一律跳过）。

## 5. 时间线入口与证据指针

- 完整提交史：`git log --reverse --date=short --pretty='%h %ad %s'`；迁移基线：`git show --stat <migration-tag>~1`（tag 名见 `MIGRATION.md`）；迁移说明：`MIGRATION.md`。
- 仓内报告：`reports/c1-*.md`、`reports/c3-*.md`、`reports/c4-*.md`、`reports/c5-u7-*.md`、`reports/waydroid-*.md`、`reports/wd-net-*.md`、`reports/artifacts/`。
- 源仓侧证据（本仓未包含，按 `MIGRATION.md` 白名单留源仓）：`TASKS.md`、`PITFALLS.md`、`DEVICE.md`、打包/服务清单与宿主触觉 daemon 源码等（路径前缀见 `MIGRATION.md`）。
- 检查入口：`python3 tools/redline-check.py`；`python3 tools/trajectory-check.py`（`--selftest`）。
