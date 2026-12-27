#!/bin/bash
# stevia-formal-ime-proto-selftest.sh — 正式 IME（D-Bus completer，stevia#57 方向）协议离线自检
#
# 对象：patches-userland/stevia-formal-ime-protocol-20261221/{DESIGN,PROTOCOL}.md
#       + mobi.phosh.osk.Completer1.xml（方法 GetCapabilities/SetContext/SetSurroundingText/
#         Process/Select/Reset，请求/应答 + serial + handled + a{sv} result）。
# 形态：**等价 mock**（Python 状态机模拟 stevia 宿主与外部引擎两侧，不启动 stevia、不连真
#       D-Bus、不碰设备、不编译 C）。判据只覆盖协议语义，不替代真机/源码单测。
#
# 覆盖六条最小行为（NEXT-STEPS §3）：
#   R1 空格选首选上屏（handled=true + commit，无尾空格）
#   R2 数字选词（"2" 选第二候选）
#   R3 退格退音节（KEY_BACKSPACE 由引擎改 preedit，不按 UTF-8 字符退）
#   R4 点选无尾空格（Select(index) 直通，不落默认 "%s " 尾空格）
#   R5 超时降级不丢键（Process 超时 -> handled=false 默认路径，键不丢；旧 serial 迟到丢弃）
#   R6 畸形应答忽略（类型不符/控制字符/未知键逐项丢弃，不崩；commit 先过卫生检查）
# 额外健壮性：N1 旧 serial 迟到丢弃、N2 超长 commit 截断 ≤4000 字节、N3 Reset 幂等、
#             N4 handled=false 默认路径不丢键、N5 顶层畸形应答降级、N6 敏感上下文不发 surrounding。
#
# 用法：
#   bash scripts/stevia-formal-ime-proto-selftest.sh --selftest       # 六条必过 + 健壮性 + 幂等；rc=0
#   bash scripts/stevia-formal-ime-proto-selftest.sh --bad-injection  # 注入坏实现，必红（rc=1 表示全部被抓）
#   bash scripts/stevia-formal-ime-proto-selftest.sh --idempotent     # 仅重跑一致性（两次结果向量相同）；rc=0
#   bash scripts/stevia-formal-ime-proto-selftest.sh --all            # 正例 PASS + 幂等 PASS + 坏注入必红
# 退码：0 = 自检全过（--bad-injection 下表示“未抓住”，不应出现）；1 = 有 FAIL / 坏注入如期判红；
#       2 = 用法错误。
set -uo pipefail
printf 'screen_teardown=N/A\nscreen_teardown_reason=host-only offline selftest（不启 stevia、不连设备、无 Linux 面板）\n'
exec python3 - "$@" <<'PY'
import json
import sys

# ---------------------------------------------------------------- 参考模型（按 PROTOCOL.md）

LEXICON = {
    "n":     ["你", "嗯", "呢"],
    "ni":    ["你", "尼", "泥"],
    "nih":   ["你", "尼", "拟"],
    "niha":  ["你哈", "尼哈"],
    "nihao": ["你好", "拟好", "尼豪"],
}
SYLLABLE_CUT = {"nihao": "nih", "niha": "ni", "nih": "ni", "ni": "n"}

MAX_BYTES = 4000
CTRL = set(range(0x00, 0x20)) | {0x7F}

def candidates_for(preedit):
    return [{"text": t} for t in LEXICON.get(preedit, [])]

def is_clean_text(s):
    if not isinstance(s, str):
        return False
    return not any(ord(ch) in CTRL for ch in s)

def truncate_utf8(s, limit=MAX_BYTES):
    raw = s.encode("utf-8")
    if len(raw) <= limit:
        return s
    out = raw[:limit]
    while out:
        try:
            return out.decode("utf-8")
        except UnicodeDecodeError:
            out = out[:-1]
    return ""

