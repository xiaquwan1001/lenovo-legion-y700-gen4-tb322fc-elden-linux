# T83 A 类换装候选件（reports/artifacts/t83）

本目录只放 **T83「零成本减负 3 件」里需要上游件的两件** 的原始下载件 + sha 清单，用于
`scripts/firmware-swap-a-class.sh` 的 `--check/--apply`（脚本件表里的 sha/size 必须与本目录逐字一致）。
第三件（`skl_hda_dsp_generic-tplg.bin`）**没有上游件**，所以这里不放任何字节，只放来源结论。

- 取回时间：2026-12-01（UTC+8 晚间）
- 取回方式：默认代理，逐条 `timeout -k 5 <N> curl -sSfL <url>`；单文件，未克隆整仓
- 上游源：`https://git.kernel.org/pub/scm/linux/kernel/git/firmware/linux-firmware.git/plain/<path>`
  （GitHub `kernel-firmware/linux-firmware` 的 `raw.githubusercontent.com` 两个分支 `main`/`master` 均 404，
   本条通道不可用作第二来源 —— 见主报告 §2.1 的「[未证] 第二来源」）

| 文件 | 上游路径 | HTTP | size (B) | sha256 |
|---|---|---|---|---|
| `vpu35_p4_s7.mbn` | `qcom/vpu/vpu35_p4_s7.mbn` | 200 | 2409160 | `26c92bd0e62a131e487431cf63a1b50fee83d8f7094f04df4dfbc523881ce0fc` |
| `gen80000_zap.mbn` | `qcom/sm8750/gen80000_zap.mbn` | 200 | 12088 | `0e3ae03f7dd3170621e7b231802639535410bbc2a1c3ba0829c15ab4cf3996cf` |

设备侧对应件（只读取出，见主报告 §3）：

| 设备路径（`/lib/firmware/`） | size (B) | sha256 | 上游同名件 |
|---|---|---|---|
| `qcom/vpu/vpu35_p4.mbn` | 2392776 | `9f6352d526f39bc3f25b6d670ba9f4a18ebd9dea57e043683b70a301e22ee6c7` | 无裸名文件；`WHENCE` 里 `Link: qcom/vpu/vpu35_p4.mbn -> vpu35_p4_s7.mbn` |
| `qcom/sm8750/gen80000_zap.mbn` | 12088 | `8cf4191428da972095df365f1d3b171f45bbed806d6c0f3310cfc4dee00e04ae` | `qcom/sm8750/gen80000_zap.mbn`（同路径，不同 build） |
| `skl_hda_dsp_generic-tplg.bin` | 67152 | `9db7ccea4edb16bebff53ea4c99d953ec862db951fb6f2ec90c3e81ee6083bab` | 无（上游 `plain/skl_hda_dsp_generic-tplg.bin` = 404） |

其它：
- `SHA256SUMS.txt` — 本目录两件的 sha256（`sha256sum -c` 可复核）
- `vpu35_p4_s7.mbn` 与 `gen80000_zap.mbn` 是 **改造候选件（不是已部署件）**，共 2.4 MB；
  `.gitignore` 的 `reports/artifacts/**` 块只放行 md/txt/tsv/json/sha256，因此两个 `.mbn` **不入库**，需要时按本文件 URL 重取。
- 这两个件都是 **QC 用 SecTools test key 签的**（`General Use Test Key ... (for testing only)`），
  而设备现件是 **Lenovo/Elden attestation 链**签的 —— TZ/PAS 是否接受上游件 = `[未证]`，见主报告 §3.2/§4。
