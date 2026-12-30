# libssc · 独立 PR — 供本人审阅的网页草稿

**Title:** `client: report nonzero SSC status on disable`

```markdown
`close_sync()` reports success when QMI succeeds even if the SSC disable reply contains a nonzero status (TLV 0x11). Return an error with the SSC status in that case. A missing or zero status still succeeds.

The mock tests cover all four cases: missing, 0, 1 and 7. On main (3b90734), 1 and 7 incorrectly succeed. With this change, both return an error. The full suite passed on x86_64 and emulated ARM64 (20/20 each).

Context: [discussion in #143](https://codeberg.org/DylanVanAssche/libssc/pulls/143#issuecomment-30889577).

Assisted-by: pi coding agent (LLM)
```

## 分支与 PR 回执（以下不贴进正文）

[维护者邀请](https://codeberg.org/DylanVanAssche/libssc/pulls/143#issuecomment-30889577)的是独立 PR，不用再开 issue 或回复已合入的 #143。按[本人撰写和测试要求](https://codeberg.org/DylanVanAssche/libssc/issues/141#issuecomment-30773708)，请自己定稿并亲测最终提交；上面是现有候选树的自动化结果，不是本人测试声明。如有改动，测试行以最终树实测为准。保留辅助披露。

- 2026-12-29 10:48 UTC：仅新建并推送 [fork 分支 `client-disable-response-status`](https://codeberg.org/xuqianhui/libssc/src/branch/client-disable-response-status)，`git ls-remote` 回读 `8a8be3032842cf66dbd7d30c78f1f5757729bdfd`。相对 `3b90734`，Codeberg 比较 API 确认仅 [实现 `ab2061b`](../../patches/libssc-disable-pr-main-20261229/0001-client-report-nonzero-SSC-status-on-disable.patch) 与 [回归 `8a8be30`](../../patches/libssc-disable-pr-main-20261229/0002-mocking-test-the-SSC-response-to-disable-requests.patch)，共 7 文件。
- 本人已手工创建 [PR #144](https://codeberg.org/DylanVanAssche/libssc/pulls/144)。[Codeberg API 回读](../../reports/artifacts/iio-415-20261230/codeberg.txt)：Dylan Van Assche 于 2026-12-29 11:55:08 UTC 合入 `8a8be30`，`merged=true`。无需重复创建。

## 证据与边界

- [当前基线复现及 VM 命令](../../reports/libssc-disable-pr-main-20261229.md#3-实测回归最新-main-基线隔离私有-qrtr-vm) · [原始输出](../../reports/artifacts/libssc-disable-pr-main-20261229/replay.txt)。基线加测试后 3 轮均复现 1/7 误报成功，候选 x86_64 和 ARM64 QEMU 各 20/20；ASan/UBSan 新用例 12/12。脚本固定候选树 `27384e1a…`，不能拿旧树复跑替代改写后实测。
- 真机 A/B：[libssc-disable-device-20261228.md](../../reports/libssc-disable-device-20261228.md)。54/54 次正常关闭成功（原版与补丁各 27），**60 条真实 disable 应答均为 QMI SUCCESS、SSC 0**；另 6/6 次仅在进程内把读到的 0 换成 1/7/1，均得到预期的 ssc-client 错误，硬件实际已回 0。未向加速度计发 514，未制造真实拒绝。
- 状态/协议依据：[Qualcomm `ISession.h`](https://github.com/qualcomm/sensinghub/blob/32d44975332769f62cd6ce068a4a3add66f324e3/session/1.0/inc/ISession.h#L64-L76)（0 成功、非零失败）与 [sns_client_api_v01.h](https://github.com/qualcomm/sensinghub/blob/32d44975332769f62cd6ce068a4a3add66f324e3/core/qshQmiIDL/sns_client_api_v01.h#L134-L152)；该 0x11 属于请求应答自身，**不能套用为 130 事件枚举**。

旧基线真机证据离线校验（需本机 44 份原始日志）：

```bash
sc=sensors-userspace/scripts/libssc-disable-device
ev=sensors-userspace/reports/artifacts/libssc-disable-device-20261228
sha256sum -c "$ev/sha256.txt"
python3 "$sc/verify.py" "$ev/device" | cmp - "$ev/device/cycles.tsv"
```

## 兼容性与待确认项

- 依赖：旧真机实验基线为合入 #143 前的 `61d3f467`，本次候选基线为 `3b90734`。libqmi 首次引入 SSC 定义时即同时提供 Control/Response（1.34），未证明需要提高 Meson 下限（保留 1.33.4），也未证明项目能在 1.33.4 构建；实测 1.36.0 / 1.38.0。
- 未验证：真实固件非零 0x11 **未证实**（真机 60/60 全 0）；不能推断固件已物理停采，也不能推广到其它固件；60 条里除 6 条进程内替换外，54 正常关闭只覆盖加速度/环境光/磁力计/旋转向量；gyro/接近未在本项真机矩阵；完整 ABI 与更低 GLib/libqmi 版本未证。
- 维护者确认边界（本人核对后再发）：
  1. 是否接受“缺失 TLV 视为成功、0 成功、非零返回 `ssc-client` 错误代码 2 且消息含数值”的语义；
  2. 错误域/错误码/消息格式与测试放置是否符合项目惯例；
  3. 是否只在 disable（消息 10）检查 0x11、不改其他请求；
  4. 描述长度与设备测试数字取舍；`Assisted-by`/`Signed-off-by`/是否附 `Tested-by` 由本人决定；
  5. 不在 PR 中写 `Fixes: #143`，不等同修复 #143 的 130 处理。
