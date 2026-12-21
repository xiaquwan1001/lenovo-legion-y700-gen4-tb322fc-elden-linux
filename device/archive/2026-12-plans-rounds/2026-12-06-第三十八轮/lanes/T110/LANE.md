# lane T110 —— droidloom `#106` 回帖备料（R38）

**目标**：为上游 `denialwm/droidloom` 的 `#106`（open）出一份可直贴的回帖稿 + 投递说明。**本轮零外发**。

**边界（只写这些）**
- `out/mail-20261206-droidloom106/comment-106.md`（5 330 B）
- `out/mail-20261206-droidloom106/README.md`
- `reports/droidloom-t110-106-reply-r38-20261206.md`
- `.pi/plans/2026-12-06-第三十八轮/lanes/T110/LANE.md`（本文件）

**不做**：`gh issue comment` / push / MR；不改 `TASKS/**`、`scripts/`；不 `git add|commit`；不碰设备。

**做法与读数**
1. `gh api` 只读现查（串行）：`#106` = open / 0 label / **1 条评论**（= 我方 `xiaquwan1001` id `7457230175`，2026-12-06T12:15:50Z；维护者未回）。
   查重 `state=all` 标题含 `debian|package` ⇒ 唯一 open 的发行版项就是 `#106` ⇒ **回帖，不新开**。
2. 稿按五点写：来意（愿开 MR）/ 三包拆分理由与依赖 / 构建命令 / 不含 `droidloom-cell.desktop` / 问落点与是否接受 MR；
   每条论断带 `file:` 指针（12 处，均已现查，映射表见报告 §3）；末行 AI 披露。
3. **本轮订正一处旧错**：上一版评论写「`Depends` 覆盖九件程序的 `readelf -d` NEEDED」；本轮 `aarch64-linux-gnu-readelf -d`
   实测 NEEDED 只有 6 个库（libc/libgbm/libgcc_s/libpipewire/libwayland-server/libxkbcommon），其余为运行期 dlopen / 工具链依赖 ⇒ 稿已分开陈述。

**门禁**：`bash .pi/plans/2026-12-06-第三十八轮/gate.sh T110` ⇒ `rc=0`（长度/要点词/AI 披露/`file:line`/无过度承诺/`#106` 仍 open/边界写入）。

**待裁定（交 L0）**
1. 是否发第二条：`#106` 唯一评论是我方那条且维护者 0 回复；不带 MR 的第二条易被判重复 ⇒ 建议「开 MR 用本稿当描述」或继续等。
2. MR 落点（主仓 `packaging/debian/` vs 独立仓）——稿把选择交给维护者，若 L0 先定可删对应提问。
