#!/usr/bin/env python3
"""用 rayburst/aria2 引擎的 JSON-RPC 下载并校验 sha256（替代手拼 curl/aria2c）。

用法: droidloom-rb-fetch.py <url> <dir> <expected_sha256>
退出码: 0 = 下载完成且 sha 一致；1 = 失败/不一致。
密钥只在进程内从引擎 conf 读取，不打印、不落盘。
"""
import json, sys, time, subprocess, hashlib, os

CONF = os.path.expanduser("~/.local/share/dev.aninsomniacy.rayburst/engine/aria2.conf")
RPC = "http://127.0.0.1:29100/jsonrpc"


def secret():
    for line in open(CONF):
        if line.startswith("rpc-secret="):
            return line.split("=", 1)[1].strip()
    raise SystemExit("no rpc-secret in conf")


def rpc(method, params, sec):
    body = json.dumps({"jsonrpc": "2.0", "id": "1", "method": method,
                       "params": [f"token:{sec}"] + params})
    out = subprocess.run(["curl", "-sS", "--max-time", "20", "-H",
                          "Content-Type: application/json", "--data", body, RPC],
                         capture_output=True, text=True)
    try:
        return json.loads(out.stdout)
    except Exception:
        raise SystemExit(f"rpc decode failed: {out.stdout[:200]} {out.stderr[:200]}")


def sha256(path):
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()


def main():
    if len(sys.argv) != 4:
        raise SystemExit(__doc__)
    url, dirp, want = sys.argv[1], sys.argv[2], sys.argv[3].lower()
    sec = secret()
    r = rpc("aria2.addUri", [[url], {"dir": dirp,
                                     "max-connection-per-server": "16",
                                     "split": "16", "min-split-size": "1M"}], sec)
    if "result" not in r:
        raise SystemExit(f"addUri failed: {r}")
    gid = r["result"]
    for _ in range(600):
        s = rpc("aria2.tellStatus", [gid], sec).get("result", {})
        st = s.get("status")
        if st == "complete":
            break
        if st in ("error", "removed"):
            raise SystemExit(f"download {st}: {s.get('errorMessage')}")
        time.sleep(3)
    else:
        raise SystemExit("download timeout")
    name = os.path.basename(url.split("?")[0])
    path = os.path.join(dirp, name)
    got = sha256(path)
    if got != want:
        raise SystemExit(f"sha256 mismatch: got {got} want {want}")
    print(f"ok {name} {os.path.getsize(path)} B sha256={got}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
