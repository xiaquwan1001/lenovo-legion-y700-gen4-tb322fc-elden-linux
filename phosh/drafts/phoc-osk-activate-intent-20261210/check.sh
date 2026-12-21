#!/bin/sh
# check.sh — 本目录机器门（只读本地文件，零网络、零外发）。
# 判据来源：任务口径（两文件存在/行数达标/无产品名/无 TODO 未填/A B C 三行齐全）
#         + 技能 `software-development/upstream-kernel-style` 的硬线（空话词、表格、四级标题、非英文正文）。
# 复用 `scripts/msg-style-check.py` 的词表（PRODUCT_NAMES / RED_PHRASES），不复制一份副本。
# 退出码：0 = 全绿；1 = 有判红项。
set -u
cd "$(dirname "$0")" || exit 2

HERE=$(pwd)
REPO=$(cd "$HERE/../../.." && pwd)
GATE="$REPO/scripts/msg-style-check.py"
README="$HERE/README.md"
PROPOSAL="$HERE/proposal.md"

n=0
fail=0
chk() { # chk <描述> <命令...>
  n=$((n + 1))
  desc=$1
  shift
  if "$@" >/tmp/check.$$ 2>&1; then
    printf '[%02d] PASS  %s\n' "$n" "$desc"
  else
    printf '[%02d] FAIL  %s\n' "$n" "$desc"
    sed 's/^/         /' /tmp/check.$$ | head -8
    fail=$((fail + 1))
  fi
  rm -f /tmp/check.$$
}

# ---------------------------------------------------------------- ① 两文件存在且行数达标
exists() { test -s "$README" && test -s "$PROPOSAL"; }
chk "README.md 与 proposal.md 都存在且非空" exists

readme_lines() { test "$(wc -l <"$README")" -le 40 && test "$(wc -l <"$README")" -ge 10; }
chk "README.md 行数 10..40（现 $(wc -l <"$README") 行）" readme_lines

prop_lines() { test "$(wc -l <"$PROPOSAL")" -ge 20; }
chk "proposal.md 行数 >= 20（现 $(wc -l <"$PROPOSAL") 行）" prop_lines

# ④ issue / MR 正文各自的长度硬线（≤25 / ≤30，标记行不计）
sections() {
  python3 - "$PROPOSAL" <<'PY'
import sys
lines = open(sys.argv[1]).read().splitlines()
def body(tag):
    b = [i for i, l in enumerate(lines) if l.strip() == '<!-- %s:begin -->' % tag]
    e = [i for i, l in enumerate(lines) if l.strip() == '<!-- %s:end -->' % tag]
    assert b and e and b[0] < e[0], 'missing %s markers' % tag
    return lines[b[0] + 1:e[0]]
iss, mr = body('issue'), body('mr')
print('issue body %d lines (<=25), mr body %d lines (<=30)' % (len(iss), len(mr)))
assert len(iss) <= 25 and len(mr) <= 30
assert iss and mr
PY
}
chk "issue 正文 <=25 行 且 MR 正文 <=30 行" sections

# ---------------------------------------------------------------- ② 无机型/产品名
# 词表 = scripts/msg-style-check.py 的 PRODUCT_NAMES（复用，不抄），外加本机任务要求的 Legion。
product_gate() {
  python3 - "$PROPOSAL" "$GATE" <<'PY'
import importlib.util, re, sys
path, gate = sys.argv[1], sys.argv[2]
names = []
spec = importlib.util.spec_from_file_location('msgstyle', gate)
if spec:
    m = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(m)
    names = list(m.PRODUCT_NAMES)
names += [w for w in ('Legion', 'legion') if w not in names]
text = open(path).read()
hits = [w for w in names if re.search(r'\b%s\b' % re.escape(w), text, re.I)]
if hits:
    print('product names found: %s' % ', '.join(sorted(set(hits))))
    sys.exit(1)
print('词表 %d 项，proposal.md 零命中' % len(names))
PY
}
chk "proposal.md 无产品/机型/平台名（词表复用 msg-style-check）" product_gate

