#!/usr/bin/env python3
"""stevia-scene.py — stevia split 夹具场景 DSL 校验器（草案 §6.1 动词集）。

校验（先全量校验再执行；坏场景必红）:
  - 每行一个动词，`#` 注释/空行忽略；支持带引号参数（`assert-text "è"` / `target-reset ""`）；
  - 动词在草案 §6.1 最小集合内且参数个数/类型合法；
  - KEY 参数必须能在期望键表（stevia-keymap.py）里解析（符号层键 1 / ABC 单独放行）；
  - 场景必须含 `baseline-name` 与 `restore-check`（五件套口径）。

用法:
  python3 stevia-scene.py --check scenes/*.scene
  python3 stevia-scene.py --selftest
"""
import argparse
import importlib.util
import shlex
import sys
import tempfile
from pathlib import Path

HERE = Path(__file__).resolve().parent
SCENES_DIR = HERE / "scenes"

SELF_DIR = HERE


def _load(name, filename):
    spec = importlib.util.spec_from_file_location(name, HERE / filename)
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


KM = _load("stevia_keymap", "stevia-keymap.py")
# 符号层/切层键：默认层 keymap 不含，但 T2 要切层后点 1 与回 ABC
EXTRA_LAYER_KEYS = {"1", "ABC"}
ORIENTATIONS = {"0", "90", "180", "270"}


def _is_int(tok):
    try:
        int(tok)
        return True
    except ValueError:
        return False


def _is_num(tok):
    try:
        float(tok)
        return True
    except ValueError:
        return False


class DSLValidator:
    def __init__(self, tmpl):
        self.keys = set(tmpl["keys"].keys()) | EXTRA_LAYER_KEYS
        self.errors = []

    def err(self, lineno, msg):
        self.errors.append(f"line {lineno}: {msg}")

    def key(self, lineno, tok):
        if tok not in self.keys:
            self.err(lineno, f"未知键名 '{tok}'（不在 us-split 默认层键表/切层键里）")
            return False
        return True

    def xy_or_key(self, lineno, args):
        if len(args) == 1:
            self.key(lineno, args[0])
        elif len(args) == 2:
            if not (_is_int(args[0]) and _is_int(args[1])):
                self.err(lineno, f"坐标必须为整数 X Y，得到 {args}")
        else:
            self.err(lineno, f"参数应为 KEY 或 X Y，得到 {args}")

    def validate_line(self, lineno, line, scene_name):
        try:
            toks = shlex.split(line, comments=True, posix=True)
        except ValueError as e:
            self.err(lineno, f"引号/词法错误: {e}")
            return None
        if not toks:
            return None
        verb = toks[0]
        a = toks[1:]
        if verb == "baseline-name":
            if len(a) != 1:
                self.err(lineno, "baseline-name NAME")
        elif verb == "target-reset":
            if len(a) > 1:
                self.err(lineno, 'target-reset [TEXT]（可空，如 ""）')
        elif verb == "set-orientation":
            if len(a) != 1 or a[0] not in ORIENTATIONS:
                self.err(lineno, "set-orientation 0|90|180|270")
        elif verb == "select-layout":
            if len(a) != 1 or a[0] not in ("split", "regular"):
                self.err(lineno, "select-layout split|regular")
        elif verb == "enable-keydrag":
            if len(a) != 1 or a[0] not in ("on", "off"):
                self.err(lineno, "enable-keydrag on|off")
        elif verb == "touch":
            self._touch(lineno, a)
        elif verb == "frame":
            if len(a) != 1:
                self.err(lineno, "frame NAME")
        elif verb == "sleep":
            if len(a) != 1 or not _is_num(a[0]) or float(a[0]) < 0:
                self.err(lineno, "sleep SECS（>=0）")
        elif verb == "grab-a11y":
            if a and not (len(a) == 2 and a[0] == "--app"):
                self.err(lineno, "grab-a11y [--app APP]")
        elif verb == "assert-geometry":
            if a and not (len(a) == 2 and a[0] == "--orientation" and a[1] in ORIENTATIONS):
                self.err(lineno, "assert-geometry [--orientation 0|90|180|270]")
        elif verb == "assert-a11y":
            if len(a) != 1:
                self.err(lineno, "assert-a11y NAME")
        elif verb == "assert-text":
            if len(a) != 1:
                self.err(lineno, 'assert-text EXACT（空串写 ""）')
        elif verb in ("assert-exists", "assert-not-exists"):
            if len(a) != 1:
                self.err(lineno, f"{verb} KEY")
            else:
                self.key(lineno, a[0])
        elif verb in ("assert-pid", "restore-check"):
            if a:
                self.err(lineno, f"{verb} 无参数")
        elif verb == "assert-no-log":
            if not a or len(a) > 2 or any(x not in ("critical", "assertion") for x in a):
                self.err(lineno, "assert-no-log [critical] [assertion]")
        elif verb == "assert-popup":
            if len(a) != 2 or a[0] != "visible" or not a[1].startswith("key="):
                self.err(lineno, "assert-popup visible key=KEY")
            else:
                self.key(lineno, a[1][4:])
        elif verb == "assert-popup-glyphs":
            if len(a) != 1 or not a[0].startswith("key="):
                self.err(lineno, "assert-popup-glyphs key=KEY")
            else:
                self.key(lineno, a[0][4:])
        elif verb == "negative":
            self._negative(lineno, a)
        else:
            self.err(lineno, f"未知动词 '{verb}'")
        return verb

    def _touch(self, lineno, a):
        if not a:
            self.err(lineno, "touch 需要子动词")
            return
        sub, rest = a[0], a[1:]
        if sub in ("tap", "press", "move"):
            self.xy_or_key(lineno, rest)
        elif sub == "long-press":
            if len(rest) == 1:
                self.key(lineno, rest[0])
            elif len(rest) == 2:
                if rest[0] in self.keys:
                    self.key(lineno, rest[0])
                    if not _is_int(rest[1]) or int(rest[1]) <= 0:
                        self.err(lineno, "long-press KEY ms：ms 必须正整数")
                elif _is_int(rest[0]) and _is_int(rest[1]) and int(rest[1]) > 0:
                    pass
                else:
                    self.err(lineno, f"long-press KEY|X Y [ms] 参数非法: {rest}")
            elif len(rest) == 3:
                if not (_is_int(rest[0]) and _is_int(rest[1]) and _is_int(rest[2]) and int(rest[2]) > 0):
                    self.err(lineno, "long-press X Y ms：坐标/ms 必须整数（ms>0）")
            else:
                self.err(lineno, "long-press KEY|X Y [ms]")
        elif sub == "up":
            if len(rest) > 1:
                self.err(lineno, "touch up [KEY]")
            elif rest:
                self.key(lineno, rest[0])
        elif sub == "drag":
            if len(rest) < 2 or len(rest) > 4:
                self.err(lineno, "touch drag KEY_A KEY_B [steps] [step_ms]")
            else:
                self.key(lineno, rest[0])
                self.key(lineno, rest[1])
                for tok in rest[2:]:
                    if not _is_int(tok) or int(tok) < 0:
                        self.err(lineno, f"drag steps/step_ms 必须非负整数: {tok}")
        elif sub == "script":
            if len(rest) != 1:
                self.err(lineno, "touch script <uinput脚本路径>")
        elif sub == "tap-candidate":
            if len(rest) != 2:
                self.err(lineno, "touch tap-candidate KEY N")
            else:
                self.key(lineno, rest[0])
                if not _is_int(rest[1]) or int(rest[1]) < 0:
                    self.err(lineno, "tap-candidate N 必须非负整数")
        else:
            self.err(lineno, f"未知 touch 子动词 '{sub}'")

    def _negative(self, lineno, a):
        if not a:
            self.err(lineno, "negative 需要子动词")
            return
        sub, rest = a[0], a[1:]
        if sub in ("tap-center-spacer", "move-without-down", "long-press-center-spacer"):
            if rest:
                self.err(lineno, f"negative {sub} 无参数")
        elif sub in ("wrong-orientation-tap", "short-press"):
            if len(rest) != 1:
                self.err(lineno, f"negative {sub} KEY")
            else:
                self.key(lineno, rest[0])
        else:
            self.err(lineno, f"未知 negative 子动词 '{sub}'")


