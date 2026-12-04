#!/usr/bin/env python3
"""pending-queue.py — 「待人工 / 待外发 / 待设备」台账的求值器（只读，绝不外发任何东西）。

为什么存在：这类条目此前每轮手写一版 `reports/pending-approvals-<date>.md`（12-03→12-04 逐条搬运），
其中带**日期触发**的条目（「12-09 起且线程仍无人类回就 ping」）只能靠人/agent 每次重读 md 现算 ⇒
到点该做的事靠记性。本脚本把台账变机器可读的 jsonl，并把「今天到期什么」变成一条命令。

台账 = `.pi/pending/ledger.jsonl`（一行一条；schema 见 `.pi/pending/README.md`）。
本脚本**只读**：不发信、不建 MR、不改任何文件；到期条目仍需按 `.pi/AGENT-OPS.md` 的人工闸执行。

用法：
  scripts/pending-queue.py                 # 人读：due / scheduled / conditions 三段
  scripts/pending-queue.py --due           # 只列到今天为止到期的（含 overdue 天数）
  scripts/pending-queue.py --date 2026-12-10   # 按指定日期回放（复盘/自检用）
  scripts/pending-queue.py --json          # 机器可读（一行 JSON）
  scripts/pending-queue.py --brief         # 一屏：只给计数 + 到期 id 列表
  scripts/pending-queue.py --check         # schema 校验（含 draft 路径存在性）；rc=1 = 台账坏了
  scripts/pending-queue.py --selftest      # 离线自检（夹具台账 + 阴性对照 + 日期回放）

退出码：0 = 正常；1 = 台账 schema 坏（--check）或自检失败；2 = 用法错
"""
import json
import os
import sys
from datetime import date

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
LEDGER_DEFAULT = os.path.join(ROOT, ".pi", "pending", "ledger.jsonl")
LEDGER = LEDGER_DEFAULT

KINDS = {"send", "ping", "issue", "mr", "device", "human", "gate-debt", "external-wait"}
STATES = {"open", "done", "cancelled", "blocked"}
OWNERS = {"agent", "user"}
REQUIRED = ("id", "kind", "title", "action", "trigger", "owner", "state")


def die(msg, rc=2):
    print(f"pending-queue: {msg}", file=sys.stderr)
    sys.exit(rc)


def load(path):
    """读 jsonl；返回 (items, errors)。每行错误都带上行号，不静默跳过。"""
    items, errors = [], []
    if not os.path.exists(path):
        return items, [f"{path}: 台账不存在"]
    with open(path, encoding="utf-8") as fh:
        for n, line in enumerate(fh, 1):
            line = line.strip()
            if not line or line.startswith("#"):
                continue
            try:
                items.append((n, json.loads(line)))
            except json.JSONDecodeError as e:
                errors.append(f"line {n}: JSON 解析失败（{e.msg}）")
    return items, errors


def parse_date(s):
    if not isinstance(s, str) or len(s) != 10:
        return None
    try:
        return date.fromisoformat(s)
    except ValueError:
        return None


def validate(items):
    """schema 校验。判据只认「能机械判的」：必填键/枚举/日期格式/重复 id/草稿路径存在性。"""
    errs = []
    seen = {}
    for n, it in items:
        if not isinstance(it, dict):
            errs.append(f"line {n}: 不是对象")
            continue
        missing = [k for k in REQUIRED if k not in it]
        if missing:
            errs.append(f"line {n} ({it.get('id', '?')}): 缺键 {','.join(missing)}")
            continue
        iid = it["id"]
        if iid in seen:
            errs.append(f"line {n}: id 重复 {iid}（首次 line {seen[iid]}）")
        seen[iid] = n
        if it["kind"] not in KINDS:
            errs.append(f"{iid}: kind 非法 {it['kind']!r}（可选 {sorted(KINDS)}）")
        if it["state"] not in STATES:
            errs.append(f"{iid}: state 非法 {it['state']!r}（可选 {sorted(STATES)}）")
        if it["owner"] not in OWNERS:
            errs.append(f"{iid}: owner 非法 {it['owner']!r}（可选 {sorted(OWNERS)}）")
        trg = it["trigger"]
        if not isinstance(trg, dict) or not {"date", "condition", "event"} & set(trg):
            errs.append(f"{iid}: trigger 必须是含 date/condition/event 之一的对象")
        else:
            if "date" in trg and parse_date(trg["date"]) is None:
                errs.append(f"{iid}: trigger.date 非法 {trg['date']!r}（要 YYYY-MM-DD）")
            if "date" not in trg and not (trg.get("condition") or trg.get("event")):
                errs.append(f"{iid}: 无 date 时必须给 condition 或 event（否则无法判到期）")
        # 草稿路径存在性：死链＝到点时无件可发，属可机械判的债
        draft = it.get("draft")
        if draft:
            p = draft if os.path.isabs(draft) else os.path.join(ROOT, draft)
            if not os.path.exists(p):
                errs.append(f"{iid}: draft 路径不存在 {draft}")
    return errs


