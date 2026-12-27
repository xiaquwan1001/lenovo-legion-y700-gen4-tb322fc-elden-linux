#!/bin/bash
# ime-pipe-proto-selftest.sh — stevia pipe 选词协议扩展的离线判据（**不启动 stevia，不连设备**）
#
# 靶子：patches-userland/zh-ime-pipe-selection-20261220/0001-pipe-completer-selection.patch
# 新协议（opt-in，`Completers.Pipe selection=true`）：
#   请求：选词键（空格 / 1..9 / KEY_BACKSPACE）时 stdin = "\x1fkey <symbol>\n<preedit>"；
#         普通 preedit 查询仍只发 <preedit>（与旧协议一致）。
#   应答：以 U+001F 开头的行是控制行：commit\t<text> / preedit\t<text> / composes；
#         其余行是候选（一行一个）。未知控制行忽略。
# 旧协议（selection=false / 0.59 行为）作为阴性对照：空格提交原始 preedit、数字被追加进
# preedit、退格只删一个字符、点候选追加尾随空格 —— 四项新行为全部无法表达。
#
# 用法：
#   bash scripts/ime-pipe-proto-selftest.sh --selftest   # 正例+负例+旧协议阴性对照；退码 0 = 全过
#   bash scripts/ime-pipe-proto-selftest.sh --legacy     # 只跑旧协议对照；必须 FAIL（退码 1）
# 退码：0 = 自检全过；1 = 有 FAIL（或 --legacy 按预期失败）；2 = 用法错误。
set -uo pipefail
printf 'screen_teardown=N/A\nscreen_teardown_reason=host-only offline selftest（不启 stevia、不连设备、无 Linux 面板）\n'
exec python3 - "$@" <<'PY'
import sys

US = "\x1f"
COMMIT = US + "commit\t"
PREEDIT = US + "preedit\t"
COMPOSES = US + "composes"

LEXICON = {
    "n":  ["你", "嗯", "呢"],
    "ni": ["你", "尼", "泥"],
    "nih": ["你", "尼", "拟"],
    "niha": ["你哈", "尼哈"],
    "nihao": ["你好", "拟好", "尼豪"],
}
SYLLABLE_CUT = {"nihao": "nih", "niha": "ni", "nih": "ni", "ni": "n"}

def candidates_for(preedit):
    return LEXICON.get(preedit, [])

def reference_helper(payload):
    """参考 pipe helper：按新协议裁决选词键，普通查询仍输出候选。"""
    if payload.startswith(US + "key "):
        head, _, preedit = payload.partition("\n")
        key = head[len(US + "key "):]
        cands = candidates_for(preedit)
        if key == " ":
            return (COMMIT + cands[0]) if cands else COMPOSES
        if key in "123456789":
            idx = int(key) - 1
            return (COMMIT + cands[idx]) if 0 <= idx < len(cands) else COMPOSES
        if key == "KEY_BACKSPACE":
            new = SYLLABLE_CUT.get(preedit, preedit[:-1] if preedit else "")
            body = [PREEDIT + new, COMPOSES] + candidates_for(new)
            return "\n".join(body) + "\n"
        return COMPOSES
    body = [COMPOSES] + candidates_for(payload)
    return "\n".join(body) + "\n"

def legacy_helper(preedit):
    """旧协议 helper：只收 preedit，只能输出候选行（无控制行）。"""
    return "\n".join(candidates_for(preedit)) + "\n"

class Surface:
    """模拟 PosInputSurface/PosCompleterPipe 的状态机（只测协议语义，不跑 C 代码）。"""

    def __init__(self, selection):
        self.selection = selection
        self.preedit = ""
        self.completions = []
        self.commit = None
        self.composes = False
        self.requests = []
        self.completion_enabled = False

    def is_completer_active(self):
        if self.composes:
            return True
        return self.completion_enabled

    def _apply_response(self, out):
        if out is None:
            return
        cands = []
        for line in out.rstrip("\n").split("\n"):
            if line.startswith(COMMIT):
                self.commit = line[len(COMMIT):]
                self.preedit = ""
            elif line.startswith(PREEDIT):
                self.preedit = line[len(PREEDIT):]
            elif line == COMPOSES:
                self.composes = True
            elif line.startswith(US):
                continue  # 未知控制行忽略
            else:
                cands.append(line)
        self.completions = cands

    def _is_selection(self, symbol):
        return (self.selection and bool(self.preedit) and
                (symbol in (" ", "KEY_BACKSPACE") or
                 (len(symbol) == 1 and symbol in "123456789")))

    def feed_symbol(self, symbol):
        preedit_before = self.preedit
        if not self._is_selection(symbol):
            if symbol == "KEY_BACKSPACE" and self.preedit:
                self.preedit = self.preedit[:-1]
            elif symbol == "KEY_ENTER":
                self.commit = self.preedit or None
                self.preedit = ""
                return False
            elif not symbol.startswith("KEY_"):
                self.preedit += symbol
                if symbol in (" ", "\t", "\n", ".", ",", ";", ":", "?", "!", "(", ")", "{", "}", "[", "]"):
                    self.commit = self.preedit
                    self.preedit = ""
                    self.completions = []
                    return True
            else:
                return False
            if self.preedit == preedit_before:
                return False
            self.requests.append(self.preedit)
            self._apply_response(reference_helper(self.preedit))
            return True
        payload = US + "key " + symbol + "\n" + self.preedit
        self.requests.append(payload)
        self._apply_response(reference_helper(payload))
        return True

    def click_completion(self, completion):
        # 与 on_completion_selected 同口径：旧协议/未实现 set_selected 时追加尾随空格
        self.commit = completion + " "
        self.preedit = ""

