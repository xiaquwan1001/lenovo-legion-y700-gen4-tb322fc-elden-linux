# elden 板 DTS v13 备料（第六十七轮 lane c，2026-12-09）

> 输入件：`patches/upstream/elden-dts-v12-20261201/`（README+GATES+唯一 patch，未投递）、
> `TASKS/UPSTREAM.md` N3/N5 行、`reports/n5-gmu-dt-20261205.md`、门脚本
> `scripts/gate-upstream-dtbs.sh`、风格门 `scripts/msg-style-check.py` + upstream-kernel-style SKILL。

## 0. 开工落盘（读了哪些件 + 打算怎么做）

- 读：v12 目录三件（结论：v12-0001 是板文件未来 pcie 那代的 fixup 载体，未投）、
  UPSTREAM.md N3/N5、n5 取证报告、门脚本头部、风格 SKILL。
- 打算：在 `patches/local/elden-dts-v13-20261209/` 生成 1–2 枚补丁（&iris okay + gmu 改上游形态），
  门脚本一键跑五门 + 阴性对照，报告落本文件。
- 基线待确认：门脚本默认 fe6ff8d5d675c（7.4-rc5）；板文件在 qcom for-next（ca0eb21c2777），
  若默认基线无板文件则需 --base 指到含板文件的提交（下节确认）。
