# #848 判据正则太宽：`grep -qi audible` 命中备注里的 `AUDIBLE_RMS=200` ⇒ 把唯一的 audible 行改成 silent 仍判绿

> 发现：2026-12-05 第二十六轮 lane c 复核（造坏对照）。

## 现象

`scripts/.../gates/_common.sh` 的 C4 初版判据是：

```bash
grep -qi 'audible' "$tsv" && ok "矩阵含 audible 列/值" || fail "矩阵无 audible 读数"
```

造坏对照（父代理亲跑）把 ATL 音频矩阵里**唯一**的 `audio=audible` 行改成 `silent`
（`perl -i -pe 's/\taudible\t/\tsilent\t/'`），门 **仍然 rc=0**。

根因：同一行的 `audio_note` 列写着 `thresholds=AUDIBLE_RMS=200,NONSILENT_RATIO=0.02`，
`grep -i` 大小写不敏感 ⇒ `AUDIBLE_RMS` 命中了 `audible`。**被判对象（audio 列）与备注里的常量名同形**，
判据宽度直接吃掉被判对象。

## 判据（现在）

按**列名定位 + 字面值比较**，并且要求同一行 `attribution=ran_ok`：

```bash
aud=$(awk -F'\t' 'NR==1{for(i=1;i<=NF;i++) if($i=="audio") c=i; next} c && $c=="audible"{n++} END{print n+0}' "$tsv")
aud_ok=$(awk -F'\t' 'NR==1{for(i=1;i<=NF;i++){if($i=="audio")c=i; if($i=="attribution")a=i} next} c && $c=="audible" && a && $a=="ran_ok"{n++} END{print n+0}' "$tsv")
```

造坏 → `FAIL: C4 无任何 audio 列 = audible 的行（备注里的 AUDIBLE_RMS 不算）` rc=1；恢复 → rc=0。

## 教训（可直接复用的三条）

- **造坏对照必须改「被判对象本身」**，而不是改它的邻居；改完还要确认读数真的变了
  （本例第一次的 `sed 's/\taudible\t/.../'` 其实生效了，但 grep 仍命中备注 ⇒ 假「没生效」）。
- **大小写不敏感 `-i` 只用于「人写的品牌/路径串」**（PITFALLS #840 那种场景）；
  对「枚举值/状态字」一律用**精确匹配 + 列定位**。
- 表格式产物（TSV）的判据一律 `awk -F'\t'` 按表头列名取值，别用 `grep` 全文扫。
