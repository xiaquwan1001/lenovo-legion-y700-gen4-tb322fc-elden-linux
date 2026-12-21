# GATES —— elden-dts-v13-20261209

门禁**读数正文** = `reports/elden-dts-v13-send-r68-20261209.md`（§3 五门、§4 阴性对照）。
本文件只放 `scripts/gate-upstream-dtbs.sh` **G5 要用的可判记录**（形如 `<32 位 md5>  <路径>.dtb`；
只有这种形态会被 G5 取来对照，写成 `abcd…` 的截断值在多值时不作判据）。

## G5 记录（带本补丁的 elden DTB）

```
130efddd1d910c56e2df4f44437df36b  arch/arm64/boot/dts/qcom/sm8750-lenovo-elden.dtb
```

- 出处 = 第六十七轮（2026-12-09 11:0x）同基线 `ca0eb21c2777` + 同一 obj 缓存编出的产物，
  当时 G5 记 SKIP（备料目录无可判记录），值抄自 `reports/elden-dts-v13-prep-r67-20261209.md` §3 与其 obj 产物
  （`md5sum ~/elden-cache/trees/gate-dtbs/elden-dts-v13-20261209-obj/arch/arm64/boot/dts/qcom/sm8750-lenovo-elden.dtb`）。
- 所以本行对 r68 而言是**独立前代测量**：r68 复算必须命中同一值，否则说明 DTB 产物发生回归。

## 对照值（不参与 G5 判定：本行不带 `.dtb` 文件名形态）

第六十七轮另测了**无补丁基线**产物 = `20b128d6bb0d0c4629e7739d1cc39ac5`（同 obj、同基线、不打补丁）。
两者差异 = 本补丁引入的 `&iris { status = "okay"; }` 一处；G4 的「基线差分」判据用它做对照。
