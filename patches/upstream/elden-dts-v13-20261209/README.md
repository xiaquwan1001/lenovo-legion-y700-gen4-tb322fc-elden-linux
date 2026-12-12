# elden 板 DTS v13（N3 iris + N5 gmu 口径）—— 投递件，计划投递日 **2026-12-21**

备料来源 = `patches/local/elden-dts-v13-20261209/`（第六十七轮）；门禁与频门读数 =
`reports/elden-dts-v13-send-r68-20261209.md`（第六十八轮，本轮**只备件、不实发、不 `--request`**）。
上一代 = `../elden-dts-v12-20261201`（pcie0 vdda fixup，未投）。

## 1. 件（共 1 枚，无 cover letter）

| 文件 | 内容 |
|---|---|
| `v13-0001-arm64-dts-qcom-sm8750-lenovo-elden-enable-iris-and-use-upstream-gmu.patch` | `&iris { status = "okay"; };`（+4 行）；GMU 走 `sm8750.dtsi` 上游形态 ⇒ 板级零 diff，只在 commit message 记一句 why |

- **Subject 版本号**：`[PATCH 1/1]`（2026-12-09 用户裁定）。内容首次公开，`v13` 只作本地代次/目录名；SEND.sh 从 patch 头动态取 Subject。
| `BASELINE.tsv` | pre-image 基线取证（`qcom@for-next`，pre-image blob `73f4452`） |
| `SEND.sh` | shim：`exec scripts/send-gate.sh send --series <本目录> "$@"`（无参 = dry-run，`--yes` = 真发；旧「照 `../SEND-TEMPLATE.sh` 的 `send <patch>` 形态」已由 send-gate.sh 取代） |
| `SENT.md` | 发信后回填（MID 留空） |

## 2. 基线

`ca0eb21c2777` = 上游 qcom `for-next` 的 `arm64: dts: qcom: sm8750-lenovo-elden: add Lenovo Legion
Y700 Gen4`（v10 `2/2` 的 applied 件，129 行骨架）。本地树 `/home/xuqianhui/elden-cache/src/geekidos-linux`
持有该对象；r67/r68 的门禁 worktree = `~/elden-cache/trees/active/elden-dts-v13-20261209` @ `ca0eb21c2777`。

- 门脚本默认基线 `fe6ff8d5d675c`（7.4-rc5）**没有**该板文件 ⇒ 五门必须显式 `--base ca0eb21c2777`。
- `send-preflight.sh` 的树推导只登记了 `mainline` / `drm-misc` 两个别名，`qcom@for-next` 无本地克隆映射
  ⇒ 预检必须显式 `--base ca0eb21c2777`（脚本会自行从 pristine 仓建 `send-preflight-apply-ca0eb21c2777`
  工作树）。**绝不许回落 mainline 基线**（板文件不存在 = 假红）。

## 3. 收件面（2026-12-09 用基线树根下的 get_maintainer.pl 现算，未手抄）

两条口径的原始输出存档：`logs/elden-dts-v13-r68-01-get-maintainer-patch.txt`（`--no-git-fallback
--no-rolestats <patch>`）与 `logs/elden-dts-v13-r68-02-get-maintainer-file.txt`（`-f <板文件>`，带角色标注）。
两者人名/列表完全一致（9 人/列表）。分工沿用 elden DTS 系列既有口径（v10-delta `SEND.sh`）：
维护者进 To，DT binding 维护者 + reviewer + 列表进 Cc。

```
To: andersson@kernel.org,konradybcio@kernel.org
Cc: robh@kernel.org,krzk+dt@kernel.org,conor+dt@kernel.org,devicetree@vger.kernel.org,linux-arm-msm@vger.kernel.org,linux-kernel@vger.kernel.org,abelvesa@kernel.org
```

`abelvesa@kernel.org` = MAINTAINERS `ARM/QUALCOMM SUPPORT` 的 R: 行（get_maintainer 以 reviewer 身份列出）。

## 4. 为什么只有 1 枚

1. **N3（iris）本身就只有 4 行**：上游 `sm8750.dtsi` 已有 `iris` 节点（`status = "disabled"`），
   板级只需 `okay`；固件名走驱动默认 `vpu35_p4.mbn`（dtsi 无 `firmware-name` 属性）⇒ 无 override 可写，
   也就没有第二枚。写法与 `sm8750-mtp.dts` 同口径。
2. **N5（gmu）是「零 diff」结论**：上游 dtsi 的 `gmu@3d6c000`（reg `0x03d6c000`/`0x32000`）就是
   `reports/n5-gmu-dt-20261205.md` 裁定的形态（任务口径 `0x6c000` = 相对 GPU 基址偏移 ⇔ 绝对 `0x3d6c000`），
   a6xx gmu 驱动的 mmio offset 由 GPU 基址推导 ⇒ 板文件不加任何 reg 覆盖即「用上游形态」，
   无代码可投，只在 commit message 记一句 why 防后人把 vendor 地址抄回板文件。
3. **不越权代办**：`ca0eb` 这代板文件还没启 `&gpu`/`&console` 等扩容子块；v13 不替后续代际铺路。
4. **不与 v12 并包**：v12-0001（pcie0 vdda fixup）只在新增 `pcie0` 节点那一代折入，两者改不同代际
   不同子块，混包只会让 reviewer 对不上代数。
5. 1 枚 ⇒ 无需 cover letter（无系列叙事、无 changelog 墙），与 `../elden-dts-v10-delta-20261205`
   的「cover + 1」不同形：那封 cover 是为了说明「已 applied 件的增量」，本件的基线关系写在 commit
   message 与 README 里即可。

## 5. 投递日（2026-12-21）五步 —— 本轮不执行

1. **门链（唯一入口）**：`bash scripts/send-gate.sh check --series patches/upstream/elden-dts-v13-20261209 --base ca0eb21c2777`
   ⇒ rc=0，receipt 落 `reports/artifacts/send-gate/<dir>-<ts>.txt`（**必须 < 24 h ⇒ 发信当天重跑**，r68 的 receipt 到 12-21 必然过期）；
   当日频门已内建（`check`/`send` 自带；要把频门按投递日算可加 `--date 2026-12-21`，间隔层仍用真实 now）。
2. `bash scripts/send-gate.sh request --series patches/upstream/elden-dts-v13-20261209` ⇒ 申请单呈用户
   ⇒ 用户 `bash scripts/send-gate.sh approve --series patches/upstream/elden-dts-v13-20261209 --by xuqianhui`
   ⇒ `bash scripts/send-gate.sh status --series …` 必须 `approved` 且指纹一致。
3. `bash scripts/send-gate.sh send --series patches/upstream/elden-dts-v13-20261209` 预演（**无 `--yes` = dry-run**）⇒ 再加 `--yes` 真发
   ⇒ `Result: 250` × 1；**真 MID 只认 `send` 的 stdout/`logs/sent-*.txt`**，不猜。
4. 频门台账：`send` 已自动 `record`；失败时 `bash scripts/send-gate.sh record --series patches/upstream/elden-dts-v13-20261209`
   （下次 `check` 的 G8 会回填）。旧入口 `send-preflight.sh` / `send-approval.sh` / `send-rate.py --check/--record`
   已由 `send-gate.sh` 取代，仅留 wrapper。
5. `python3 scripts/mailctl.py lore-search "<Subject 片段>"` 复核归档 ⇒ 回填本目录 `SENT.md`（MID/Result/
   patchwork/机器人回复）⇒ 报备 L0（`TASKS/UPSTREAM.md` §7 M3-DTS 行、`TASKS/NEXT.md` 指针）。
