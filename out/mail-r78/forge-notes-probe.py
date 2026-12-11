#!/usr/bin/env python3
"""r78 lane D 只读探针：取各对象最后一条 note 的作者/时间，判「谁在等谁」。

只读（GET only）；凭据复用 scripts/comm-monitor.py 的 token_for()（env → tokens.env → secret-tool），
不打印 token、不落文件。
用法：python3 out/mail-r78/forge-notes-probe.py [--json]
"""
import argparse
import json
import os
import sys
import urllib.parse

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "..", "scripts"))
import importlib.util  # noqa: E402

spec = importlib.util.spec_from_file_location(
    "_commmon", os.path.join(HERE, "..", "..", "scripts", "comm-monitor.py"))
cm = importlib.util.module_from_spec(spec)
spec.loader.exec_module(cm)

ME = "xuqianhui1001"

# (name, api_base, project(enc), kind, iid, token_host, token_keys)
TARGETS = [
    # gitlab.gnome.org
    ("phoc#436", cm.GNOME_API, "World%2FPhosh%2Fphoc", "issues", "436", "gitlab.gnome.org", ["GITLAB_TOKEN_GNOME"]),
    ("phoc#125", cm.GNOME_API, "World%2FPhosh%2Fphoc", "issues", "125", "gitlab.gnome.org", ["GITLAB_TOKEN_GNOME"]),
    ("phoc!829", cm.GNOME_API, "World%2FPhosh%2Fphoc", "merge_requests", "829", "gitlab.gnome.org", ["GITLAB_TOKEN_GNOME"]),
    ("phoc!830", cm.GNOME_API, "World%2FPhosh%2Fphoc", "merge_requests", "830", "gitlab.gnome.org", ["GITLAB_TOKEN_GNOME"]),
    ("phosh#1165", cm.GNOME_API, "World%2FPhosh%2Fphosh", "issues", "1165", "gitlab.gnome.org", ["GITLAB_TOKEN_GNOME"]),
    ("phosh!2018", cm.GNOME_API, "World%2FPhosh%2Fphosh", "merge_requests", "2018", "gitlab.gnome.org", ["GITLAB_TOKEN_GNOME"]),
    ("phosh#1329", cm.GNOME_API, "World%2FPhosh%2Fphosh", "issues", "1329", "gitlab.gnome.org", ["GITLAB_TOKEN_GNOME"]),
    ("p-m-s#26", cm.GNOME_API, "World%2FPhosh%2Fphosh-mobile-settings", "issues", "26", "gitlab.gnome.org", ["GITLAB_TOKEN_GNOME"]),
    # salsa.debian.org / Mobian-team
    ("qcom-linux#61", cm.SALSA_API, "Mobian-team%2Fdevices%2Fkernels%2Fqcom-linux", "issues", "61", "salsa.debian.org", ["GITLAB_TOKEN_SALSA"]),
    ("qcom-linux#62", cm.SALSA_API, "Mobian-team%2Fdevices%2Fkernels%2Fqcom-linux", "issues", "62", "salsa.debian.org", ["GITLAB_TOKEN_SALSA"]),
    ("packaging-tools#3", cm.SALSA_API, "Mobian-team%2Fpackaging-tools", "issues", "3", "salsa.debian.org", ["GITLAB_TOKEN_SALSA"]),
    # gitlab.com / mobian1
    ("droid-juicer!46", cm.COM_API, "mobian1%2Fdroid-juicer", "merge_requests", "46", "gitlab.com", ["GITLAB_TOKEN_COM"]),
]

GH_TARGETS = [
    ("audioreach-topology#99", "linux-msm/audioreach-topology", "99"),
    ("droidloom#106", "denialwm/droidloom", "106"),
    ("hexagonrpc#31", "linux-msm/hexagonrpc", "31"),
]

SELF_HOSTS = ("gitlab.gnome.org", "salsa.debian.org", "gitlab.com")
TOK = {}


def tok(host, keys):
    if host not in TOK:
        TOK[host] = cm.token_for(host, keys)
    return TOK[host][0]


