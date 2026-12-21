#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""upstream-context-mining.py — 从 GitLab 的 merged / closed MR + 评审 note 里做「语境提取」。

用途（T79）：把维护者的「拒绝/纠正理由」变成可统计的关键词表，找出重复 ≥N 次的隐性设计哲学，
而不是靠记忆或单条原话。只读（GET）；不写上游。

用法：
  kernel/upstream/scripts/upstream-context-mining.py --project World/Phosh/phosh --n 20
  kernel/upstream/scripts/upstream-context-mining.py --project World/Phosh/phoc --n 20 --state closed
  kernel/upstream/scripts/upstream-context-mining.py --project World/Phosh/phosh --issues --n 30
  kernel/upstream/scripts/upstream-context-mining.py --self-notes phoc-820      # 单 MR 的维护者 note 全文
  kernel/upstream/scripts/upstream-context-mining.py --selftest                 # 离线自检（无网络）

凭据：TOKEN=$(secret-tool lookup host gitlab.gnome.org) 或 $GITLAB_TOKEN。
必须走代理（本机 http(s)_proxy）；`--noproxy '*'` 会得到空响应。
缓存：默认 /tmp/ucm-cache/<project>-<iid>.json，重复跑不再打网络。
"""

import argparse
import json
import os
import re
import sys
import urllib.parse
import urllib.request

API = "https://gitlab.gnome.org/api/v4"
CACHE = os.environ.get("UCM_CACHE", "/tmp/ucm-cache")

# 分类表：category -> (正则, 一句话含义, 我们该改什么)
CATEGORIES = [
    ("placement", r"\b(p-m-s|phosh-mobile-settings|gmobile|phoc|downstream|upstream|out of scope|niche|"
                  r"should (?:go|be|live) (?:in|into|on|to)|belongs?\b|rather than|nothing that should)",
     "归属/层级：这块该在哪个组件/哪一层", "投前问清落点，别把 distro 定制塞 shell"),
    ("reuse", r"\b(reuse|re-use|just use|use the existing|we already have|can't you (?:just )?use|"
              r"why can't you use|any reason for not reusing)",
     "复用现有框架/API，别新造", "先 grep 现有实现，投前写明『复用了 X』"),
    ("motivation", r"\b(why (?:is|do|would|can|did|should)|what is this (?:for|about)|what's the motivation|"
                   r"main motivation|what would be the)",
     "动机先行：先答『为什么需要』", "MR/issue 首段 = 一句 why，不是一段 how"),
    ("verbosity", r"\b(too long|blurp|verbose|wall of text|cut down|less verbose|noise|make this less)",
     "描述/comment 太长、噪声太多", "≤1 屏；删自造术语与 AI 腔"),
    ("tests", r"\b(add a test|missing test|no test|test case|tests? (?:fail|are|for)|ci (?:fail|check))",
     "缺测试 / CI 红", "投前跑 CI + 至少一条回归测试"),
    ("commit_msg", r"\b(commit message|signed-off-by|fixes:|closes:|squash|rebase|changelog)",
     "提交信息规范（DCO/Fixes:/squash）", "照 dev.phosh.mobi/docs/development/submitting"),
    ("naming", r"\b(naming|name it|follow (?:what|the)|consistent|descriptive|hacking|code style)",
     "命名/风格要跟仓内既有条目一致", "抄同仓近 10 个 merged 的命名与句式"),
    ("human", r"\b(human in the loop|asking first|ask first|talk to ai|without ai|ai boilerplate)",
     "人工把关 / 先问后写 / 别让 AI 腔进上游", "外发前人工过一遍；AI 披露只留一行"),
    ("evidence", r"\b(screenshot|paste the|attach|backtrace|coredumpctl|reproduce)",
     "要证据：截图/backtrace/复现步骤", "描述里直接贴图与复现命令"),
    ("workaround", r"\b(workaround|root cause|not the right place|fix the root)",
     "别加 workaround，修根因", "投前自问『这是修根因还是绕过』"),
]

# 只统计「维护者」note：作者不是 MR 作者本人，且不是 bot；再排除系统事件
SYSTEM_BODY = re.compile(
    r"^(changed the description|changed title|marked (?:this|the)|added \d+ commit|"
    r"mentioned in|assigned to|approved this|resolved all threads|left review comments|"
    r"unmarked|requested review|enabled an automatic|disabled an automatic|"
    r"Compare with previous version)", re.I)


def token():
    t = os.environ.get("GITLAB_TOKEN")
    if t:
        return t.strip()
    try:
        import subprocess
        out = subprocess.run(["secret-tool", "lookup", "host", "gitlab.gnome.org"],
                             capture_output=True, text=True, timeout=10)
        if out.returncode == 0 and out.stdout.strip():
            return out.stdout.strip()
    except Exception:
        pass
    sys.exit("no token: export GITLAB_TOKEN=... 或 secret-tool lookup host gitlab.gnome.org")


def get(path, params=None):
    url = API + path
    if params:
        url += "?" + urllib.parse.urlencode(params)
    req = urllib.request.Request(url, headers={"PRIVATE-TOKEN": token()})
    with urllib.request.urlopen(req, timeout=30) as r:
        return json.loads(r.read().decode())


def get_paged(path, params=None, max_pages=30):
    """分页拉全量（2026-12-01 加：原来只用 per_page=n 取最新 N 条 ⇒ 老 issue 看不见，
    直接导致 p-m-s#143 重复了 2023-05 的 #26）。max_pages 只是防跑飞的硬上限。"""
    out, page = [], 1
    while page <= max_pages:
        p = dict(params or {})
        p.update({"per_page": 100, "page": page})
        chunk = get(path, p)
        if not chunk:
            break
        out.extend(chunk)
        if len(chunk) < 100:
            break
        page += 1
    return out