class MockEngine:
    """外部引擎侧（等价 mock）：实现 PROTOCOL.md §2 的方法；不是真实 D-Bus 服务。"""

    def __init__(self):
        self.calls = []
        self.reset_count = 0
        self.last_candidates = []
        self.next_fault = None       # "timeout" | "malformed" | "toplevel_garbage" | None
        self.fault_once = True

    def _fault(self):
        f = self.next_fault
        if f and self.fault_once:
            self.next_fault = None
        return f

    def process(self, serial, symbol, preedit):
        resp = self._process(serial, symbol, preedit)
        if isinstance(resp, dict):
            result = resp.get("result")
            if isinstance(result, dict) and isinstance(result.get("candidates"), list):
                self.last_candidates = [
                    c["text"] for c in result["candidates"]
                    if isinstance(c, dict) and isinstance(c.get("text"), str)
                ]
        return resp

    def _process(self, serial, symbol, preedit):
        self.calls.append(("Process", serial, symbol, preedit))
        fault = self._fault()
        if fault == "timeout":
            raise TimeoutError("mock engine timeout")
        if fault == "toplevel_garbage":
            return "not-a-dict"
        if fault == "malformed":
            return {"serial": serial, "handled": True, "result": {
                "commit": "坏\x1f好",
                "preedit": 999,
                "candidates": [
                    {"text": "你好"},
                    {"text": 5},
                    {"text": "a\x00b"},
                    {"label": "x"},
                    "not-a-dict",
                    {"text": "拟好", "label": 7},
                ],
                "unknown-key": {"nested": True},
            }}
        # 正常应答
        if symbol == "":
            return {"serial": serial, "handled": False,
                    "result": {"candidates": candidates_for(preedit)}}
        if preedit and symbol == " ":
            cands = candidates_for(preedit)
            if cands:
                return {"serial": serial, "handled": True,
                        "result": {"commit": cands[0]["text"], "preedit": "", "candidates": cands}}
            return {"serial": serial, "handled": False, "result": {"candidates": []}}
        if preedit and len(symbol) == 1 and symbol in "123456789":
            cands = candidates_for(preedit)
            idx = int(symbol) - 1
            if 0 <= idx < len(cands):
                return {"serial": serial, "handled": True,
                        "result": {"commit": cands[idx]["text"], "preedit": ""}}
            return {"serial": serial, "handled": False, "result": {}}
        if preedit and symbol == "KEY_BACKSPACE":
            new = SYLLABLE_CUT.get(preedit, preedit[:-1] if preedit else "")
            cands = candidates_for(new)
            return {"serial": serial, "handled": True,
                    "result": {"preedit": new, "candidates": cands}}
        if symbol.startswith("KEY_"):
            return {"serial": serial, "handled": False, "result": {}}
        new = preedit + symbol
        cands = candidates_for(new)
        return {"serial": serial, "handled": True,
                "result": {"preedit": new, "candidates": cands}}

    def select(self, serial, index):
        self.calls.append(("Select", serial, index))
        fault = self._fault()
        if fault == "timeout":
            raise TimeoutError("mock engine timeout")
        if fault == "toplevel_garbage":
            return "not-a-dict"
        if 0 <= index < len(self.last_candidates):
            return {"serial": serial, "handled": False,
                    "result": {"commit": self.last_candidates[index], "preedit": ""}}
        return {"serial": serial, "handled": False, "result": {}}

    def reset(self):
        self.reset_count += 1
        self.calls.append(("Reset",))

class CapabilitiesEngine(MockEngine):
    def __init__(self, surrounding=False):
        super().__init__()
        self.surrounding = surrounding
        self.surrounding_calls = []
    def set_surrounding_text(self, text, cursor, anchor):
        self.surrounding_calls.append((text, cursor, anchor))