class LegacySurface(Surface):
    """0.59 旧协议：只发 preedit、不解析控制行；选词键走 add_preedit 默认分支。"""

    def __init__(self):
        super().__init__(selection=False)

    def _apply_response(self, out):
        if out is None:
            return
        self.completions = [l for l in out.rstrip("\n").split("\n") if l]

    def feed_symbol(self, symbol):
        if symbol == "KEY_BACKSPACE" and self.preedit:
            self.preedit = self.preedit[:-1]
        elif symbol == "KEY_ENTER":
            self.commit = self.preedit or None
            self.preedit = ""
            return False
        elif symbol.startswith("KEY_"):
            return False
        else:
            self.preedit += symbol
            if symbol in (" ", "\t", "\n", ".", ",", ";", ":", "?", "!", "(", ")", "{", "}", "[", "]"):
                self.commit = self.preedit
                self.preedit = ""
                self.completions = []
                return True
        self.requests.append(self.preedit)
        self._apply_response(legacy_helper(self.preedit))
        return True


results = []
def check(kind, name, cond, detail=""):
    results.append((kind, name, bool(cond), detail))

def fresh_typed(text="nihao"):
    s = Surface(selection=True)
    for ch in text:
        s.feed_symbol(ch)
    return s

def new_protocol_cases():
    # ---- 正例 ----
    s = fresh_typed("nihao")
    s.feed_symbol(" ")
    check("POS", "P1 space commits first CJK candidate", s.commit == "你好" and s.preedit == "",
          f"commit={s.commit!r} preedit={s.preedit!r}")
    check("POS", "P2 space sends key event with preedit",
          s.requests and s.requests[-1] == US + "key  \nnihao", f"last_request={s.requests[-1]!r}")

    s = fresh_typed("nihao")
    s.feed_symbol("2")
    check("POS", "P3 digit 2 selects second candidate", s.commit == "拟好" and s.preedit == "",
          f"commit={s.commit!r}")

    s = fresh_typed("nihao")
    s.feed_symbol("KEY_BACKSPACE")
    check("POS", "P4 backspace shrinks syllable and refreshes candidates",
          s.preedit == "nih" and s.commit is None and s.completions[:2] == ["你", "尼"],
          f"preedit={s.preedit!r} commit={s.commit!r} completions={s.completions!r}")

    s = fresh_typed("nihao")
    s.feed_symbol(" ")
    check("POS", "P5 CJK commit has no trailing space",
          s.commit == "你好" and not (s.commit or "").endswith(" "), f"commit={s.commit!r}")

    s = fresh_typed("n")
    check("POS", "P6 composes control line sets self-composing active",
          s.composes and s.is_completer_active(), f"composes={s.composes}")

    s = fresh_typed("nih")
    check("POS", "P7 plain query returns bare candidate lines",
          s.completions == ["你", "尼", "拟"] and not any(c.startswith(US) for c in s.completions),
          f"completions={s.completions!r}")

    # ---- 负例（新协议健壮性 / 边界） ----
    # N1: 带控制前缀但缺 tab 的 commit 行必须忽略（不能把半截行当提交文本）
    s = Surface(selection=True)
    s.preedit = "ni"
    s._apply_response(US + "commit\n你\n")
    check("NEG", "N1 malformed control line (commit without tab) ignored",
          s.commit is None and s.completions == ["你"], f"commit={s.commit!r} completions={s.completions!r}")

    # N2: 未知控制行不进候选、不触发动作
    s = Surface(selection=True)
    s.preedit = "ni"
    s._apply_response(US + "unknown\tx\n你\n")
    check("NEG", "N2 unknown control line ignored", s.commit is None and s.completions == ["你"],
          f"commit={s.commit!r} completions={s.completions!r}")

    # N3: preedit 为空时数字键不当作选词（走普通输入）
    s = Surface(selection=True)
    s.feed_symbol("2")
    check("NEG", "N3 digit with empty preedit is not a selection request",
          s.preedit == "2" and s.commit is None and s.requests == ["2"],
          f"preedit={s.preedit!r} requests={s.requests!r}")

    # N4: selection=false 时空格仍走旧分支（提交原始 preedit，不选词）
    s = Surface(selection=False)
    for ch in "nihao":
        s.feed_symbol(ch)
    s.feed_symbol(" ")
    check("NEG", "N4 selection disabled keeps old space behaviour",
          s.commit == "nihao " and s.commit != "你好", f"commit={s.commit!r}")

    # N4b: 旧协议对空格提交原始 preedit（阴性对照核心断言）
    leg = LegacySurface()
    for ch in "nihao":
        leg.feed_symbol(ch)
    leg.feed_symbol(" ")
    check("NEG", "N4b legacy space commits raw preedit, not candidate",
          leg.commit == "nihao " and leg.commit != "你好", f"legacy_commit={leg.commit!r}")

    # N5: 只有控制行的应答不泄漏候选、不伪造提交
    s = Surface(selection=True)
    s.preedit = "ni"
    s._apply_response(COMPOSES + "\n")
    check("NEG", "N5 control-only response leaves completions empty",
          s.commit is None and s.completions == [] and s.composes is True,
          f"commit={s.commit!r} completions={s.completions!r} composes={s.composes}")

    # N6: 普通（非选词键）查询仍使用旧 stdin 格式（无 key 行）
    s = fresh_typed("n")
    check("NEG", "N6 ordinary query stdin stays bare preedit",
          s.requests == ["n"], f"requests={s.requests!r}")

    # N7: 候选内容里含控制字符前缀的行被当作控制行，不泄漏为候选
    s = Surface(selection=True)
    s._apply_response(US + "bogus\tx\n好\n")
    check("NEG", "N7 control-prefixed lines never leak into candidates",
          s.completions == ["好"] and s.commit is None, f"completions={s.completions!r}")

