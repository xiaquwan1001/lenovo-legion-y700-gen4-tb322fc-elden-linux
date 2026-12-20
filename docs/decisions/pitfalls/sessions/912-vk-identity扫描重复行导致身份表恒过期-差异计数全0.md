# #912 同一个镜像名出现在两个归档目录 ⇒ `vk-identity.py` 扫描出重复行，身份表恒「过期」且报「表独有 0 / 扫描独有 0」

## 症状

新增 `vk206` 后 `check-doctor` 报 `[FAIL] 内核身份表已过期`，但：

```
python3 scripts/vk-identity.py --check
→ 过期（行集合不一致）：表独有 0 行 / 扫描独有 0 行
python3 scripts/vk-identity.py --update
→ 新增 0 / 更新 0
```

`--update` 幂等、差异计数全 0，门却一直红。

## 根因

扫描面 = `out/` + `backup/out-history-*/`；`dtbo-dummy.img` 同时存在于两个归档目录 ⇒ 生成行里出现**同一条
`(no-payload) dtbo-dummy.img` 两次**。`fresh_compare()` 用 `set` 做双向差 ⇒「表独有/扫描独有」都是 0，
但前面还有 `sorted(a) == sorted(b)` 这一层 ⇒ 多重集不相等 ⇒ 判「过期」。

## 判据（怎么确认是这一类）

```
python3 - <<'EOF'
import importlib.util, collections
spec=...; m=...                     # 载入 scripts/vk-identity.py
a,b=m._fresh_pair(open('/tmp/ident-fresh.tsv').read(), m.inflight_images())
print(len(a),len(b), [k for k,v in collections.Counter(b).items() if v>1])
EOF
```

本次实测：`44 45`，重复项 = `(no-payload) dtbo-dummy.img`。

## 修法（2026-12-12 r86 已落地）

生成行后按**镜像 basename（第 2 列）去重、保留首次出现** —— 行的身份是镜像名，同名的第二行不是新事实。
**负例**（有判别力）：向表里注入一行假 `vk999` ⇒ `--check` rc=1 且点名该行；撤掉 ⇒ rc=0。

## 关联

同一次收口里的另一件事：手工新增 vk 需三处齐（`versions/vk-registry.tsv` 行、`out/boot-elden-vk<NNN>.manifest`
由 `build-boot.sh` 产出、`versions/kernel-src-archive.tsv` 登记源树不可核），缺一处就分别是
「registry 无号」「源树缺失」两条 FAIL。