class FormalHost:
    """stevia 宿主侧（等价 mock）：serial 单飞、handled、结果卫生、超时/畸形降级、Reset。"""

    def __init__(self, engine=None):
        self.engine = engine or MockEngine()
        self.serial = 0
        self.preedit = ""
        self.candidates = []
        self.commits = []
        self.deletes = []
        self.stale_replies_dropped = 0
        self.handled_flags = []
        self.timeout_degraded = 0
        self.malformed_ignored = 0

    # --- 结果卫生（PROTOCOL §4） ---
    def _sanitize_text(self, val):
        if not is_clean_text(val):
            self.malformed_ignored += 1
            return None
        return truncate_utf8(val)

    def _sanitize_candidates(self, val):
        if not isinstance(val, list):
            self.malformed_ignored += 1
            return None
        out = []
        for item in val:
            if not isinstance(item, dict):
                self.malformed_ignored += 1
                continue
            text = item.get("text")
            if not is_clean_text(text):
                self.malformed_ignored += 1
                continue
            c = {"text": truncate_utf8(text)}
            label = item.get("label")
            if label is not None:
                if is_clean_text(label):
                    c["label"] = truncate_utf8(label)
                else:
                    self.malformed_ignored += 1
            comment = item.get("comment")
            if comment is not None:
                if is_clean_text(comment):
                    c["comment"] = truncate_utf8(comment)
                else:
                    self.malformed_ignored += 1
            out.append(c)
        return out

    def _apply_result(self, result):
        """返回 (commit_text_or_None)；畸形项逐项丢弃，未知键忽略。"""
        if not isinstance(result, dict):
            if result is not None:
                self.malformed_ignored += 1
            return None
        commit = None
        if "preedit" in result:
            p = self._sanitize_text(result["preedit"])
            if p is not None:
                self.preedit = p
        if "candidates" in result:
            c = self._sanitize_candidates(result["candidates"])
            if c is not None:
                self.candidates = c
        if "commit" in result:
            commit = self._sanitize_text(result["commit"])
        for key, field in (("delete-before", "before"), ("delete-after", "after")):
            if key in result:
                v = result[key]
                if isinstance(v, int) and v >= 0:
                    self.deletes.append((field, v))
                else:
                    self.malformed_ignored += 1
        # 未知键忽略
        return commit

    def _commit(self, text):
        if text is None:
            return
        # 提交后 preedit 清空（PROTOCOL §2.1）
        self.commits.append(text)
        self.preedit = ""
        self.candidates = []

    def _default_key(self, symbol):
        """handled=false / 超时 / 顶层畸形：按今日默认语义，键不丢。"""
        if symbol == "KEY_BACKSPACE":
            if self.preedit:
                self.preedit = self.preedit[:-1]
        elif symbol == "KEY_ENTER":
            if self.preedit:
                self._commit(self.preedit)
        elif symbol.startswith("KEY_"):
            pass
        else:
            self.preedit += symbol

    def _request(self, method, symbol_or_index):
        self.serial += 1
        serial = self.serial
        try:
            if method == "Process":
                resp = self.engine.process(serial, symbol_or_index, self.preedit)
            else:
                resp = self.engine.select(serial, symbol_or_index)
        except TimeoutError:
            self.timeout_degraded += 1
            return None, "timeout"
        return resp, "ok"

    def receive_late_reply(self, serial, resp):
        """模拟旧 serial 的应答迟到：必须丢弃，不改状态。"""
        if serial != self.serial:
            self.stale_replies_dropped += 1
            return False
        return True

    def feed_symbol(self, symbol):
        resp, status = self._request("Process", symbol)
        if status == "timeout":
            self.handled_flags.append(False)
            self._default_key(symbol)
            return False
        if not isinstance(resp, dict):
            self.malformed_ignored += 1
            self.handled_flags.append(False)
            self._default_key(symbol)
            return False
        if resp.get("serial") != self.serial:
            self.stale_replies_dropped += 1
            return False
        handled = resp.get("handled")
        if not isinstance(handled, bool):
            self.malformed_ignored += 1
            handled = False
        self.handled_flags.append(handled)
        commit = self._apply_result(resp.get("result"))
        if commit is not None:
            self._commit(commit)
            return True
        if not handled:
            self._default_key(symbol)
        return handled

    def select_candidate(self, index):
        """点选候选：走 PosCompleter::set_selected -> Select(index)，不落默认 "%s "。"""
        resp, status = self._request("Select", index)
        if status != "ok" or not isinstance(resp, dict):
            self.malformed_ignored += 1
            return False
        if resp.get("serial") != self.serial:
            self.stale_replies_dropped += 1
            return False
        commit = self._apply_result(resp.get("result"))
        if commit is not None:
            self._commit(commit)
            return True
        return False

    def reset(self):
        self.preedit = ""
        self.candidates = []
        self.engine.reset()
        self.engine.reset()