def legacy_negative_control():
    """同一组新行为期望在旧协议模型上必须全部不成立（阴性对照 FAIL）。"""
    fails = []
    leg = LegacySurface()
    for ch in "nihao": leg.feed_symbol(ch)
    leg.feed_symbol(" ")
    if leg.commit != "你好": fails.append(("space selects first candidate", leg.commit))

    leg = LegacySurface()
    for ch in "nihao": leg.feed_symbol(ch)
    leg.feed_symbol("2")
    if leg.commit != "拟好": fails.append(("digit 2 selects second candidate", leg.preedit))

    leg = LegacySurface()
    for ch in "nihao": leg.feed_symbol(ch)
    leg.feed_symbol("KEY_BACKSPACE")
    if leg.preedit != "nih": fails.append(("backspace shrinks syllable", leg.preedit))

    leg = LegacySurface()
    for ch in "nihao": leg.feed_symbol(ch)
    leg.click_completion("你好")
    if leg.commit != "你好": fails.append(("candidate click has no trailing space", leg.commit))
    return fails

def main(argv):
    if len(argv) > 1 and argv[1] in ("-h", "--help"):
        print(__doc__ or "usage: ime-pipe-proto-selftest.sh [--selftest|--legacy]")
        return 0
    mode = argv[1] if len(argv) > 1 else "--selftest"
    if mode not in ("--selftest", "--legacy"):
        print(f"unknown option: {mode}", file=sys.stderr)
        return 2
    if mode == "--legacy":
        fails = legacy_negative_control()
        print(f"LEGACY NEGATIVE CONTROL: {len(fails)}/4 new-protocol behaviours NOT met")
        for name, got in fails:
            print(f"  [FAIL as expected] {name}: got {got!r}")
        if fails:
            print("RESULT: FAIL (expected for old protocol)")
            return 1
        print("RESULT: PASS unexpectedly — negative control invalid")
        return 0

    new_protocol_cases()
    ok_pos = sum(1 for k, _, ok, _ in results if k == "POS" and ok)
    n_pos = sum(1 for k, _, _, _ in results if k == "POS")
    ok_neg = sum(1 for k, _, ok, _ in results if k == "NEG" and ok)
    n_neg = sum(1 for k, _, _, _ in results if k == "NEG")
    for kind, name, ok, detail in results:
        print(f"[{'PASS' if ok else 'FAIL'}] {kind} {name}" + (f" -- {detail}" if not ok else ""))
    fails = legacy_negative_control()
    negctl_ok = len(fails) == 4
    print(f"NEGCTL legacy protocol: {'FAIL as expected (4/4 mismatched)' if negctl_ok else 'UNEXPECTED: ' + repr(fails)}")
    all_ok = ok_pos == n_pos and n_pos >= 4 and ok_neg == n_neg and n_neg >= 4 and negctl_ok
    print(f"SUMMARY: POS {ok_pos}/{n_pos}, NEG {ok_neg}/{n_neg}, legacy_negctl={'FAIL-as-expected' if negctl_ok else 'BAD'}")
    print("RESULT:", "PASS" if all_ok else "FAIL")
    return 0 if all_ok else 1

if __name__ == "__main__":
    sys.exit(main(sys.argv))
PY
