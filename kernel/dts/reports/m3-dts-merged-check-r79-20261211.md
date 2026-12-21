# M3-DTS 内容级复核：已随 `qcom-arm64-for-7.5-2` 取件（r79，2026-12-11）

> 起因：2026-12-11 邮件分诊（`reports/mail-triage-20261211-d.md` §1 第 3 行）发现 Bjorn Andersson
> `2026-12-11T03:55:26Z` 的 `[GIT PULL] More Qualcomm Arm64 DeviceTree updates for v7.5`（tag `qcom-arm64-for-7.5-2`）
> 正文作者清单里含我方 3 个提交 —— 那封落在 r75/r78 两个分诊窗口的缝里，两份报告都没提。
> **pull 正文只是「我要交」，不是「已合入」**（`TASKS/UPSTREAM.md` 的合入判定三条限定：只认内容级 / linux-next / 维护者树），
> 故本轮做一次内容级复核。

## 0 结论

**三条都已进 Bjorn 的 `qcom-arm64-for-7.5-2`（内容级可见）⇒ M3-DTS 阶段 = `合入✅`（维护者树取件）。**
**连带影响（§4 已二次复核更正）：v13 照投 12-21** —— 我之前写的「整篇投作废」是错的：
已合入的是**板文件骨架**（无 `&iris`），v13 正是 `&iris { status = "okay"; }` 这 4 行；且上游该文件 blob
`73f4452f46120…` 与 v13 的 pre-image **逐字节相同** ⇒ 零 rebase 直接可投。

## 1 读数（可复跑）

```sh
curl -sS "https://git.kernel.org/pub/scm/linux/kernel/git/qcom/linux.git/log/?h=qcom-arm64-for-7.5-2" -o /tmp/qlog.html
grep -oE "<a href=[^>]+>[^<]*(Y700|non-secure|Legion)[^<]*</a>" /tmp/qlog.html
# tag 自身（annotated）：08ff53eb75183e728c8391409a4a8c9e53a9d283，peeled = 3992fe79694c1f69e85c1e23d2669824d0b2a9c5
git ls-remote --tags https://git.kernel.org/pub/scm/linux/kernel/git/qcom/linux.git 'qcom-arm64-for-7.5*'
```

| 提交 | id（在 `qcom-arm64-for-7.5-2` 历史里） |
|---|---|
| `arm64: dts: qcom: sm8750-lenovo-elden: add Lenovo Legion Y700 Gen4` | `ca0eb21c27772d08352fa34281a7991ab1aaa898` |
| `dt-bindings: arm: qcom: document the Lenovo Legion Y700 Gen4` | `65f5541efa94ef8b505a85d402576e8d0b1338a2` |
| `arm64: dts: qcom: sm8750: mark the ADSP fastrpc node as non-secure domain` | `6b032524be16fd2c869f767e1f52c847fec3278f` |

- 前两条 = **M3-DTS**（板级）；第三条 = **M10**（ADSP fastrpc，2026-12-05 已知 Applied，同一 id）。
- 取数口径：cgit `?h=<tag>` 列出的就是该 ref 的历史；三条都以 `<a href=.../commit/?h=qcom-arm64-for-7.5-2&amp;id=…>`
  形式出现在该页 ⇒ 属于该 ref 的祖先链（**不是**「patchwork 说 accepted」那类间接证据）。

## 2 对台账与计划的影响

1. `TASKS/UPSTREAM.md` **M3-DTS** 行：阶段 `等回复` → **`合入✅`**；下一动作 = 无（结项），原「12-21 投 v13」**作废**。
2. **12-21 的 v13 必须重新裁定**：若 v13 与已合入内容有实质 delta（例如后续又改过板 DTS），按 delta 单投；
   若无 delta，直接取消该窗口（`out/mail-20261209/CALENDAR.tsv` 同步）。
3. **不需要**再去 patchwork 找 commit_ref（那一路本来就对合入无判别力，见 §7 三条限定 ①）。

## 3 边界（未做）

- 未核 linux-next 是否已见（下一轮 `next-YYYYMMDD` 快照里 grep 三条 id 即可，属加强证据，不影响本次结论）。
- 未核 arm-soc 是否已把该 pull 合入 `soc/arm64-qcom`（pull 已发，合入是 arm-soc 侧动作）。
  按 §7 口径，**维护者树取件即可记 `合入✅`**；要写「已进 mainline」还需等 next/主线。

## 4 二次复核更正（同日，结论反转）

初判「v13 整篇投作废」**错**。复核读数：

| 项 | 读数 | 命令 |
|---|---|---|
| 上游 `sm8750-lenovo-elden.dts`（`h=qcom-arm64-for-7.5-2`） | 2749 B / 107 行；`grep -n 'iris\|gmu'` = **0 命中** | `curl …/plain/<path>?h=qcom-arm64-for-7.5-2` |
| 该文件 blob | `73f4452f4612026b547cd3d4318510d15c5c397f` | `git hash-object /tmp/elden-upstream.dts` |
| v13 的 pre-image（`BASELINE.tsv`） | `73f4452` | 同名文件 |
| v13 内容 | `&iris { status = "okay"; };` +4 行 | `patches/upstream/elden-dts-v13-20261209/v13-0001-*.patch` |

⇒ **pre-image 与上游现态逐字节一致 ⇒ v13 可直接投、无需 rebase；它不是重复投递**（上游树里 iris 仍 disabled）。
成因与一般教训已成 `PITFALLS #908`：`合入✅` 只证明「这一代提交进树」，不证明「后续要加的东西也进了」。