class BrokenHost(FormalHost):
    """坏注入宿主：模拟六类实现 bug，用来确认自检会红。"""

    def feed_symbol(self, symbol):
        # 注入 1/2/3：正常 result 的 handled/commit 被忽略，总走默认路径
        self.serial += 1
        try:
            resp = self.engine.process(self.serial, symbol, self.preedit)
        except TimeoutError:
            # 注入 5：超时直接吞键
            self.timeout_degraded += 1
            return False
        if not isinstance(resp, dict):
            # 注入 6：顶层畸形不降级，直接返回
            return False
        result = resp.get("result")
        if isinstance(result, dict):
            if isinstance(result.get("candidates"), list):
                # 注入 6：候选原样接收（含坏项）
                self.candidates = result["candidates"]
            commit = result.get("commit")
            if isinstance(commit, str) and not is_clean_text(commit):
                # 注入 6：畸形 commit 不经验证直接提交
                self.commits.append(commit)
                self.preedit = ""
                return True
        self._default_key(symbol)
        return False

    def select_candidate(self, index):
        # 注入 4：点选落回默认尾空格
        self.serial += 1
        resp = self.engine.select(self.serial, index)
        if isinstance(resp, dict):
            self.commits.append("候选0 ")
            self.preedit = ""
        return True

# ---------------------------------------------------------------- 必测六条

def fresh(host_cls=FormalHost, engine_cls=MockEngine):
    eng = engine_cls()
    return host_cls(eng), eng

def type_text(h, text):
    for ch in text:
        h.feed_symbol(ch)

def required_scenarios(host_cls=FormalHost):
    results = []

    def add(name, ok, detail=""):
        results.append((name, bool(ok), detail))

    # R1 空格选首选上屏
    h, _ = fresh(host_cls)
    type_text(h, "nihao")
    h.feed_symbol(" ")
    add("R1 space commits first candidate without trailing space",
        h.commits == ["你好"] and h.preedit == "" and not (h.commits[-1] if h.commits else "").endswith(" "),
        f"commits={h.commits!r} preedit={h.preedit!r}")

    # R2 数字选词
    h, _ = fresh(host_cls)
    type_text(h, "nihao")
    h.feed_symbol("2")
    add("R2 digit 2 selects second candidate", h.commits == ["拟好"] and h.preedit == "",
        f"commits={h.commits!r} preedit={h.preedit!r}")

    # R3 退格退音节
    h, _ = fresh(host_cls)
    type_text(h, "nihao")
    h.feed_symbol("KEY_BACKSPACE")
    add("R3 backspace cuts syllable via engine preedit",
        h.preedit == "nih" and h.commits == [] and
        [c.get("text") for c in h.candidates[:2] if isinstance(c, dict)] == ["你", "尼"],
        f"preedit={h.preedit!r} commits={h.commits!r} candidates={h.candidates!r}")

    # R4 点选无尾空格
    h, _ = fresh(host_cls)
    type_text(h, "nihao")
    h.select_candidate(0)
    add("R4 clicking candidate commits without trailing space",
        h.commits == ["你好"] and h.preedit == "" and not h.commits[0].endswith(" "),
        f"commits={h.commits!r} preedit={h.preedit!r}")

    # R5 超时降级不丢键
    h, eng = fresh(host_cls)
    type_text(h, "ni")
    old_serial = h.serial
    eng.next_fault = "timeout"
    h.feed_symbol("h")
    key_kept = h.preedit == "nih" and h.commits == []
    # 旧 serial 迟到应答必须丢弃
    late_kept = not h.receive_late_reply(old_serial, {"serial": old_serial, "handled": True,
                                                     "result": {"commit": "X"}})
    # 引擎恢复后下一键仍正常
    h.feed_symbol("a")
    recovered = h.preedit == "niha"
    add("R5 timeout degrades to literal input without dropping key",
        key_kept and late_kept and recovered and h.timeout_degraded == 1,
        f"preedit={h.preedit!r} key_kept={key_kept} late_dropped={late_kept} recovered={recovered}")

    # R6 畸形应答忽略（一轮坏应答后恢复，不崩、不提交坏 commit、候选只留合法项）
    h, eng = fresh(host_cls)
    type_text(h, "ni")
    eng.next_fault = "malformed"
    h.feed_symbol("h")
    no_bad_commit = not any("\x1f" in c or "\x00" in c for c in h.commits)
    cands_ok = [c for c in h.candidates if isinstance(c, dict) and "text" in c]
    good_cands = [c["text"] for c in cands_ok]
    sanitized = (good_cands == ["你好", "拟好"] and
                 all(is_clean_text(t) for t in good_cands) and
                 all(t for t in good_cands))
    # 恢复后同一键再按（坏应答是一次性的）
    h.feed_symbol("h")
    recovered = isinstance(h.preedit, str) and h.preedit == "nih"
    add("R6 malformed response fields dropped without crash/tainted commit",
        no_bad_commit and sanitized and recovered and h.malformed_ignored > 0,
        f"commits={h.commits!r} cands={h.candidates!r} preedit={h.preedit!r} ignored={h.malformed_ignored}")

    return results

