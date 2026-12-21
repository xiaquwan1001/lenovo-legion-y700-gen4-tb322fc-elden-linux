#!/usr/bin/env python3
"""coolapk-publish.py — 通过本机 coolapk-desktop 的 Agent Bridge（MCP over HTTP）发布动态。

为什么有它：2026-11-23 首发三篇时脚本在 /tmp 里（易丢）；本机桥接地址/token/限流口径固定，
落进仓库便于复跑。token 与账号状态都由应用自己持有，本脚本只读 token 文件、不打印内容。

用法：
  device/scripts/coolapk-publish.py health
  device/scripts/coolapk-publish.py publish <message-file> [--image PATH]... [--request-id ID]
  device/scripts/coolapk-publish.py detail <feedId>

纪律（沿用 2026-11-23）：每篇间隔 >60 s；正文里每个数字必须能指回仓库里的报告。
应用未运行时会连接失败 —— 请先在虚拟显示器上启动（见规则 16）：Xvfb :99 & DISPLAY=:99 coolapk_desktop
"""
import json, os, sys, time, urllib.request

BASE = os.environ.get('COOLAPK_BRIDGE', 'http://127.0.0.1:47654/mcp')
TOKEN_FILE = os.path.expanduser('~/.local/share/com.coolapk.desktop/agent-bridge-token')


def rpc(method, params, rid=1):
    tok = open(TOKEN_FILE).read().strip()
    body = json.dumps({'jsonrpc': '2.0', 'id': rid, 'method': method, 'params': params}).encode()
    req = urllib.request.Request(BASE, data=body, headers={
        'Authorization': 'Bearer ' + tok,
        'Content-Type': 'application/json',
        'Accept': 'application/json, text/event-stream',
    })
    with urllib.request.urlopen(req, timeout=120) as r:
        raw = r.read().decode()
    if raw.lstrip().startswith('event:') or raw.lstrip().startswith('data:'):
        for line in raw.splitlines():
            if line.startswith('data:'):
                return json.loads(line[5:].strip())
    return json.loads(raw)


def tool(name, args):
    res = rpc('tools/call', {'name': name, 'arguments': args})
    if 'error' in res:
        raise SystemExit('tool error: %s' % json.dumps(res['error'], ensure_ascii=False)[:400])
    out = res['result']
    txt = ''.join(c.get('text', '') for c in out.get('content', []) if c.get('type') == 'text')
    return txt


def main(argv):
    if not argv or argv[0] in ('-h', '--help'):
        print(__doc__)
        return 2
    cmd = argv[0]
    if cmd == 'health':
        print(tool('coolapk_health', {}))
    elif cmd == 'detail':
        print(tool('coolapk_feed_detail', {'id': argv[1]}))
    elif cmd == 'publish':
        msg = open(argv[1], encoding='utf-8').read()
        imgs, rid = [], 'pi-%d' % int(time.time())
        i = 2
        while i < len(argv):
            if argv[i] == '--image':
                imgs.append(os.path.abspath(argv[i + 1])); i += 2
            elif argv[i] == '--request-id':
                rid = argv[i + 1]; i += 2
            else:
                raise SystemExit('unknown arg %s' % argv[i])
        args = {'message': msg, 'requestId': rid}
        if imgs:
            args['imagePaths'] = imgs
        print(tool('coolapk_publish_feed', args))
    else:
        raise SystemExit('unknown command %s' % cmd)
    return 0


if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))
