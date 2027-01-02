# sensors-userspace/ — 传感器用户态（libssc / iio-sensor-proxy / sensorspd / hexagonrpcd 用户态）

本主题收口「Linux 用户态传感器栈」的研究报告、上游投递归档与后续补丁/脚本落点。

## 边界（什么在别处）

- **内核态**：SSC/ADSP 驱动、DTS、内核补丁与真机证据在 `kernel/sensors/`（`patches/`、`reports/`、`drafts/`、`pitfalls/`），不在本主题。
- **实际部署文件**：`distro/packaging/elden-userland/`（`files/`、`hooks/`、`build/`、`extra/`）与 `distro/rootfs/`、`distro/mobian/`，不在本主题。
- **容器/安卓侧**：`droidloom/`（Android sensors HAL）、`waydroid/`（容器 sensors UDP），不在本主题。
- **`phosh/` 侧**：phosh 旋转/Claim 生命周期代码与 `phosh/reports/` 其它文件由 phosh 主题管理；本主题两份上游草稿已归位 `sensors-userspace/drafts/`（`iio-sensor-proxy-upstream-20261224/`、`libssc-upstream-20261224/`）。

## iio-sensor-proxy !415 · 启动期竞态

- [Sicelo 的回帖、Guido 的 3 条未解评审与主机对照](reports/iio-415-20261230.md) · [私有总线复现](scripts/iio-415-startup.py)。1 月 1 日 Sicelo 自行结束旧讨论，不追帖。!415 在持名前处理移除事件 5/5，master 0/5。另有 libssc v0.4.4 空 registry 等待 198 s、第二实例改模拟采样率的对照。

## iio-sensor-proxy #442 · 最后一个客户端释放时的挂起 Claim