# ---------------------------------------------------------------- 额外健壮性（N1–N6）

def robustness_cases():
    out = []

    def add(name, ok, detail=""):
        out.append((name, bool(ok), detail))

    # N1 旧 serial 应答迟到丢弃
    h, eng = fresh()
    type_text(h, "ni")
    old_serial = h.serial
    h.feed_symbol("h")
    before = (h.preedit, list(h.candidates), list(h.commits))
    kept = h.receive_late_reply(old_serial, {"serial": old_serial, "handled": True,
                                             "result": {"commit": "OLD"}})
    add("N1 stale serial reply dropped", kept is False and
        (h.preedit, h.candidates, h.commits) == before,
        f"stale_dropped={h.stale_replies_dropped}")

    # N2 超长 commit 截断 ≤4000 字节
    class LongEngine(MockEngine):
        def process(self, serial, symbol, preedit):
            return {"serial": serial, "handled": True,
                    "result": {"commit": "a" * 5000, "preedit": ""}}
    h, _ = fresh(FormalHost, LongEngine)
    h.feed_symbol("x")
    add("N2 overlong commit truncated to <=4000 bytes",
        len(h.commits) == 1 and len(h.commits[0].encode("utf-8")) <= MAX_BYTES,
        f"commit_len={len(h.commits[0].encode('utf-8')) if h.commits else None}")

    # N3 Reset 幂等
    h, eng = fresh()
    type_text(h, "nihao")
    h.reset()
    h.reset()
    add("N3 Reset is idempotent", h.preedit == "" and h.candidates == [] and eng.reset_count == 4,
        f"preedit={h.preedit!r} candidates={h.candidates!r} engine_resets={eng.reset_count}")

    # N4 handled=false 默认路径不丢键
    class HandledFalseEngine(MockEngine):
        def process(self, serial, symbol, preedit):
            return {"serial": serial, "handled": False, "result": {"candidates": []}}
    h, _ = fresh(FormalHost, HandledFalseEngine)
    h.feed_symbol("x")
    add("N4 handled=false applies default key handling (no key loss)",
        h.preedit == "x" and h.commits == [],
        f"preedit={h.preedit!r} commits={h.commits!r}")

    # N5 顶层畸形应答降级且不丢键
    h, eng = fresh()
    type_text(h, "ni")
    eng.next_fault = "toplevel_garbage"
    h.feed_symbol("h")
    add("N5 top-level malformed reply degrades without dropping key",
        h.preedit == "nih" and h.commits == [] and h.malformed_ignored >= 1,
        f"preedit={h.preedit!r} ignored={h.malformed_ignored}")

    # N6 敏感上下文/未声明 surrounding-text 能力时不发 SetSurroundingText
    eng = CapabilitiesEngine(surrounding=False)
    h = FormalHost(eng)
    # 模拟 stevia 门控：能力 false 或 sensitive hint -> 不发
    sent = []
    def maybe_send(caps_surrounding, sensitive, text, cursor, anchor):
        if caps_surrounding and not sensitive:
            eng.set_surrounding_text(text, cursor, anchor)
            sent.append(text)
    maybe_send(False, False, "abc", 3, 3)
    maybe_send(True, True, "secret", 6, 6)
    maybe_send(True, False, "ok", 2, 2)
    add("N6 surrounding text gated by capability and sensitive hint",
        eng.surrounding_calls == [("ok", 2, 2)],
        f"calls={eng.surrounding_calls!r}")

    return out

