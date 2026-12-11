# #908 「台账阶段 = 合入✅」不等于「这个系列没有待投内容」：板文件已进树，但功能节点仍是 disabled

## 结论

2026-12-11 r79：M3-DTS 内容级复核确认板 DTS + binding 已进 Bjorn `qcom-arm64-for-7.5-2`，
我据此在台账写「12-21 的 elden-dts v13 整篇投作废」。**这个推断是错的**：

- 已合入的 `ca0eb21c2777` 是**板文件骨架**（107 行：model/compatible/chassis/clocks/wl2868c/`gpi_dma2`/`qupv3_2`/`i2c10`…），
  里面**没有 `&iris` 节点**（`grep -n 'iris\|gmu' 文件` = 0 命中）。
- v13 件干的正是这事：`&iris { status = "okay"; };`（+4 行，pre-image `73f4452f46120…`）。
- 而且 `git hash-object` 现算 for-7.5-2 里的板文件 = `73f4452f4612026b547cd3d4318510d15c5c397f`
  **与 v13 的 pre-image 逐字节相同** ⇒ v13 不但不该取消，还**零 rebase 直接可投**。

## 判据（可复跑）

```sh
# 1) 取维护者树里的目标文件并算 blob
curl -sS "https://git.kernel.org/pub/scm/linux/kernel/git/qcom/linux.git/plain/<path>?h=<tag>" -o /tmp/up.file
git hash-object /tmp/up.file          # ⇒ 与投递件 BASELINE 的 pre-image 比
# 2) 投递件改的东西在不在那个文件里
grep -n '<要加的节点/属性>' /tmp/up.file   # 0 命中 ⇒ delta 仍待投
```

**判别法**：`合入✅` 只回答「**这一代**提交进树了没」，回答不了「我下一步还想加的东西进了没」。
两者必须分开取证：前者看维护者树/next 历史，后者看**上游客体内容 vs 投递件 pre-image/目标状态**。

## 为什么会错（成因）

- **成因 1**：邮件里 Bjorn 的 pull 正文作者清单列的是**提交**（板 DTS / binding / ADSP），我把它当成了「这个板在这个 tag 上已经完成」。
- **成因 2**：台账阶段词表里 `合入✅` 是**终结态**（「合入判定」三条限定都只讲怎么证明合入），于是很自然地把「还有后续投递」写成自相矛盾的句子，
   再顺理成章地「取消窗口」——**阶段升格会诱导删待办**，这是词表本身的风险面。
- **成因 3**：没做第 2 步（比内容）就下了结论；同轮我在别处刚写过「不能只看 rc / 不能只看阶段」，这里自己没照做。

## 后果与处置（2026-12-11 当场改回）

- `TASKS/UPSTREAM.md` M3-DTS 行改回「v13 照投 12-21」，并写明 pre-image 已核对一致（零 rebase）。
- `out/mail-20261209/CALENDAR.tsv` 的 r79 注释更正（原「整篇投作废」删掉）。
- 报告 `reports/m3-dts-merged-check-r79-20261211.md` 加「二次复核更正」节；`reports/round-79-summary-20261211.md`、`INDEX.md` §0 同步。

## 指针

`reports/m3-dts-merged-check-r79-20261211.md` §4、`patches/upstream/elden-dts-v13-20261209/{BASELINE.tsv,v13-0001-*.patch}`、
`reports/elden-dts-v13-send-r68-20261209.md`（五门读数）。
