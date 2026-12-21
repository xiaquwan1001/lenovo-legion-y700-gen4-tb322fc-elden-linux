
## 投递实账（2026-11-17 13:20 CST，`git send-email`，USTC 通道）

- 结果：**1 封全部 `Result: 250`**；lore 复核（`scripts/lore-fetch-raw.py` 按 MID 取 raw）：linux-arm-msm、dri-devel **全部命中**。
- 收件人（11 个）：`abhinav.kumar@linux.dev`, `dmitry.baryshkov@oss.qualcomm.com`, `dri-devel@lists.freedesktop.org`, `freedreno@lists.freedesktop.org`, `jesszhan0024@gmail.com`, `linux-arm-msm@vger.kernel.org`, `linux-kernel@vger.kernel.org`, `lumag@kernel.org`, `marijn.suijten@somainline.org`, `robin.clark@oss.qualcomm.com`, `sean@poorly.run`
- Message-ID：
  - `<20261117052046.32092-1-xiaqinghuan@mail.ustc.edu.cn>` ← [PATCH v2] drm/msm/dpu: reject undersized gamma LUT blobs
- 发送日志：`logs/sent-20261117-132046.txt`

## 2026-11-29 08:39 CST ping（用户裁决「先补 ping，不行再重做」）

- 回复原 v2 线程，提醒仍适用于 master 7.4-rc4（现查 `_dpu_crtc_get_gc_lut()` 仍无 blob 长度校验）。
- MID：`179591275120.1950387.17579495841689048012@mail.ustc.edu.cn`
- lore 复核：`/all/<MID>/t.mbox.gz` → **200 / 5628 B**
- 收件人：To linux-arm-msm + dri-devel + freedreno；Cc Abhinav/Dmitry(x2)/Jessica/Marijn/Rob/Sean/lkml
- 若 ping 后无回应 ⇒ 作废重做（rebase 到 7.4-rc4 + 重跑门禁）。
