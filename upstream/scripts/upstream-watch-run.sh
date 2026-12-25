#!/usr/bin/env bash
# upstream-watch-run.sh —— upstream-watch 周扫 wrapper（扫描 → 退役联动 → mailbox 摘要）
#
# 用途：
#   1. 跑 upstream/scripts/upstream-watch.py --check --json --emit-tasks，
#      把扫描 JSON 落盘到 device/out/upstream-watch/last.json（device/out/ 已被 .gitignore 忽略）；
#      ACTIONABLE 项由 watcher 按幂等 key 建 taskboard 草稿单；
#   2. 用同一份 last.json 跑 upstream/scripts/upstream-retire-check.py --check --scan-json，
#      把上游 ACTIONABLE 项计入 retirable；
#   3. actionable>0 且非 --dry-run/--no-mailbox 时发一条 mailbox-send --all 短摘要，
#      发送失败只打 WARN，不改扫描/退役结论。
#
# 用法：
#   upstream/scripts/upstream-watch-run.sh [--dry-run] [--no-mailbox]
#     --dry-run     透传 watcher --dry-run（只打印建单命令，不真建单）；同时不发 mailbox
#     --no-mailbox  不发 mailbox 摘要
#
# 退出码：
#   0        scan rc∈{0,10} 且 retire rc=0
#   2/3/4/6  scan rc 原样返回（用法/清单坏｜网络不可达｜凭据或认证错｜SKIP，SKIP 不当绿）
#   1        retire rc=10（有未登记下游件，判红）
#   其它     scan/retire 的非约定错误码原样返回（含 timeout 的 124）
set -u

usage() {
  sed -n '2,22p' "$0" | sed 's/^# \{0,1\}//'
}

DRY_RUN=0
NO_MAILBOX=0
while [ $# -gt 0 ]; do
  case "$1" in
    --dry-run) DRY_RUN=1; shift ;;
    --no-mailbox) NO_MAILBOX=1; shift ;;
    -h|--help) usage; exit 0 ;;
    *) echo "unknown arg: $1（用法: $0 [--dry-run] [--no-mailbox]）" >&2; exit 2 ;;
  esac
done

REPO=$(cd -- "$(dirname -- "$0")/../.." && pwd) || exit 4
cd "$REPO" || exit 4

OUT_DIR=device/out/upstream-watch
mkdir -p "$OUT_DIR" || exit 4
LAST_JSON="$OUT_DIR/last.json"
SCAN_OUT="$OUT_DIR/scan.stdout"
SCAN_ERR="$OUT_DIR/scan.stderr"
RETIRE_OUT="$OUT_DIR/retire.stdout"
RETIRE_ERR="$OUT_DIR/retire.stderr"

rm -f "$LAST_JSON" "$SCAN_OUT" "$SCAN_ERR" "$RETIRE_OUT" "$RETIRE_ERR"

# 1) watcher 扫描（保留 watcher 退出码；timeout -k 防挂死）
watch_cmd=(python3 upstream/scripts/upstream-watch.py
  --manifest upstream/versions/upstream-watch.tsv
  --check --json --emit-tasks)
if [ "$DRY_RUN" -eq 1 ]; then
  watch_cmd+=(--dry-run)
fi
# systemd user 环境 PATH 可能不含 ~/.pi/agent/bin：显式兜底 taskboard 绝对路径
if ! command -v taskboard >/dev/null 2>&1 && [ -x "$HOME/.pi/agent/bin/taskboard" ]; then
  export UPSTREAM_WATCH_TASKBOARD="$HOME/.pi/agent/bin/taskboard"
fi
timeout -k 5 240 "${watch_cmd[@]}" >"$SCAN_OUT" 2>"$SCAN_ERR"
rc_scan=$?
[ -s "$SCAN_ERR" ] && cat "$SCAN_ERR" >&2
echo "WATCH rc=$rc_scan stdout=$SCAN_OUT stderr=$SCAN_ERR"

# 从 watcher 输出中提取单一 JSON 对象（容忍 --emit-tasks 在 JSON 前后打印命令文本）
if python3 - "$SCAN_OUT" "$LAST_JSON" <<'PY'
import json
import sys

src, dst = sys.argv[1], sys.argv[2]
raw = open(src, encoding="utf-8", errors="replace").read()
dec = json.JSONDecoder()
best = None
best_len = -1
i = 0
while True:
    j = raw.find("{", i)
    if j < 0:
        break
    try:
        obj, end = dec.raw_decode(raw, j)
    except Exception:
        i = j + 1
        continue
    if isinstance(obj, dict) and "checked" in obj and "actionable" in obj:
        size = len(json.dumps(obj, ensure_ascii=False))
        if size > best_len:
            best, best_len = obj, size
        i = end
        continue
    i = end
if best is None:
    sys.exit(1)