def classify(items, today):
    due, scheduled, conditions, closed = [], [], [], []
    for _, it in items:
        if it.get("state") != "open":
            closed.append(it)
            continue
        trg = it.get("trigger") or {}
        if "date" in trg:
            d = parse_date(trg["date"])
            if d is None:
                continue  # validate 已单独报
            if d <= today:
                due.append((it, (today - d).days))
            else:
                scheduled.append((it, (d - today).days))
        else:
            conditions.append(it)
    due.sort(key=lambda x: -x[1])
    scheduled.sort(key=lambda x: x[1])
    return due, scheduled, conditions, closed


def render(due, scheduled, conditions, closed, today, brief):
    if brief:
        ids = ",".join(i["id"] for i, _ in due) or "-"
        print(f"pending: due={len(due)} [{ids}] scheduled={len(scheduled)} conditions={len(conditions)} open={len(due) + len(scheduled) + len(conditions)} closed={len(closed)} today={today}")
        return
    print(f"== pending 台账（today={today}）==")
    print(f"  到期 {len(due)} · 计划中 {len(scheduled)} · 仅条件触发 {len(conditions)} · 已结 {len(closed)}")
    if due:
        print("\n-- 到期（该做，仍需人工闸）--")
        for it, late in due:
            tag = f"逾期 {late}d" if late else "今日到期"
            print(f"  {it['id']:<4} [{it['kind']}/{it['owner']}] {tag} · {it['title']}")
            print(f"       动作：{it['action']}")
            if it.get("draft"):
                print(f"       草稿：{it['draft']}")
            if it.get("gate"):
                print(f"       闸门：{it['gate']}")
            if (it.get("trigger") or {}).get("condition"):
                print(f"       前置条件（需人核）：{it['trigger']['condition']}")
    if scheduled:
        print("\n-- 计划中 --")
        for it, left in scheduled:
            print(f"  {it['id']:<4} {it['trigger']['date']}（还有 {left}d）· {it['title']}")
    if conditions:
        print("\n-- 仅条件触发（无日期，到期由事件判）--")
        for it in conditions:
            trg = it["trigger"]
            why = trg.get("condition") or trg.get("event")
            print(f"  {it['id']:<4} [{it['kind']}/{it['owner']}] {it['title']} · 等：{why}")


def to_json(due, scheduled, conditions, closed, today, rc=0):
    def pack(pairs):
        out = []
        for it, n in pairs:
            d = {k: it.get(k) for k in ("id", "kind", "title", "action", "draft", "gate", "owner", "state")}
            d["delta_days"] = n
            out.append(d)
        return out

    doc = {
        "rc": rc,
        "today": str(today),
        "ledger": os.path.relpath(LEDGER, ROOT),
        "counts": {
            "due": len(due),
            "scheduled": len(scheduled),
            "conditions": len(conditions),
            "closed": len(closed),
        },
        "due": pack(due),
        "scheduled": pack(scheduled),
        "conditions": [it["id"] for it in conditions],
    }
    print(json.dumps(doc, ensure_ascii=False))