def check_scene(path, tmpl):
    v = DSLValidator(tmpl)
    verbs = []
    text = Path(path).read_text(encoding="utf-8")
    for i, line in enumerate(text.splitlines(), 1):
        vd = v.validate_line(i, line, str(path))
        if vd:
            verbs.append(vd)
    if "baseline-name" not in verbs:
        v.errors.append("场景缺 baseline-name（五件套口径）")
    if "restore-check" not in verbs:
        v.errors.append("场景缺 restore-check（恢复读回不可缺）")
    return v.errors, verbs


def selftest() -> int:
    tmpl = KM.get_template()
    fails, total = 0, 0

    def expect(cond, name, detail=""):
        nonlocal fails, total
        total += 1
        if cond:
            print(f"[selftest] {name} PASS")
        else:
            fails += 1
            print(f"[selftest] {name} FAIL {detail}")

    scenes = sorted(SCENES_DIR.glob("*.scene"))
    expect(len(scenes) == 5, "scene-files-t0..t4-present",
           f"got {[p.name for p in scenes]}")
    for p in scenes:
        errs, verbs = check_scene(p, tmpl)
        expect(not errs, f"scene-{p.name}-valid", str(errs[:3]))

    with tempfile.TemporaryDirectory(prefix="stevia-scene-selftest.") as td:
        td = Path(td)
        bad_cases = {
            "unknown-verb.scene": "baseline-name x\nfrobnicate 1\nrestore-check\n",
            "unknown-key.scene": "baseline-name x\ntouch tap nosuchkey\nrestore-check\n",
            "bad-orientation.scene": "baseline-name x\nset-orientation 45\nrestore-check\n",
            "bad-touch.scene": "baseline-name x\ntouch drag q\nrestore-check\n",
            "missing-restore.scene": "baseline-name x\nframe a\n",
            "bad-popup.scene": "baseline-name x\nassert-popup visible key=nope\nrestore-check\n",
        }
        for name, body in bad_cases.items():
            p = td / name
            p.write_text(body, encoding="utf-8")
            errs, _ = check_scene(p, tmpl)
            expect(bool(errs), f"negative-{name}", "坏场景未报错")

    print(f"[stevia-scene] {'FAIL' if fails else 'PASS'} ({total - fails}/{total})")
    return 1 if fails else 0


def main() -> int:
    ap = argparse.ArgumentParser(description="stevia 场景 DSL 校验")
    ap.add_argument("--check", nargs="*", default=None, help="场景文件（缺省 scenes/*.scene）")
    ap.add_argument("--selftest", action="store_true")
    args = ap.parse_args()
    if args.selftest:
        return selftest()
    tmpl = KM.get_template()
    files = args.check if args.check else sorted(SCENES_DIR.glob("*.scene"))
    if not files:
        print("stevia-scene: 没有场景文件", file=sys.stderr)
        return 2
    bad = 0
    for f in files:
        errs, verbs = check_scene(f, tmpl)
        if errs:
            bad += 1
            print(f"[scene-FAIL] {f}")
            for e in errs:
                print(f"    {e}")
        else:
            print(f"[scene-PASS] {f} ({len(verbs)} 动词)")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