def last_note(api, project, kind, iid, token):
    """notes 端点取最后一条非 system 的 note（system 事件不算「谁在说话」）。"""
    path = "issues" if kind == "issues" else "merge_requests"
    url = "%s/projects/%s/%s/%s/notes?sort=desc&order_by=created_at&per_page=20" % (
        api, project, path, iid)
    notes = cm.http_json(url, token=token)
    last = None
    for n in notes:
        if n.get("system"):
            continue
        last = {"author": (n.get("author") or {}).get("username"),
                "created_at": n.get("created_at"),
                "body": cm.one_line(n.get("body"), 220)}
        break
    return last


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--json", action="store_true")
    a = ap.parse_args()
    rows = []
    for name, api, project, kind, iid, host, keys in TARGETS:
        row = {"name": name, "host": host}
        try:
            t = tok(host, keys)
            path = "issues" if kind == "issues" else "merge_requests"
            obj = cm.http_json("%s/projects/%s/%s/%s" % (api, project, path, iid), token=t)
            row.update({
                "state": obj.get("state"),
                "updated_at": obj.get("updated_at"),
                "user_notes_count": obj.get("user_notes_count"),
                "author": (obj.get("author") or {}).get("username"),
                "web_url": obj.get("web_url"),
            })
            if path == "merge_requests":
                row["draft"] = obj.get("draft")
                row["detailed_merge_status"] = obj.get("detailed_merge_status")
            row["last_note"] = last_note(api, project, kind, iid, t)
        except Exception as e:
            row["error"] = cm.one_line(str(e))
        rows.append(row)

    for name, repo, num in GH_TARGETS:
        row = {"name": name, "host": "api.github.com"}
        try:
            t = cm.token_for("github.com", ["GH_TOKEN", "GITHUB_TOKEN"])[0]
            hdr = "Authorization"
            obj = cm.http_json("https://api.github.com/repos/%s/pulls/%s" % (repo, num),
                               token=t, header=hdr, token_prefix="Bearer ")
            comments = cm.http_json(
                "https://api.github.com/repos/%s/issues/%s/comments?per_page=20" % (repo, num),
                token=t, header=hdr, token_prefix="Bearer ")
            row.update({"state": obj.get("state"), "updated_at": obj.get("updated_at"),
                        "author": (obj.get("user") or {}).get("login"),
                        "web_url": obj.get("html_url")})
            if comments:
                c = comments[-1]
                row["last_note"] = {"author": (c.get("user") or {}).get("login"),
                                    "created_at": c.get("created_at"),
                                    "body": cm.one_line(c.get("body"), 220)}
            else:
                row["last_note"] = None
        except Exception as e:
            # issue 端点兜底（有些 PR 号其实是 issue）
            try:
                t = cm.token_for("github.com", ["GH_TOKEN", "GITHUB_TOKEN"])[0]
                obj = cm.http_json("https://api.github.com/repos/%s/issues/%s" % (repo, num),
                                   token=t, header="Authorization", token_prefix="Bearer ")
                comments = cm.http_json(
                    "https://api.github.com/repos/%s/issues/%s/comments?per_page=20" % (repo, num),
                    token=t, header="Authorization", token_prefix="Bearer ")
                row.update({"state": obj.get("state"), "updated_at": obj.get("updated_at"),
                            "author": (obj.get("user") or {}).get("login"),
                            "web_url": obj.get("html_url")})
                row["last_note"] = ({"author": (comments[-1].get("user") or {}).get("login"),
                                     "created_at": comments[-1].get("created_at"),
                                     "body": cm.one_line(comments[-1].get("body"), 220)}
                                    if comments else None)
            except Exception as e2:
                row["error"] = cm.one_line("%s | %s" % (e, e2))
        rows.append(row)

    if a.json:
        print(json.dumps(rows, ensure_ascii=False, indent=1))
        return 0
    for r in rows:
        ln = r.get("last_note") or {}
        print("%-24s %-16s state=%-8s upd=%s notes=%s last=%s@%s%s" % (
            r["name"], r.get("host"), r.get("state"), r.get("updated_at"),
            r.get("user_notes_count", "-"), ln.get("author", "-"), ln.get("created_at", "-"),
            (" ERR:" + r["error"]) if r.get("error") else ""))
    return 0


if __name__ == "__main__":
    sys.exit(main())