def full_history(since):
    """默认下限：不设限（项目创建至今）。GitLab 仓最早可到 2010 年代，任何「只查近几年」
    都是事故源；传 since 时按 created_at 过滤。"""
    return (lambda d: (d.get("created_at") or "") >= since) if since else (lambda d: True)


def cached(project, iid, kind="notes"):
    os.makedirs(CACHE, exist_ok=True)
    p = os.path.join(CACHE, f"{project.replace('/', '_')}-{iid}-{kind}.json")
    if os.path.exists(p):
        return json.load(open(p))
    enc = urllib.parse.quote(project, safe="")
    if kind == "notes":
        d = get(f"/projects/{enc}/merge_requests/{iid}/notes", {"per_page": 100, "sort": "asc"})
    elif kind == "issue-notes":
        d = get(f"/projects/{enc}/issues/{iid}/notes", {"per_page": 100, "sort": "asc"})
    elif kind == "issue":
        d = get(f"/projects/{enc}/issues/{iid}")
    else:
        d = get(f"/projects/{enc}/merge_requests/{iid}")
    json.dump(d, open(p, "w"))
    return d


def clean(body):
    b = re.sub(r"<[^>]+>", " ", body or "")
    b = re.sub(r"\[Compare with previous version\][^)]*\)", " ", b)
    return re.sub(r"\s+", " ", b).strip()


def maintainer_notes(mr, notes):
    author = (mr.get("author") or {}).get("username")
    out = []
    for n in notes:
        u = (n.get("author") or {}).get("username", "")
        if not u or u.endswith("_bot") or u == author:
            continue
        body = clean(n.get("body"))
        if not body or SYSTEM_BODY.match(body):
            continue
        out.append((u, body))
    return out


def classify(texts):
    hits = {}
    for cat, rx, _meaning, _fix in CATEGORIES:
        m = re.search(rx, " ".join(texts), re.I)
        if m:
            hits[cat] = m
    return hits