with open(dst, "w", encoding="utf-8") as f:
    json.dump(best, f, ensure_ascii=False, indent=2)
    f.write("\n")
PY
then
  :
else
  echo "WARN watcher 输出中未找到扫描 JSON；last.json 未落盘" >&2
  rm -f "$LAST_JSON"
fi

# 2) 退役棘轮联动（用同一份 last.json 的 ACTIONABLE 项）
timeout -k 5 20 python3 upstream/scripts/upstream-retire-check.py \
  --check \
  --manifest upstream/versions/upstream-watch.tsv \
  --baseline upstream/versions/upstream-patch-baseline.tsv \
  --scan-json "$LAST_JSON" >"$RETIRE_OUT" 2>"$RETIRE_ERR"
rc_retire=$?
[ -s "$RETIRE_OUT" ] && cat "$RETIRE_OUT"
[ -s "$RETIRE_ERR" ] && cat "$RETIRE_ERR" >&2
echo "RETIRE rc=$rc_retire"

# 3) 从 last.json 解析汇总数字
n_actionable=0
n_checked=0
n_error=0
n_emitted=NA
if [ -s "$LAST_JSON" ]; then
  numbers=$(python3 - "$LAST_JSON" <<'PY'
import json
import sys

try:
    d = json.load(open(sys.argv[1], encoding="utf-8"))
except Exception:
    print("0 0 0 NA")
    raise SystemExit(0)


def _int(v, default=0):
    try:
        return int(v)
    except Exception:
        return default


emitted = None
for k in ("emitted", "emitted_tasks", "tasks_emitted", "tasks_created"):
    if isinstance(d.get(k), int):
        emitted = d[k]
        break
if emitted is None and isinstance(d.get("emitted"), dict):
    emitted = _int(d["emitted"].get("count"), None)
if emitted is None:
    for it in d.get("items") or []:
        if not isinstance(it, dict):
            continue
        for k in ("emitted", "task_emitted", "task_created"):
            if isinstance(it.get(k), bool):
                if it[k]:
                    emitted = _int(emitted, 0) + 1
                break
            if isinstance(it.get(k), int):
                emitted = _int(emitted, 0) + it[k]
                break
print("%d %d %d %s" % (
    _int(d.get("actionable")), _int(d.get("checked")), _int(d.get("error")),
    "NA" if emitted is None else str(emitted)))
PY
  ) || numbers="0 0 0 NA"
  read -r n_actionable n_checked n_error n_emitted <<<"$numbers"
  n_actionable=${n_actionable:-0}
  n_checked=${n_checked:-0}
  n_error=${n_error:-0}
  n_emitted=${n_emitted:-NA}
fi

# 若 watcher 未在 JSON 给出 emitted 字段，退而数输出中实际打印的 taskboard create 命令行
if [ "$n_emitted" = "NA" ] || [ -z "$n_emitted" ]; then
  n_emitted=$(grep -c 'taskboard create' "$SCAN_OUT" 2>/dev/null || true)
  n_emitted=${n_emitted:-0}
fi

# 4) mailbox 短摘要（仅 actionable>0 且非 dry-run/--no-mailbox；失败只 WARN）
if [ "$n_actionable" -gt 0 ] && [ "$DRY_RUN" -eq 0 ] && [ "$NO_MAILBOX" -eq 0 ]; then
  msg="[upstream-watch] actionable=$n_actionable checked=$n_checked error=$n_error rc_retire=$rc_retire report=device/out/upstream-watch/last.json"
  mkdir -p device/out/upstream-watch 2>/dev/null || true
  printf '%s\n' "$msg" > device/out/upstream-watch/mailbox-last.txt 2>/dev/null || true
  mb_bin=$(command -v mailbox-send 2>/dev/null || true)
  [ -n "$mb_bin" ] || { [ -x "$HOME/.pi/agent/bin/mailbox-send" ] && mb_bin="$HOME/.pi/agent/bin/mailbox-send"; }
  mb_out=$(timeout -k 5 15 "${mb_bin:-mailbox-send}" --all --from upstream-watch "$msg" 2>&1)
  mb_rc=$?
  if [ "$mb_rc" -ne 0 ]; then
    echo "WARN mailbox-send rc=$mb_rc: $mb_out" >&2
  else
    echo "MAILBOX sent: $mb_out"
  fi
fi

# 5) 汇总与退出码
echo "SUMMARY rc_scan=$rc_scan actionable=$n_actionable checked=$n_checked error=$n_error rc_retire=$rc_retire emitted=$n_emitted"

case "$rc_scan" in
  0|10)
    if [ "$rc_retire" -eq 0 ]; then
      exit 0
    elif [ "$rc_retire" -eq 10 ]; then
      exit 1
    else
      exit "$rc_retire"
    fi
    ;;
  2|3|4|6) exit "$rc_scan" ;;
  *) exit "$rc_scan" ;;
esac
