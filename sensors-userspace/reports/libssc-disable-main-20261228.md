# libssc：让 close() 报出非零 SSC disable 状态（2026-12-28）

**两架构各 19/19，通过与 #143 合用的各 20/20。** 同一测试程序配原库，QMI 成功、SSC 状态 1 或 7 的 **6/6** 次关闭错误地返回成功；换补丁库后这 6 次均返回带状态值的 GError，缺字段和 0 的 6 次仍成功。真机非零应答**未证实**。本批只在独立虚拟机测试，**未上机、未部署**，没有推送、发评论、开 PR 或改 #143。

后续另批：[Y700 原版/补丁版 A/B 与重试验证](libssc-disable-device-20261228.md)。该批上机的是这里的独立 main 版本；没有在设备上观察到非零 SSC 应答。

## 交付与范围

[Dylan 在 #143 的邀请](https://codeberg.org/DylanVanAssche/libssc/pulls/143#issuecomment-30889577)针对非零 SSC 应答。单独以 [main 61d3f46](https://codeberg.org/DylanVanAssche/libssc/commit/61d3f4676e2bc88f2b1465bba8c411abd96d6764) 为基线，两份补丁按顺序应用，不需要合入 #143，也**不要叠加**此前基于 PR HEAD 的 [0x11 实验补丁](libssc-disable-response-20261228.md)。本地分支 `close-disable-response` 在独立 clone 内，持久交付物以这两份 format-patch 为准。

1. [878b5ff · 实现](../patches/libssc-disable-main-20261228/0001-client-report-nonzero-SSC-status-on-disable.patch)：用每个发送任务自己的 message ID 区分请求。先保留原有 QMI 传输和 Result 检查；只对 disable（10）读取可选 Response（0x11）。非零返回私有 `ssc-client` 错误，消息含数值；不更改其他请求、不新增等待或公开 API。父类 close 的错误日志移到交出 GError 所有权之前，未改变 open 路径。
2. [33a0061 · 原生回归](../patches/libssc-disable-main-20261228/0002-mocking-test-the-SSC-response-to-disable-requests.patch)：mock 解析请求后再发应答，通过 Meson 的每用例环境只给 disable 注入 absent / 0 / 1 / 7。真实调用加速度计 new → open → close_sync，检查返回值、域、错误码和消息。测试只验证应答传播，不用 mock 工作者的存活推断 DSP 是否停采。
3. [英文回复与 PR 备忘](../drafts/libssc-disable-main-20261228.md)：由本人按维护者要求复核、改写与亲测。仅这两份补丁涉及上游，复跑脚本、日志和备忘都留在本仓。

[Qualcomm 的 QMI 定义](https://github.com/qualcomm/sensinghub/blob/32d44975332769f62cd6ce068a4a3add66f324e3/core/qshQmiIDL/sns_client_api_v01.h#L134-L152)将可选 result 和通用 QMI 响应分开，[接口说明](https://github.com/qualcomm/sensinghub/blob/32d44975332769f62cd6ce068a4a3add66f324e3/session/1.0/inc/ISession.h#L64-L76)约定 0 成功、非零失败。这个结果属于请求本身，不是没有原请求 ID 的异步 message 130。状态 1、7 是测试值，不套用事件枚举。

保留现有 Meson 下限 1.33.4：[libqmi 首次引入 SSC 的定义](https://github.com/linux-mobile-broadband/libqmi/blob/841936567e459782b8564cde85d54f9bd4349f98/data/qmi-service-ssc.json#L19-L50)同时提供 Control 和 Response，两者均标注 1.34。没有证据说明本补丁额外需要提高版本；这也不证明原项目能在 1.33.4 构建。实际测 1.36.0 和 1.38.0。

## 测试证据

[从归档补丁重建并复跑的输出](artifacts/libssc-disable-main-20261228/replay.txt) · [提交、工具链与双基线 git am 校验](artifacts/libssc-disable-main-20261228/verification.txt) · [文件摘要](artifacts/libssc-disable-main-20261228/sha256.txt)。计数区分 Meson 测试调用和 GLib 测试项。没有把阴性对照计入通过数。

| 验证 | 证据与结果 |
|---|---|
| x86_64 原库 + 新测试 | NEGATIVE 三轮，缺失/0 正常，1/7 每轮各一条 `'success' should be FALSE`。每轮 rc=1 是预期失败；新旧测试程序 SHA256 相同，只有 guest 内的库被替换。 |
| x86_64 修订版 | FIX 4×3；另编 ASan+UBSan 4×3，均 12/12。仅新增测试跑 sanitizer，关闭 leak 检测。 |
| x86_64 全套 | BASE：7 次 Meson / 15 项 GLib；MAIN：11 / 19；COMBINED：11 / 20（含 #143 firmware-error），无跳过。 |
| ARM64 全套 | 交叉编译后在 guest 内用 qemu-aarch64 逐个运行测试二进制及对应 mock；a 为 19/19，comboarm 为 20/20。非平板执行。 |
| ARM64 独立探针 | 新旧库各 [14 用例](../patches/libssc-disable-response-20261228/mock-disable.py) ×3，复用同一 [close 探针](../patches/libssc-disable-response-20261228/close-probe.c)。只有这个附加矩阵借用合并树的 Python mock 生成 130；被测库分别为 main 原库和独立补丁库，按 SHA256 核对。old 的 PASS 表示匹配旧错误行为。QMI Internal + 非零状态仍报原域 code=3，早/晚 130 未改变返回值，重复应答只见一次返回，discovery/enable 的行为不变。 |
| 构建与集成 | 独立补丁两架构 -Dwerror=true；两边各 69 个动态导出项的类型、名称及版本标记与各自原库一致，不等同完整 ABI 证明。两份补丁在 main 和 [#143](https://codeberg.org/DylanVanAssche/libssc/pulls/143) HEAD `3b90734` 都实跑 git am；合用树等于 git merge-tree 的结果。 |

此前 [Y700 逐请求记录](artifacts/libssc-pr143-close-20261228/on-device/wire.tsv) 的 21 次 disable 均为状态 0，未运行本批补丁；不声称已在实机触发错误。没有修改 peer 工作树、原备料或系统包，mock 不注册在宿主 QRTR 总线上。

## 复跑

从本仓根执行。使用本地上游 clone（包含上述 main 提交）作为只读来源，不要求切换分支。[入口](../scripts/libssc-disable-main-20261228/replay.sh)用临时 clone 和独立 index 复原四个 git tree；[本仓 #143 补丁](../patches/libssc-message130-20261227/)生成的树已与上游 PR HEAD 比对。仅校验静态证据不需要 KVM。

~~~bash
sc=sensors-userspace/scripts/libssc-disable-main-20261228
sha256sum -c sensors-userspace/reports/artifacts/libssc-disable-main-20261228/sha256.txt
export LIBSSC_SRC=/path/to/local/libssc
"$sc/replay.sh" --check
~~~

本机复跑环境是 Ubuntu x86_64，需 KVM、qemu-system-x86_64、busybox-static、cpio、zstd、匹配运行内核的 linux-image deb（默认 apt 缓存；可传 SSC_KERNEL_DEB）、qrtr.ko.zst、GCC、Meson、Ninja、pkg-config、protoc、GLib 开发文件、Python GI/protobuf 和对应运行库。下列下载只写新目录，不装宿主包；已有同版 deb 时直接设置 SSC_DEBS 即可。

~~~bash
export SSC_DEBS=$(mktemp -d)
(cd "$SSC_DEBS" && apt-get download libqmi-glib-dev libmbim-glib-dev libqrtr-glib-dev libprotobuf-c-dev libqrtr1 protobuf-c-compiler)
# 若只跑 x86_64，省略下一行并确保 QEMU_SYSROOT 未设置。
export QEMU_SYSROOT=/path/to/arm64-sysroot
"$sc/replay.sh" --vm
~~~

ARM64 另需静态 qemu-aarch64、aarch64-linux-gnu-gcc、可用 Debian arm64 sysroot（GLib 2.84.4、libqmi 1.36.0、libqrtr-glib、libmbim、protobuf-c 开发文件和运行库）及上述两份附加探针。脚本用宿主动态加载器跟踪模式枚举依赖，不在宿主跑传感器测试。[入口 init](../scripts/libssc-disable-main-20261228/init.sh)、[native](../scripts/libssc-disable-main-20261228/native.sh)、[arm](../scripts/libssc-disable-main-20261228/arm.sh) 仅在无网卡、无共享盘的 guest 内执行，宿主直接调用拒绝码为 125。以终行附近 `JOB_RC=0` 为整体验收，不以 QEMU 正常退出或单独一行 PASS 代替。脚本不推送、不调用设备渠道。

### 备料时排除的问题

- 最初直接修改 mock 生成函数签名，与 #143 在同处插入的帮助函数有冲突。改为追加独立的 TLV 帮助函数，双基线应用和合并树检查可拦回归。
- 第一版 initramfs 缺 /usr/bin/env，无法启动 Python wrapper；已在复跑入口建立 BusyBox 链接。Meson 遇到预期失败会中止 --repeat，阴性对照改为独立三轮并逐项断言；复制过的 git index 先刷新。首次导出省略 diffstat 让风格工具把 diff 误作正文，现用标准 format-patch，风格与 ShellCheck 均通过。
