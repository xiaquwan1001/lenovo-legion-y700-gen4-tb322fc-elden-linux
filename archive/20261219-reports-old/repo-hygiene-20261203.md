# 仓库卫生三件（reports 索引 / PITFALLS 死链 / T70 备料件入仓）— 2026-12-03

范围：三件**零风险**仓库卫生修复，各自带「改前/改后读数 + 判据命令 + 原始输出摘录」。
本文件由 worker 落盘；三件均**未**碰设备、**未** commit/push、**未**外发。

| # | 件 | 改前 | 改后 | 判据 |
|---|---|---|---|---|
| ① | `reports/README.md` 索引补齐 | 1113 篇入索引 / **5 篇未入** | 1118 篇入索引 / **0 篇未入** | 反查 + `--check` rc=0 |
| ② | `PITFALLS/README.md` URL 编码死链 | 384 条文档链接 / **1 死** | 384 条 / **0 死** | 逐条存在性检查 rc=0 |
| ③ | T70 备料件入仓 | 只在 cache 克隆（单点） | `patches-userland/mesa-a830-20261203/` | sha 相同 + `git apply --check` rc=0 + 产物字节命中 1 |

---

## ① reports/README.md 索引补齐（只经生成器）

### 做了什么

`reports/README.md` 头写明「机器生成，勿手改」，生成器 = `scripts/reports-index.py`
（`--check` 只比对；`--stdout` 只打屏）。**全程只跑生成器，未手改生成物**：

```sh
python3 scripts/reports-index.py          # 写出 reports/README.md（1118 篇 / 300 组）
python3 scripts/reports-index.py --check  # 只比对
```

> 注：该脚本没有 `--help`（参数只有 `--check` / `--stdout`，其余任何参数都走「写」分支）——
> 直接跑 `--help` 会**真的重写一次** `reports/README.md`。本次即由此触发首次生成，结果一致（幂等）。

### 判据命令（反查基名）

```sh
# 改前（用 HEAD 版对比：git show HEAD:reports/README.md > /tmp/readme-head.md）
python3 - "reports/README.md" <<'EOF'
import os, sys
txt = open(sys.argv[1], encoding='utf-8').read()
miss = [n for n in sorted(os.listdir('reports'))
        if n.endswith('.md') and n != 'README.md' and n not in txt]
print('未入索引 =', len(miss))
for n in miss: print('  -', n)
EOF
```

### 原始输出摘录

```
=== before (HEAD:reports/README.md) ===
未入索引 = 5
  - t101-payload-kconfig-gate-20261203.md
  - t67-lts72-device-20261203.md
  - t80-atspi-pilot-20261203.md
  - t82-sound-iommu-analysis-20261203.md
  - t86-nt36536-v3-20261203.md
=== after (working tree) ===
未入索引 = 0
```

```
$ python3 scripts/reports-index.py --check
reports/README.md 是最新的（1118 篇）
rc=0
```

生成物 diff：`reports/README.md | 65 ++++----`（+41/−24）。
`+` 是 5 篇新件 + 组表计数/「最近一篇」随动；`−` 是 `t82`/`t86` 两个分组块被整体重排（组按篇数+名字排序，
新件改变了组内排序与「最近一篇」指针），非内容丢失 —— 已由上面的反查 = 0 与 `--check` 一致双重确认。

---

## ② PITFALLS/README.md 唯一一条 URL 编码死链

### 事实

README 第 432 行（`#800 device-ctl ssh` 条目）链接目标是 `sessions/632-device-ctl%20ssh不转发stdin-cat写空文件.md`，
真实文件名是**字面空格**：

```sh
$ ls PITFALLS/sessions | grep 632
632-device-ctl ssh不转发stdin-cat写空文件.md
```

`%20` 是 URL 编码，按路径存在性检查（以及任何不做 URL 解码的渲染器）都是死链。
改法 = 换成真实文件名，并按 CommonMark「目标含空格须用 `<>` 包」的写法：

```diff
- ...[632-device-ctl ssh不转发stdin-cat写空文件.md](sessions/632-device-ctl%20ssh不转发stdin-cat写空文件.md) <!-- created=2026-11-30, last=2026-11-30 -->
+ ...[632-device-ctl ssh不转发stdin-cat写空文件.md](<sessions/632-device-ctl ssh不转发stdin-cat写空文件.md>) <!-- created=2026-11-30, last=2026-11-30 -->
```

只改这 1 条链接，其余 435 行条目**零改动**（`git diff PITFALLS/README.md` 只有上述 1 行）。

### 判据命令（反引号/括号链接逐条存在性检查）