- [!421 原生回归测试与独立 SSC 跳过计数实验](reports/iio-421-integration-20261230.md)：Forky、Trixie 普通构建无需 QRTR；合计 master 复现 6/6、!421 通过 24/24。[独立测试提交](https://gitlab.freedesktop.org/xuqianhui/iio-sensor-proxy/-/commit/c688766e3ed739d242fc04e7abc1ae3a633a612f)已追加到 !421，MR CI 2/2，新增测试实跑 4/4。SSC 只在 [#443](https://gitlab.freedesktop.org/hadess/iio-sensor-proxy/-/work_items/443) 询问，v2 留在本地。
- [!421 / !422 两条 rebase 请求与 Forky 对照](reports/iio-rebase-421-422-20261229.md)：[!421 已 rebase 并回复](https://gitlab.freedesktop.org/hadess/iio-sensor-proxy/-/merge_requests/421#note_3882614)，MR 流水线 2/2，远端 SSC 四项跳过；[!422 已说明并关闭](https://gitlab.freedesktop.org/hadess/iio-sensor-proxy/-/merge_requests/422#note_3882610)，保留原分支。
- [#443 SSC 跳过计数已开 MR !424](https://gitlab.freedesktop.org/hadess/iio-sensor-proxy/-/merge_requests/424)：Guido 回复支持；commit `cd923d1a`（未签名，按 fdo 非内核线不要求 DCO）已推送，Trixie/Forky 无 QRTR 均实测 22 OK / 4 SKIP。[备料](drafts/iio-ssc-skip-mr-20261230/README.md) · [报告](reports/iio-ssc-skip-mr-20261230.md) · [SENT](drafts/iio-ssc-skip-mr-20261230/SENT.md)。
- [Draft !421](https://gitlab.freedesktop.org/hadess/iio-sensor-proxy/-/merge_requests/421) · [投递回读](drafts/iio-442-mr-20261229/README.md) · [CI 失败归因与对照](reports/iio-442-ci-421-20261229.md) · [隔离 QRTR 复跑](scripts/iio-442-20261229/ci-replay.py) · [CI 对照评论](https://gitlab.freedesktop.org/hadess/iio-sensor-proxy/-/merge_requests/421#note_3881798)
- [原 CI !422（已关闭）](https://gitlab.freedesktop.org/hadess/iio-sensor-proxy/-/merge_requests/422) · [投递回读](drafts/iio-ci-ssc-server-20261229/README.md) · [两条流水线、四个 job](reports/artifacts/iio-ci-ssc-server-20261229/mr/pipelines.json)：MR 普通 trixie 两轮各 21/21，libssc 因 QIPCRTR 不可用退出 77；push 在取源码前被拒。
- [设备 4/5elden 对照](reports/iio-442-20261229.md) · [6elden 的驱动重入防护](reports/iio-442-reentrancy-20261229.md)是独立改动，不在 !421。

## libssc PR #143 · 关闭请求与 message 130

- [真机与 mock 对照报告](reports/libssc-pr143-close-followup-20261228.md) · [逐请求证据](reports/artifacts/libssc-pr143-close-20261228/on-device/wire.tsv) · [维护者追问备稿](drafts/libssc-upstream-20261224/pr-143-close-followup-20261228.md)
- [归档离线检查](scripts/libssc-pr143-close/check-report.py) · [复跑入口](scripts/libssc-pr143-close/replay.sh)（默认仅 QEMU；显式 --device 才上机）
- [独立 main 补丁与原生回归](reports/libssc-disable-main-20261228.md) · [Y700 四传感器 A/B、并发与重试实验](reports/libssc-disable-device-20261228.md) · [逐次应答](reports/artifacts/libssc-disable-device-20261228/device/cycles.tsv) · [上游备忘](drafts/libssc-disable-main-20261228.md)（未部署）
- [旧版 #143 基线的 mock 实验](reports/libssc-disable-response-20261228.md)仅供对照，勿与独立 main 补丁叠加。
- [Y700 连续 close 清理 report_id 真机 A/B](reports/libssc-close-retry-device-20261229.md) · [逐例结果](reports/artifacts/libssc-close-retry-20261229/device/cycles.tsv) · [复跑与核验脚本](scripts/libssc-close-retry/)（真机 72 例通过，未部署）

## iio-sensor-proxy 3.9-4elden 部署与 libssc2 deb 备料

- [iio-sensor-proxy 3.9-4elden 真机部署/复验/回滚读回](reports/iio-3.9-4elden-deploy-20261228.md)（真机已实证；脚本 `scripts/iio-3.9-4elden-deploy/`）
- libssc2：[路径 B 构建](reports/libssc2-deb-0.4.4-2.1+0001-0003-pathb-20261228.md) · [在役 0.4.4-2.1+0001-0003b 与回滚](reports/libssc2-deb-device-20261228.md) · [同步等待单变量实验](reports/libssc-sync-wait-single-variable-20261228.md) · [临时客户端 ppoll 对照](reports/libssc2-ppoll-ab-20261228.md)；[路径 A 备料](reports/libssc2-deb-0.4.4-2.1+0001-0003-20261228.md)未部署。

## 目录

- `reports/`：2026-12-24 传感器用户态调查报告（iio-sensor-proxy 3.9 契约 / #437/#441 / 25 s Claim 超时 / libssc 采样率与 Message 130、SSC 固件 rate 上机实验）。
- `drafts/iio-sensor-proxy/INDEX.md`：iio-sensor-proxy 上游投递归档（原 `device/drafts/freedesktop-upstream-20261221/iio-sensor-proxy/`）。
- `patches/`：[message 130](patches/libssc-message130-20261227/)、[独立 disable 应答](patches/libssc-disable-main-20261228/)、[直接重试实验](patches/libssc-close-retry-20261228/)；旧批仍在 `kernel/sensors/patches/{libssc-20261221,iio-sensor-proxy-20261128,iio-sensor-proxy-20261128-v2}/`。本主题测试位于 `scripts/`，其他探针/部署脚本在 `kernel/sensors/scripts/` 与 `distro/packaging/elden-userland/`，踩坑仍在 `kernel/sensors/pitfalls/`、`device/pitfalls/sessions/`。
- 历史迁移：原 `device/drafts/freedesktop-upstream-20261221/iio-sensor-proxy/` → `drafts/iio-sensor-proxy/`；`phosh/reports/` 传感器报告 → `reports/`。
- `archive/`：归档（默认检索跳过）。

- 报告内的 `phosh/reports/artifacts/...` 取证路径仍指向原处（本次未移动 artifacts）；旧 `phosh/reports/` 报告引用已在文件内更新为新路径。

## 收尾屏态终态口径（2026-12-27 增补；SensorProxy 替身）

- 根因：2026-12-26 夜夹具收尾后 Linux 显示器留在亮屏过夜 ⇒ 掉电 boot-loop。
- `scripts/sensorproxy-mock.sh down` 固定读回断言（缺一即 rc=1）：
  `systemctl is-active iio-sensor-proxy` = active、`HasAccelerometer` = b true、
  `ps -eo comm` 的 `iio-sensor-pro` ≥ 1、`mock_proc=0`、`/tmp/sensorproxy-mock` 已清空（`residue_dir=absent`）；
  `emit.log` 尾部先打到输出当证据再清空目录。
- **屏态终态钩子**：替身自身**不**代替调用方熄屏；调用方夹具（如 `phosh-2018-fixture.sh`、
  `device/fixtures/scenes/rotate-4dir.scene`）在 `down` 之后统一执行熄屏并读回 `drm_dpms=Off`：
  直接调 `device/scripts/fixture-screen-teardown.sh --out <证据目录>`，或调替身封装的
  `sensorproxy-mock.sh screen-teardown --out <DIR>`（薄封装同一入口）。
- 自测：`sh sensors-userspace/scripts/sensorproxy-mock.sh selftest`（假 device-ctl，不碰设备；
  含 down 固定断言、残留目录必红、屏态钩子 PASS 读回）。
- 状态：host selftest 全绿；设备重跑**未上机**。