# 无 AI 披露行（草案阶段不加，披露在发信环节）
no_ai() { ! grep -niE 'assisted-by|disclosure|low-iq|language model|\bLLM\b|coding agent' "$PROPOSAL"; }
chk "proposal.md 无 AI 披露/元信息行" no_ai

# ---------------------------------------------------------------- ③ 无未填占位
no_todo() {
  python3 - "$README" "$PROPOSAL" <<'PY'
import re, sys
bad = []
for p in sys.argv[1:]:
    text = re.sub(r'`[^`]*`', '', open(p).read())   # 反引号里是引用上游原文，不算未填占位
    for i, line in enumerate(text.splitlines(), 1):
        if re.search(r'\bTODO\b|\bXXX\b|\bFIXME\b', line):
            bad.append('%s:%d: %s' % (p, i, line.strip()[:70]))
print('\n'.join(bad))
sys.exit(1 if bad else 0)
PY
}
chk "无未填 TODO/XXX/FIXME（反引号引用除外）" no_todo

# ---------------------------------------------------------------- ④ 对比表 A/B/C 齐全
table_rows() {
  got=$(grep -cE '^\| \*\*[ABC]\*\*' "$README")
  echo "表格行 = $got（应 3）"
  test "$got" -eq 3
  # 每行必须带「上游接不接得住」与「我们要改哪一层」两列的内容：列数 = 6
  awk -F'|' '/^\| \*\*[ABC]\*\*/ { if (NF < 8) { print "列数不足: " $0; exit 1 } }' "$README"
}
chk "README 方案对比表 A/B/C 三行齐全且各 6 列" table_rows

# ---------------------------------------------------------------- 风格硬线（复用判红词表）
style_words() {
  python3 - "$PROPOSAL" "$GATE" <<'PY'
import importlib.util, re, sys
path, gate = sys.argv[1], sys.argv[2]
spec = importlib.util.spec_from_file_location('msgstyle', gate)
m = importlib.util.module_from_spec(spec)
spec.loader.exec_module(m)
lines = open(path).read().splitlines()
def body(tag):
    b = [i for i, l in enumerate(lines) if l.strip() == '<!-- %s:begin -->' % tag][0]
    e = [i for i, l in enumerate(lines) if l.strip() == '<!-- %s:end -->' % tag][0]
    return '\n'.join(lines[b + 1:e])
text = body('issue') + '\n' + body('mr')
bad = [p for p in m.RED_PHRASES if re.search(p, text, re.I)]
print('判红空话词命中: %s' % (bad or 'none'))
sys.exit(1 if bad else 0)
PY
}
chk "issue/MR 正文无判红空话词（RED_PHRASES）" style_words

# commit/issue 风格硬线：正文里不许 markdown 表格、#### 标题、emoji、中文
clean_body() {
  python3 - "$PROPOSAL" <<'PY'
import re, sys
lines = open(sys.argv[1]).read().splitlines()
def body(tag):
    b = [i for i, l in enumerate(lines) if l.strip() == '<!-- %s:begin -->' % tag][0]
    e = [i for i, l in enumerate(lines) if l.strip() == '<!-- %s:end -->' % tag][0]
    return lines[b + 1:e]
bad = []
for tag in ('issue', 'mr'):
    for i, line in enumerate(body(tag), 1):
        if line.strip().startswith('|') or line.lstrip().startswith('####'):
            bad.append('%s:%d table/heading' % (tag, i))
        if re.search(r'[\U0001F300-\U0001FAFF\u2600-\u27BF]', line):
            bad.append('%s:%d emoji' % (tag, i))
        if re.search(r'[\u4e00-\u9fff]', line):
            bad.append('%s:%d non-english' % (tag, i))
print('\n'.join(bad))
sys.exit(1 if bad else 0)
PY
}
chk "issue/MR 正文无表格/四级标题/emoji/中文" clean_body

# ---------------------------------------------------------------- 结论
printf '\n%d 项检查，%d 项判红\n' "$n" "$fail"
test "$fail" -eq 0