def mine(project, n, state, show_quotes):
    mrs = get(f"/projects/{urllib.parse.quote(project, safe='')}/merge_requests",
              {"state": state, "per_page": n, "order_by": "updated_at"})
    rows, per_cat = [], {}
    for mr in mrs:
        notes = cached(project, mr["iid"], "notes")
        mn = maintainer_notes(mr, notes)
        texts = [t for _u, t in mn]
        hits = classify(texts)
        desc = mr.get("description") or ""
        rows.append({"iid": mr["iid"], "title": mr["title"], "state": mr["state"],
                     "desc_chars": len(desc), "desc_lines": desc.count("\n") + 1,
                     "notes": len(mn), "cats": sorted(hits)})
        for c in hits:
            per_cat.setdefault(c, []).append((mr["iid"], mn))
    print(f"## {project} — state={state}, 取 {len(rows)} 条\n")
    print("| MR | 标题 | 描述字符 | 描述行 | 维护者note | 命中的纠正类别 |")
    print("|---|---|---|---|---|---|")
    for r in rows:
        print(f"| !{r['iid']} | {r['title'][:58]} | {r['desc_chars']} | {r['desc_lines']} | "
              f"{r['notes']} | {','.join(r['cats']) or '—'} |")
    print("\n### 重复出现的纠正（按命中 MR 数排序；≥3 = 该仓隐性设计哲学）\n")
    print("| 类别 | 含义 | 命中 MR 数 | 该怎么改 | 例（MR / 原话） |")
    print("|---|---|---|---|---|")
    meaning = {c: (m, f) for c, _rx, m, f in CATEGORIES}
    for cat, lst in sorted(per_cat.items(), key=lambda kv: -len(kv[1])):
        quote = ""
        if show_quotes and lst:
            iid, notes = lst[0]
            for _u, t in notes:
                hit = [rx for c, rx, _m, _f in CATEGORIES if c == cat]
                if hit and re.search(hit[0], t, re.I):
                    m = re.search(hit[0], t, re.I)
                    quote = f"!{iid}: …{t[max(0, m.start()-40):m.start()+140]}…"
                    break
        print(f"| {cat} | {meaning[cat][0]} | {len(lst)} | {meaning[cat][1]} | {quote} |")
    lens = sorted(r["desc_chars"] for r in rows if r["desc_chars"] > 50)
    if lens:
        mid = lens[len(lens) // 2]
        print(f"\n描述长度：中位 {mid} 字符（样本 {len(lens)}，范围 {lens[0]}–{lens[-1]}）；"
              f"建议硬线 ≤ {max(1200, mid * 4)} 字符 / ≤ 30 行。")


def mine_issues(project, n, state, show_quotes, since=None):
    """issue 面：label 分布 + 维护者回复的纠正分类（T79 未做项）。

    2026-12-01 修正：改为**分页拉全量**（原为 `per_page=n` 取 updated_at 最新 N 条，
    会漏掉多年前提出、后来没人动的 issue ⇒ 重复提交；事故 = p-m-s#143 撞 2023-05 的 #26）。
    """
    import collections
    enc = urllib.parse.quote(project, safe="")
    issues = [i for i in get_paged(f"/projects/{enc}/issues",
                                   {"state": state, "order_by": "created_at", "sort": "asc"})
              if full_history(since)(i)]
    if n:
        issues = issues[-n:]
    labels = collections.Counter()
    rows, per_cat = [], {}
    for it in issues:
        for l in (it.get("labels") or []):
            labels[l] += 1
        mn = maintainer_notes(it, cached(project, it["iid"], "issue-notes"))
        hits = classify([t for _u, t in mn])
        desc = it.get("description") or ""
        rows.append({"iid": it["iid"], "title": it["title"], "state": it["state"],
                     "labels": ",".join(it.get("labels") or []) or "—",
                     "desc_chars": len(desc), "notes": len(mn), "cats": sorted(hits)})
        for c in hits:
            per_cat.setdefault(c, []).append((it["iid"], mn))
    print(f"## {project} — issues state={state}（全量历史，since={since or '不限'}), 取 {len(rows)} 条\n")
    print("| issue | 标题 | 状态 | label | 描述字符 | 维护者note | 命中纠正类别 |")
    print("|---|---|---|---|---|---|---|")
    for r in rows:
        print(f"| #{r['iid']} | {r['title'][:52]} | {r['state']} | {r['labels']} | "
              f"{r['desc_chars']} | {r['notes']} | {','.join(r['cats']) or '—'} |")
    if labels:
        print("\n### label 分布（本次样本内）\n")
        print("| label | issue 数 |")
        print("|---|---|")
        for l, c in labels.most_common():
            print(f"| {l} | {c} |")
    if per_cat:
        meaning = {c: (m, f) for c, _rx, m, f in CATEGORIES}
        print("\n### 维护者回复的纠正类别（按命中 issue 数）\n")
        print("| 类别 | 含义 | 命中 issue 数 | 该怎么改 |")
        print("|---|---|---|---|")
        for cat, lst in sorted(per_cat.items(), key=lambda kv: -len(kv[1])):
            print(f"| {cat} | {meaning[cat][0]} | {len(lst)} | {meaning[cat][1]} |")
        if show_quotes:
            for cat, lst in sorted(per_cat.items(), key=lambda kv: -len(kv[1]))[:4]:
                iid, notes = lst[0]
                rx = [r for c, r, _m, _f in CATEGORIES if c == cat][0]
                for _u, t in notes:
                    m = re.search(rx, t, re.I)
                    if m:
                        print(f"\n- `{cat}` 例 #{iid}: …{t[max(0, m.start()-40):m.start()+160]}…")
                        break


def show_notes(project, iid, kind="mr"):
    mr = cached(project, iid, kind)
    notes = cached(project, iid, "notes" if kind == "mr" else "issue-notes")
    print(f"## {project}!{iid} — {mr['title']} ({mr['state']})")
    print(f"description: {len(mr.get('description') or '')} chars / "
          f"{(mr.get('description') or '').count(chr(10))+1} lines\n")
    for u, t in maintainer_notes(mr, notes):
        print(f"- **{u}**: {t}")


SELFTEST_NOTES = [
    {"author": {"username": "guidog"},
     "body": "This is a niche feature for distros. If at all it could be in p-m-s in an apps panel."},
    {"author": {"username": "guidog"}, "body": "Why is this needed? Can't you just use the existing getter?"},
    {"author": {"username": "guidog"}, "body": "please make this less verbose (is it AI created?)"},
    {"author": {"username": "me"}, "body": "fixed, thanks"},                    # 作者本人 ⇒ 不计
    {"author": {"username": "marge-bot"}, "body": "mentioned in commit abc123"},  # bot/系统 ⇒ 不计
    {"author": {"username": "guidog"}, "body": "changed the description"},        # 系统事件 ⇒ 不计
    {"author": {"username": "guidog"}, "body": "The commit message needs a Signed-off-by tag."},
]


def selftest():
    mr = {"iid": 1, "author": {"username": "me"}}
    mn = maintainer_notes(mr, SELFTEST_NOTES)
    assert len(mn) == 4, mn                      # 4 条维护者正文
    cats = classify([t for _u, t in mn])
    assert set(cats) == {"placement", "reuse", "motivation", "verbosity", "commit_msg"}, cats
    assert len(clean("<p>a</p>\n  b")) == 3
    # 长度统计口径
    lens = sorted(x for x in [41, 200, 500, 1200] if x > 50)
    assert lens[len(lens) // 2] == 500
    print("selftest: ok")


def find_dupes(project, terms, since=None):
    """投前查重硬门（2026-12-01 加，起因 = p-m-s#143 撞上 2023-05 的 #26）。

    与 mine_issues 的区别：mine_issues 是「挖维护者口径」的采样；本函数是**开 issue/MR 前的
    重复性检查** —— 不限时间（除非传 since）、state=all（**必须包含 closed**，标准答案往往
    就是「See #NN」）、多组同义词各跑一次。有命中就 rc=1（当门用）。
    """
    enc = urllib.parse.quote(project, safe="")
    seen, rows = set(), []
    for t in terms:
        for kind, path in (("issue", "issues"), ("MR", "merge_requests")):
            try:
                chunk = get_paged(f"/projects/{enc}/{path}",
                                  {"search": t, "state": "all", "in": "title,description"},
                                  max_pages=10)
            except Exception as e:  # 单个查询失败不让整门静默
                print(f"  ! {kind} search '{t}' 失败：{e}")
                continue
            for it in chunk:
                key = (kind, it["iid"])
                if key in seen or not full_history(since)(it):
                    continue
                seen.add(key)
                rows.append({"kind": kind, "iid": it["iid"], "title": it["title"],
                             "state": it["state"], "created": (it.get("created_at") or "")[:10],
                             "updated": (it.get("updated_at") or "")[:10], "term": t})
    rows.sort(key=lambda r: r["created"])
    print(f"## {project} — 查重（terms={terms}, state=all, since={since or '不限'}, "
          f"命中 {len(rows)} 个对象）\n")
    if rows:
        print("| 类型 | 号 | 创建 | 最后活动 | 状态 | 标题 | 命中词 |")
        print("|---|---|---|---|---|---|---|")
        for r in rows:
            mark = "#" if r["kind"] == "issue" else "!"
            print(f"| {r['kind']} | {mark}{r['iid']} | {r['created']} | {r['updated']} | "
                  f"{r['state']} | {r['title'][:52]} | {r['term']} |")
        print("\n判读：**逐个点开看**，尤其是 closed（标准答案常是「See #NN」）；"
              "命中里有同题件 ⇒ 去那件里补充，不开新件。")
    else:
        print("无命中。仍需人工确认：① 同义词换过 ≥3 组了吗 ② issue **和** MR 两边都查了吗 "
              "③ 邻近仓查过吗（功能常在别的仓实现）")
    return 1 if rows else 0


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--project")
    ap.add_argument("--n", type=int, default=20)
    ap.add_argument("--state", default="merged", choices=["merged", "closed", "opened", "all"])
    ap.add_argument("--quotes", action="store_true")
    ap.add_argument("--self-notes", metavar="IID", help="打印单个 MR 的维护者 note 全文")
    ap.add_argument("--self-issue", metavar="IID", help="打印单个 issue 的维护者 note 全文")
    ap.add_argument("--issues", action="store_true", help="挖 issue 面（label 分布 + 维护者回复）")
    ap.add_argument("--since", metavar="YYYY-MM-DD",
                    help="只看该日期之后的件（默认不限 = 项目创建至今；查重必须留空）")
    ap.add_argument("--find", metavar="TERM[,TERM...]",
                    help="开 issue/MR 前的查重硬门（state=all、全历史；有命中 rc=1）")
    ap.add_argument("--selftest", action="store_true")
    a = ap.parse_args()
    if a.selftest:
        return selftest()
    if a.self_notes:
        return show_notes(a.project, int(a.self_notes))
    if a.self_issue:
        return show_notes(a.project, int(a.self_issue), "issue")
    if not a.project:
        ap.error("--project 必需")
    if a.find:
        terms = [t.strip() for t in a.find.split(",") if t.strip()]
        if not terms:
            ap.error("--find 需要至少一个关键词（多个用逗号分隔）")
        return find_dupes(a.project, terms, a.since)
    if a.issues:
        return mine_issues(a.project, a.n, a.state, a.quotes, a.since)
    mine(a.project, a.n, a.state, a.quotes)


if __name__ == "__main__":
    main()