def selftest():
    """离线自检：夹具台账 + 阴性对照 + 日期回放。绝不碰真台账、绝不外发。"""
    import tempfile

    ok = 0
    total = 0

    def check(name, cond, detail=""):
        nonlocal ok, total
        total += 1
        if cond:
            ok += 1
            print(f"  ok   {name}")
        else:
            print(f"  FAIL {name}  {detail}")

    tmps = tempfile.mkdtemp(prefix="pending-selftest.")
    fixture = os.path.join(tmps, "ledger.jsonl")
    draft = os.path.join(tmps, "draft.txt")
    open(draft, "w").write("x\n")
    good = [
        {"id": "P1", "kind": "ping", "title": "ping A", "action": "发 ping", "draft": draft,
         "trigger": {"date": "2026-12-09", "condition": "线程无人类回"}, "owner": "agent", "state": "open"},
        {"id": "P2", "kind": "send", "title": "发 B", "action": "发信", "draft": draft,
         "trigger": {"date": "2026-12-10"}, "owner": "agent", "state": "open"},
        {"id": "P3", "kind": "human", "title": "真手指验收", "action": "用户做", "trigger": {"condition": "用户在场"},
         "owner": "user", "state": "open"},
        {"id": "P4", "kind": "issue", "title": "已结项", "action": "-", "trigger": {"date": "2026-01-01"},
         "owner": "agent", "state": "done"},
    ]
    with open(fixture, "w", encoding="utf-8") as fh:
        for it in good:
            fh.write(json.dumps(it, ensure_ascii=False) + "\n")

    items, errs = load(fixture)
    check("夹具可解析（4 条）", len(items) == 4 and not errs, str(errs))
    check("夹具 schema 全绿", validate(items) == [], str(validate(items)))

    due, sched, cond, closed = classify(items, date(2026, 12, 8))
    check("12-08 回放 due=0（阴性对照）", len(due) == 0, f"due={[i['id'] for i, _ in due]}")
    check("12-08 回放 scheduled=2", len(sched) == 2, f"sched={len(sched)}")
    due, _, _, _ = classify(items, date(2026, 12, 9))
    check("12-09 回放命中 P1（不命中 P2）", [i["id"] for i, _ in due] == ["P1"], str([i["id"] for i, _ in due]))
    due, _, _, _ = classify(items, date(2026, 12, 10))
    check("12-10 回放命中 P1+P2", sorted(i["id"] for i, _ in due) == ["P1", "P2"], str([i["id"] for i, _ in due]))
    check("逾期天数正确", dict((i["id"], n) for i, n in due)["P1"] == 1)
    due, _, _, _ = classify(items, date(2026, 12, 20))
    check("迟到 11 天记账", dict((i["id"], n) for i, n in due)["P1"] == 11)

    # 阴性对照：bad 台账必须判红
    def bad_ledger(mutate, name, want_sub):
        bad = [json.loads(json.dumps(x)) for x in good]
        mutate(bad)
        p = os.path.join(tmps, "bad.jsonl")
        with open(p, "w", encoding="utf-8") as fh:
            for it in bad:
                fh.write(json.dumps(it, ensure_ascii=False) + "\n")
        its, errs = load(p)
        e = errs + validate(its)
        check(name, any(want_sub in x for x in e), str(e))

    bad_ledger(lambda b: b.append(dict(b[0])), "重复 id 判红", "id 重复")
    bad_ledger(lambda b: b[0].update(trigger={"date": "2026-13-01"}), "非法日期判红", "trigger.date 非法")
    bad_ledger(lambda b: b[0].update(draft="/nonexistent/x.txt"), "草稿死链判红", "draft 路径不存在")
    bad_ledger(lambda b: b[0].pop("action"), "缺必填键判红", "缺键")
    bad_ledger(lambda b: b[0].update(kind="weird"), "非法 kind 判红", "kind 非法")
    bad_ledger(lambda b: b[0].update(trigger={}), "空 trigger 判红", "trigger 必须")

    import shutil

    shutil.rmtree(tmps, ignore_errors=True)
    print(f"== pending-queue selftest {ok}/{total} PASS ==")
    return 0 if ok == total else 1


def main(argv):
    global LEDGER
    args = argv[1:]
    if not args:
        args = ["--report"]
    mode = None
    when = None
    ledger_path = LEDGER_DEFAULT
    i = 0
    while i < len(args):
        a = args[i]
        if a in ("--due", "--check", "--json", "--brief", "--report", "--selftest"):
            mode = a
        elif a == "--date":
            i += 1
            if i >= len(args):
                die("--date 需要 YYYY-MM-DD")
            when = parse_date(args[i])
            if when is None:
                die(f"--date 非法：{args[i]!r}")
        elif a == "--ledger":
            i += 1
            if i >= len(args):
                die("--ledger 需要路径")
            ledger_path = args[i]
        elif a in ("-h", "--help"):
            print(__doc__)
            return 0
        else:
            die(f"未知参数 {a}")
        i += 1

    if mode == "--selftest":
        return selftest()

    LEDGER = ledger_path
    today = when or date.today()
    items, errs = load(ledger_path)
    verrs = validate(items) if items else []
    allerrs = errs + verrs

    if mode == "--check":
        if allerrs:
            for e in allerrs:
                print(f"  [FAIL] {e}")
            print(f"== pending 台账 schema FAIL（{len(allerrs)} 条）==")
            return 1
        print(f"  [ok]   pending 台账 {len(items)} 条 schema 全绿（{os.path.relpath(ledger_path, ROOT)}）")
        st = {}
        for _, it in items:
            st[it.get("state", "?")] = st.get(it.get("state", "?"), 0) + 1
        print("  [ok]   state 分布：" + " ".join(f"{k}={v}" for k, v in sorted(st.items())))
        return 0

    due, sched, cond, closed = classify(items, today)
    if allerrs and mode == "--json":
        to_json(due, sched, cond, closed, today, rc=1)
        return 1
    if mode == "--json":
        to_json(due, sched, cond, closed, today)
        return 0
    if mode == "--due":
        for it, late in due:
            print(f"{it['id']}\t{it['kind']}\t{late}\t{it['title']}\t{it['action']}")
        return 0
    render(due, sched, cond, closed, today, brief=(mode == "--brief"))
    for e in allerrs:
        print(f"  [warn] {e}")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