```sh
cat > /tmp/ptr-linkcheck.py <<'EOF'
#!/usr/bin/env python3
"""PITFALLS/README.md 文档链接存在性检查（逐条）：
  (a) 所有 markdown 链接目标 ](dest)（跳过 http/https/mailto/#锚点），dest 去掉 <> 与 #锚点；
  (b) 反引号里指向文档的路径（含 '/' 且以 .md 结尾，且不含空白/通配符/引号 —— 排除命令与 glob）。
解析顺序：相对 README 所在目录 → 相对仓库根。rc=1 表示有死链。"""
import os, re, sys
REPO = os.getcwd()
README = sys.argv[1] if len(sys.argv) > 1 else "PITFALLS/README.md"
BASE = os.path.dirname(README) or "."
txt = open(README, encoding="utf-8").read()
targets = []
for m in re.finditer(r"\]\(([^)]*)\)", txt):
    d = m.group(1).strip()
    if d.startswith("<") and d.endswith(">"):
        d = d[1:-1]
    if d.startswith(("http://", "https://", "mailto:", "#")):
        continue
    targets.append(("mdlink", d.split("#")[0]))
for m in re.finditer(r"`([^`\n]+)`", txt):
    s = m.group(1).strip()
    if "/" in s and s.endswith(".md") and not re.search(r"[\s*?<>\"'=|~]", s):
        targets.append(("backtick", s))
seen, dead, n = set(), [], 0
for kind, t in targets:
    if not t or (kind, t) in seen:
        continue
    seen.add((kind, t)); n += 1
    if not (os.path.exists(os.path.join(BASE, t)) or os.path.exists(os.path.join(REPO, t))):
        dead.append((kind, t))
print("检查 %d 条文档链接，死链 %d 条" % (n, len(dead)))
for k, d in sorted(dead):
    print("  DEAD [%s] %s" % (k, d))
sys.exit(1 if dead else 0)
EOF
python3 /tmp/ptr-linkcheck.py            # 期望 rc=0
```

### 原始输出摘录

```
# 改前（工作树未改时）
检查 384 条文档链接，死链 1 条
  DEAD [mdlink] sessions/632-device-ctl%20ssh不转发stdin-cat写空文件.md
rc=1

# 改后
检查 384 条文档链接，死链 0 条
rc=0
```

（口径说明：更宽的检查器会把 30+ 条**代码片段/通配符**当路径误报 —— 例如
`grep -rn -iE "unlock|…" ~/y700-elden/*.md`、`sessions/*.md`、`build/m3v2-7.3rc7` ——
那类不是文档链接。上面的 (b) 规则已把它们排除，只留字面 `.md` 路径。）

---

## ③ T70 备料件入仓：`patches-userland/mesa-a830-20261203/`

### 动机

Mesa A830v1 chip-id 回移件此前**只存在于宿主 cache 克隆**：

```
~/elden-cache/src/Y700-elden-linux/mesa-26.1.6/a830-chip-id.patch   (512 B)
~/elden-cache/src/Y700-elden-linux/mesa-26.1.6/src/freedreno/common/freedreno_devices.py  （只有这一个文件的残树）
```

2026-12-03 该 clone 整目录消失过一次（已重 clone）⇒ 单点件必须进仓。

### 落盘内容

- `a830-chip-id.patch`（原件逐字节复制）
- `README.md`（来源路径 / 一句话内容 / 上游 26.3.1 已含 / 判据命令 / `dpkg-divert` + `apt-mark hold` 回滚口径）

### 判据命令与原始输出

**(a) 仓内件与 cache 件 sha256 相同**

```sh
$ sha256sum patches-userland/mesa-a830-20261203/a830-chip-id.patch \
            ~/elden-cache/src/Y700-elden-linux/mesa-26.1.6/a830-chip-id.patch
b5a2ae8b863e3d5cd18a24e725812c6e24ab1b99b69cba0f56508dc27cb79736  patches-userland/mesa-a830-20261203/a830-chip-id.patch
b5a2ae8b863e3d5cd18a24e725812c6e24ab1b99b69cba0f56508dc27cb79736  /home/xuqianhui/elden-cache/src/Y700-elden-linux/mesa-26.1.6/a830-chip-id.patch
```

**(b) `git apply --check` 落到 26.1.6 源**

26.1.6 源码树**不在仓内**（在 `build/mesa-a830-26.1.6/mesa-26.1.6/`，且**已被打过同一补丁** ⇒ 直接对它 `--check` 会报 "does not apply"）。
因此用构建期留下的 pristine orig tarball 只取一个文件做对照 —— 这不是绕过，而是唯一能证明「补丁对着**未打补丁**的 26.1.6」的方法：

```sh
$ mkdir -p /tmp/mesa-orig && cd /tmp/mesa-orig
$ tar -xf /home/xuqianhui/y700-elden/build/mesa-a830-26.1.6/mesa_26.1.6.orig.tar.xz \
          mesa-26.1.6/src/freedreno/common/freedreno_devices.py
$ grep -n '0xffff440500\|0x44050001' mesa-26.1.6/src/freedreno/common/freedreno_devices.py
1384:        GPUId(chip_id=0xffff44050000, name="Adreno (TM) 830"),
1385:        GPUId(chip_id=0x44050001, name="Adreno (TM) 830"), # KGSL     ← pristine：无 830v1

$ cd /tmp/mesa-orig/mesa-26.1.6
$ git apply --check -p1 /home/xuqianhui/y700-elden/patches-userland/mesa-a830-20261203/a830-chip-id.patch
rc=0
```

源已清理时的现取命令（2026-12-03 实测两个 URL 均 HTTP 200；已写进该目录 README）：

```sh
curl -LO https://deb.debian.org/debian/pool/main/m/mesa/mesa_26.1.6.orig.tar.xz
curl -LO https://deb.debian.org/debian/pool/main/m/mesa/mesa_26.1.6-1~bpo13+1.debian.tar.xz
```

**(c) 产物判据：libgallium 里 `0x0000ffff44050001` 出现**

```sh
$ python3 -c "d=open('out/mesa-a830-26.1.6/libgallium-26.1.6.so','rb').read(); print(d.count(bytes.fromhex('01000544ffff0000')))"
1
$ strings -a out/mesa-a830-26.1.6/libgallium-26.1.6.so | grep -c '830v1'
1
```

一件必须写清的形态事实（原判据写法会恒假阴性）：该表被生成成 **C 结构体**再编进二进制 ——
`build/mesa-a830-26.1.6/build-patched/src/freedreno/common/freedreno_devices.h:117`
= `{ {0, 0xffff44050001}, "Adreno (TM) 830v1", &__info28 }` ⇒ 二进制里**没有** `0x0000ffff44050001` /
`0xffff44050001` 的 ASCII 形态（两者 grep -c 均为 0），只有 8 字节小端数值 `01 00 05 44 ff ff 00 00`（命中 1 次）。
所以判据按数值字节计数（+ `830v1` 表项字符串作旁证），已写进目录 README。

上游状态（本件只是回移，不需要上游 MR）：26.3.1-1 已含该行
（`reports/artifacts/mesa-a830-chipid-20261129/fd-26.3.1-1.py:1549`），26.2.7 与在机 26.1.6 均无。

---

## 改动文件清单

| 文件 | 性质 |
|---|---|
| `reports/README.md` | 生成器产物（`scripts/reports-index.py`） |
| `PITFALLS/README.md` | 仅第 432 行 1 条链接 |
| `patches-userland/mesa-a830-20261203/a830-chip-id.patch` | 新件（cache 原件逐字节） |
| `patches-userland/mesa-a830-20261203/README.md` | 新件 |
| `archive/20261219-reports-old/repo-hygiene-20261203.md` | 本文件 |

未改：生成器源码、其它 PITFALLS 条目、任何内核补丁、设备侧任何东西；无 commit/push、无外发。

## 边界

- ② 的检查器只覆盖 `PITFALLS/README.md` 一个文件；其它角度 `README.md` 的同型死链未查（不在本派工单内）。
- ③ 未重编、未上机；产物读数取自 2026-11-29/30 的既存 `out/mesa-a830-26.1.6/`（`out/` 不入仓，长期靠本目录 README 复现）。
- ① 的读数在**后续落盘后**继续变大：交付时最终实测 = **1120 篇 / 0 未入 / `--check` rc=0**
  （1118 = 只含本任务 5 篇时；1119 = 加入本文件后；1120 = 父代理并发落的 `archive/20261219-reports-old/t101-dsc-device-20261203.md` 再生成一次）。
- **已知门状态**：本文件自己就是 `scripts/reports-orphan-check.py --check`（check-doctor §33）的**唯一孤儿**
  （交付前基线 rc=0 / 落盘后 rc=1）。**收尾待办：指针由父代理在 `TASKS/NEXT.md` 挂，勿自行加**
  （worker 写面不含角度层文件；父代理挂完重跑 §33 应回 FAIL=0，且提交前需再跑一次 `reports-index.py`，
  因为父代理同时新落了 `archive/20261219-reports-old/t101-dsc-device-20261203.md`）。