def emit(prefix, rows):
    ok = sum(1 for _, good, _ in rows if good)
    total = len(rows)
    for name, good, detail in rows:
        print(f"[{'PASS' if good else 'FAIL'}] {prefix} {name}" + (f" -- {detail}" if not good else ""))
    print(f"{prefix} SUMMARY: {ok}/{total} PASS, {total - ok}/{total} FAIL")
    return ok, total

def run_selftest():
    req = required_scenarios(FormalHost)
    ok_req, n_req = emit("REQ", req)
    rob = robustness_cases()
    ok_rob, n_rob = emit("ROB", rob)
    # 幂等：同一套场景在全新对象图上再跑一遍，结果向量与明细必须逐字一致
    req2 = required_scenarios(FormalHost)
    same = [(n, ok) for n, ok, _ in req] == [(n, ok) for n, ok, _ in req2] and all(ok for _, ok, _ in req2)
    print(f"[{'PASS' if same else 'FAIL'}] IDEMPOTENT two runs produce identical results ({len(req)} scenarios)")
    all_ok = ok_req == n_req and ok_rob == n_rob and same
    print(f"TOTAL: REQ {ok_req}/{n_req}, ROB {ok_rob}/{n_rob}, IDEMPOTENT={'PASS' if same else 'FAIL'}")
    print("RESULT:", "PASS" if all_ok else "FAIL")
    return 0 if all_ok else 1

def run_idempotent():
    runs = [required_scenarios(FormalHost) for _ in range(2)]
    vec = [[(n, ok) for n, ok, _ in run] for run in runs]
    same = vec[0] == vec[1] and all(ok for _, ok in vec[0])
    print(f"IDEMPOTENT: two runs identical={vec[0] == vec[1]}, all PASS={all(ok for _, ok in vec[0])} "
          f"({sum(1 for _, ok in vec[0] if ok)}/{len(vec[0])})")
    print("RESULT:", "PASS" if same else "FAIL")
    return 0 if same else 1

def run_bad_injection():
    rows = required_scenarios(BrokenHost)
    ok, total = emit("INJECT", rows)
    failed = total - ok
    print(f"BAD-INJECTION: {failed}/{total} required checks turned red")
    if failed == total:
        print("RESULT: PASS (bad injection caught; rc=1 is expected in this mode)")
        return 1
    print("RESULT: FAIL (bad injection not fully caught)")
    return 0

def main(argv):
    mode = argv[1] if len(argv) > 1 else "--selftest"
    if mode in ("-h", "--help"):
        print(__doc__ or "usage: stevia-formal-ime-proto-selftest.sh [--selftest|--bad-injection|--all]")
        return 0
    if mode == "--selftest":
        return run_selftest()
    if mode == "--idempotent":
        return run_idempotent()
    if mode == "--bad-injection":
        return run_bad_injection()
    if mode == "--all":
        rc1 = run_selftest()
        print("---")
        rc_bad = run_bad_injection()
        return 0 if rc1 == 0 and rc_bad == 1 else 1
    print(f"unknown option: {mode}", file=sys.stderr)
    return 2

if __name__ == "__main__":
    sys.exit(main(sys.argv))
PY
