#!/usr/bin/env python3
"""fixture_runner.py — 夹具平台统一 runner（python3 标准库；host-only 编排器）。

职责（对应 device/drafts/fixture-platform-runner-20261226.md §3）：
  场景 DSL 解析 + 阶段机（setup→baseline→action→settle/capture→assert→
  negative-control→restore→exit_restore）+ 适配器/断言调度 + 五件套门 +
  失败停手阈值 + summary.txt/MANIFEST.tsv/SHA256SUMS.txt 落盘 + 退出码。

用法：
  fixture_runner.py <scene> --out DIR [--tag T] [--allow-input] [--yes]
                    [--dry-run] [--layer L0..L4] [--max-fail N]
  fixture_runner.py --validate-only <scene> [<scene>...]
  fixture_runner.py --selftest
  fixture_runner.py --help

退出码：0=PASS 1=FAIL 2=用法/DSL 错误 3=需 --allow-input（零设备访问）
        4=BLOCKED（setup 失败/依赖缺失/锁超时） 5=SKIP

runner 不内联 ssh/scp/adb/fastboot：设备访问全部经 adapters/*.sh、device-ctl、
assert_lib.py 的证据文件完成。每次运行落一个全新证据目录（UTC 命名）。
"""

import hashlib
import os
import re
import shutil
import subprocess
import sys
import tempfile
import time
from datetime import datetime, timezone
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]  # device/fixtures/runner/fixture_runner.py -> repo root

LAYERS = ("L0", "L1", "L2", "L3", "L4")
ADAPTERS = ("observe", "touch", "key", "key-input", "sensor", "audio", "android", "qemu")
ADAPTER_ALIASES = {"key": "key-input"}
ASSERT_NAMES = (
    "screen_bbox", "screen_px", "a11y", "prop", "no_log", "audio_metrics",
    "transform", "display_off", "exit_restore", "process", "qmp_serial", "uia",
    "screen_has_text",
)
INPUT_ADAPTERS = ("touch", "key", "key-input", "sensor", "audio", "android", "qemu")
BASELINE_SUBS = ("frame", "a11y-dump", "readback", "capture")
CAPTURE_SUBS = ("frame", "log-window", "screencap", "record", "readback", "a11y-dump")

HELP = """usage: fixture_runner.py <scene> --out DIR [options]
       fixture_runner.py --validate-only <scene> [<scene>...]
       fixture_runner.py --selftest
       fixture_runner.py --help

options:
  --out DIR         证据目录（entry 传入；缺省 FIXTURE_OUT 或 device/reports/artifacts/<fixture>-<UTC>）
  --tag TAG         summary tag（缺省 = fixture 名）
  --allow-input     允许输入/写设备动作；缺省且场景含输入 ⇒ rc=3（零设备访问）
  --yes             同 --allow-input（人工确认门）
  --dry-run         只打印将执行的命令，不建证据目录、不执行、rc=0
  --layer L0..L4    覆盖场景声明的有效层（场景缺 layer 仍报 DSL 错 rc=2）
  --max-fail N      断言失败停手阈值（缺省 FIXTURE_MAX_FAIL=1）
  --blocked-reason R  不执行，仅按 R 写 BLOCKED summary（entry 锁超时用）

DSL 动词：fixture / layer / setup / baseline / action / settle / capture /
          assert / negative-control / restore / screen-teardown
          （screen-teardown blank|suspend|na <原因> 必填且在 restore 之后：统一屏态终态）
          （阶段顺序固定，乱序 rc=2）
环境：FIXTURE_ADAPTER_DIR、FIXTURE_DEVICE_CTL、FIXTURE_ACT_TIMEOUT(15)、
      FIXTURE_ASSERT_TIMEOUT(30)、FIXTURE_SCENE_TIMEOUT(300)、FIXTURE_MAX_FAIL(1)"""


class DslError(Exception):
    pass


class Line:
    __slots__ = ("lineno", "verb", "args", "raw", "neg_scope", "tag")

    def __init__(self, lineno, verb, args, raw):
        self.lineno = lineno
        self.verb = verb
        self.args = args
        self.raw = raw
        self.neg_scope = False
        self.tag = None


class Scene:
    def __init__(self, path, text):
        self.path = Path(path)
        self.text = text
        self.fixture = None
        self.layer = None
        self.lines = []
        self.has_input = False
        self.neg_asserts = 0
        self.screen_teardown = None


def tokenize(line):
    """行式 DSL：空白分词，支持单/双引号（不用 shlex 的注释语义，避免正则含 # 被吃）。"""
    import shlex
    try:
        return shlex.split(line, posix=True, comments=False)
    except ValueError as exc:
        raise DslError("分词失败：%s" % exc)


def parse_scene(path):
    p = Path(path)
    if not p.is_file():
        raise DslError("场景文件不存在：%s" % path)
    text = p.read_text(errors="replace")
    if not text.strip():
        raise DslError("场景为空：%s" % path)
    scene = Scene(p, text)
    phase = 0          # 0=header 1=setup 2=baseline 3=action 4=settle/capture 5=assert 6=neg 7=restore 8=post-restore
    neg_scope = False
    restore_seen = False
    seen_fixture = seen_layer = False
    for lineno, raw in enumerate(text.splitlines(), 1):
        line = raw.strip()
        if not line or line.startswith("#"):
            continue
        # 行内注释：空白后跟 #（避免误伤正则/URL 中的 #）
        line = re.split(r"\s+#", line, maxsplit=1)[0].strip()
        if not line:
            continue
        toks = tokenize(line)
        if not toks:
            continue
        verb = toks[0]
        args = toks[1:]
        ln = Line(lineno, verb, args, line)

        if verb in ("fixture", "layer"):
            if phase != 0:
                raise DslError("第 %d 行：%s 必须写在所有阶段之前（阶段乱序）" % (lineno, verb))
            if verb == "fixture":
                if seen_fixture:
                    raise DslError("第 %d 行：fixture 重复" % lineno)
                if len(args) != 1:
                    raise DslError("第 %d 行：fixture 需要 1 个名字" % lineno)
                if not re.match(r"^[A-Za-z0-9][A-Za-z0-9._-]*$", args[0]):
                    raise DslError("第 %d 行：fixture 名非法 %r" % (lineno, args[0]))
                scene.fixture = args[0]
                seen_fixture = True
            else:
                if seen_layer:
                    raise DslError("第 %d 行：layer 重复" % lineno)
                if len(args) != 1 or args[0] not in LAYERS:
                    raise DslError("第 %d 行：layer 必须是 L0..L4（收到 %r）" % (lineno, args))
                scene.layer = args[0]
                seen_layer = True
            scene.lines.append(ln)
            continue

        if not seen_fixture:
            raise DslError("第 %d 行：首个动词应为 fixture（收到 %s）" % (lineno, verb))
        if not seen_layer and verb in ("setup", "baseline", "action", "assert", "capture", "restore", "negative-control", "settle"):
            # 允许 layer 在阶段之后出现？草案要求身份/层先声明；这里强制先 layer 以避免缺层跑设备。
            raise DslError("第 %d 行：缺少 layer 声明（必须在阶段动词之前）" % lineno)

        if verb == "setup":
            if phase > 1:
                raise DslError("第 %d 行：setup 出现在阶段 %d 之后（阶段乱序）" % (lineno, phase))
            if len(args) < 1:
                raise DslError("第 %d 行：setup 需要目标命令" % lineno)
            target = args[0]
            if target != "device-ctl" and target not in ADAPTERS:
                raise DslError("第 %d 行：setup 未知目标 %r" % (lineno, target))
            phase = 1
        elif verb == "baseline":
            if neg_scope:
                raise DslError("第 %d 行：negative-control 作用域内不能写 baseline" % lineno)
            if phase > 2:
                raise DslError("第 %d 行：baseline 出现在阶段 %d 之后（阶段乱序）" % (lineno, phase))
            if len(args) < 1 or args[0] not in BASELINE_SUBS:
                raise DslError("第 %d 行：baseline 只支持 frame|a11y-dump|readback（收到 %r）" % (lineno, args))
            if args[0] == "frame" and (len(args) != 2 or not args[1]):
                raise DslError("第 %d 行：baseline frame NAME 需要名字" % lineno)
            phase = 2
        elif verb == "action":
            # 输入/观察段（phase 3/4）允许 action↔settle/capture 交替（如四向旋转），
            # 但一旦进入 assert(5)/negative(6)/restore(7) 就不能再回头投输入。
            if not neg_scope and phase > 4:
                raise DslError("第 %d 行：action 出现在阶段 %d 之后（阶段乱序）" % (lineno, phase))
            if len(args) < 2 or args[0] not in INPUT_ADAPTERS:
                raise DslError("第 %d 行：action 需要 <touch|key|sensor|audio|android|qemu> <子动作...>" % lineno)
            if neg_scope:
                ln.neg_scope = True
            if not neg_scope:
                phase = 3
            scene.has_input = True
        elif verb in ("settle",):
            if not neg_scope and phase > 4:
                raise DslError("第 %d 行：settle 出现在阶段 %d 之后（阶段乱序）" % (lineno, phase))
            if len(args) != 1:
                raise DslError("第 %d 行：settle 需要 1 个秒数" % lineno)
            try:
                v = float(args[0])
            except ValueError:
                raise DslError("第 %d 行：settle 秒数非法 %r" % (lineno, args[0]))
            if v < 0:
                raise DslError("第 %d 行：settle 秒数必须 >=0" % lineno)
            if neg_scope:
                ln.neg_scope = True
            else:
                if not any(x.verb == "action" for x in scene.lines):
                    raise DslError("第 %d 行：settle 之前必须先有 action（阶段乱序）" % lineno)
                phase = 4
        elif verb == "capture":
            if not neg_scope and phase > 4:
                raise DslError("第 %d 行：capture 出现在阶段 %d 之后（阶段乱序）" % (lineno, phase))
            if len(args) < 1 or args[0] not in CAPTURE_SUBS:
                raise DslError("第 %d 行：capture 只支持 frame|log-window|screencap|record|readback（收到 %r）" % (lineno, args))
            if args[0] == "frame" and (len(args) != 2 or not args[1]):
                raise DslError("第 %d 行：capture frame NAME 需要名字" % lineno)
            if args[0] == "log-window":
                if len(args) != 2:
                    raise DslError("第 %d 行：capture log-window SECS 需要 1 个秒数" % lineno)
                try:
                    int(args[1])
                except ValueError:
                    raise DslError("第 %d 行：log-window 秒数必须是整数" % lineno)
            if neg_scope:
                ln.neg_scope = True
            else:
                if not any(x.verb in ("action", "negative-control") for x in scene.lines):
                    raise DslError("第 %d 行：capture 之前必须先有 action（阶段乱序）" % lineno)
                phase = 4
        elif verb == "negative-control":
            if phase > 6:
                raise DslError("第 %d 行：negative-control 出现在阶段 %d 之后（阶段乱序）" % (lineno, phase))
            if len(args) < 2 or args[0] not in INPUT_ADAPTERS:
                raise DslError("第 %d 行：negative-control 需要 <适配器> <子动作...>" % lineno)
            neg_scope = True
            ln.neg_scope = True
            phase = 6
            scene.has_input = True
        elif verb == "assert":
            if len(args) < 1 or args[0] not in ASSERT_NAMES:
                raise DslError("第 %d 行：未知断言原语 %r" % (lineno, args[0] if args else ""))
            if args[0] == "exit_restore":
                if not restore_seen:
                    raise DslError("第 %d 行：assert exit_restore 必须在 restore 之后" % lineno)
                if phase != 8:
                    phase = 8
                elif phase == 8:
                    pass
            else:
                if neg_scope:
                    ln.neg_scope = True
                    scene.neg_asserts += 1
                    if phase > 6:
                        raise DslError("第 %d 行：assert 出现在 restore 之后（阶段乱序）" % lineno)
                else:
                    if phase > 5:
                        raise DslError("第 %d 行：assert 出现在阶段 %d 之后（阶段乱序）" % (lineno, phase))
                    phase = 5
            if "--tag" in args:
                idx = args.index("--tag")
                if idx + 1 < len(args):
                    ln.tag = args[idx + 1]
        elif verb == "restore":
            if phase > 7:
                raise DslError("第 %d 行：restore 出现在阶段 %d 之后（阶段乱序）" % (lineno, phase))
            if len(args) < 1:
                raise DslError("第 %d 行：restore 需要 restore-baseline 或 <适配器> teardown" % lineno)
            if args[0] == "restore-baseline":
                if len(args) != 1:
                    raise DslError("第 %d 行：restore restore-baseline 不带参数" % lineno)
            elif args[0] in ADAPTERS and len(args) >= 2:
                # restore <adapter> <args...>（如 `restore key-input act key 125`）或 teardown；
                # 恢复阶段写设备/注入同样受 --allow-input 门
                if args[1] != "teardown":
                    scene.has_input = True
            elif args[0] == "device-ctl" and len(args) >= 2:
                scene.has_input = True
            else:
                raise DslError("第 %d 行：restore 子命令未知 %r" % (lineno, args))
            restore_seen = True
            phase = 7
            neg_scope = False
        elif verb == "screen-teardown":
            # 收尾统一屏态终态（必须在 restore 之后）：
            #   screen-teardown blank     息屏（会话总线 ScreenSaver.SetActive true）+ 读回断言
            #   screen-teardown suspend   挂起 + suspend_stats 成功增量断言（可选分支）
            #   screen-teardown na <原因> 无 Linux 面板（host/QEMU/nested/Android）→ summary=N/A
            if not restore_seen:
                raise DslError("第 %d 行：screen-teardown 必须在 restore 之后（阶段乱序）" % lineno)
            if not args or args[0] not in ("blank", "auto", "suspend", "na"):
                raise DslError("第 %d 行：screen-teardown 需要 blank|suspend|na <原因>" % lineno)
            if args[0] == "na":
                if len(args) < 2 or not " ".join(args[1:]).strip():
                    raise DslError("第 %d 行：screen-teardown na 必须写清原因" % lineno)
            else:
                if len(args) != 1:
                    raise DslError("第 %d 行：screen-teardown %s 不带多余参数" % (lineno, args[0]))
                scene.has_input = True  # 熄屏/挂起是写设备动作，同样受 --allow-input 门
            if scene.screen_teardown is not None:
                raise DslError("第 %d 行：screen-teardown 只能写一次" % lineno)
            scene.screen_teardown = args[0]
            phase = 8
        else:
            raise DslError("第 %d 行：未知动词 %r" % (lineno, verb))
        scene.lines.append(ln)

    if not scene.fixture:
        raise DslError("缺少 fixture 声明")
    if not scene.layer:
        raise DslError("缺少 layer 声明（L0..L4）")
    assert_count = sum(1 for x in scene.lines if x.verb == "assert")
    if assert_count == 0:
        raise DslError("场景 0 断言（至少需要 1 条 assert）")
    if scene.layer != "L4":
        if not any(x.verb == "negative-control" for x in scene.lines):
            raise DslError("场景缺少 negative-control（非 L4 必填）")
        if scene.neg_asserts == 0:
            raise DslError("negative-control 之后缺少 assert（阴性对照断言）")
    if scene.screen_teardown is None:
        raise DslError("场景缺少 screen-teardown（收尾屏态终态：blank|suspend|na <原因>，必须在 restore 之后）")
    return scene


# ------------------------------------------------------------------ helpers

def utc_iso():
    return datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")


def utc_tag():
    return datetime.now(timezone.utc).strftime("%Y%m%dT%H%M%SZ")


def now_ms():
    return int(time.monotonic() * 1000)


def sha256_file(path):
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(1 << 16), b""):
            h.update(chunk)
    return h.hexdigest()


def shq(s):
    return "'" + str(s).replace("'", "'\\''") + "'"


class Settings:
    def __init__(self, env=None):
        e = env if env is not None else os.environ
        self.env = e
        self.root = ROOT
        self.fixture_root = Path(e.get("FIXTURE_ROOT", str(ROOT / "device/fixtures")))
        self.adapter_dir = Path(e.get("FIXTURE_ADAPTER_DIR", str(self.fixture_root / "adapters")))
        self.device_ctl = Path(e.get("FIXTURE_DEVICE_CTL", str(ROOT / "device/scripts/device-ctl")))
        self.assert_lib = Path(e.get("FIXTURE_ASSERT_LIB", str(self.fixture_root / "asserts/assert_lib.py")))
        self.act_timeout = float(e.get("FIXTURE_ACT_TIMEOUT", "15"))
        self.assert_timeout = float(e.get("FIXTURE_ASSERT_TIMEOUT", "30"))
        self.scene_timeout = float(e.get("FIXTURE_SCENE_TIMEOUT", "300"))
        self.max_fail = int(e.get("FIXTURE_MAX_FAIL", "1"))

    def adapter(self, name):
        real = ADAPTER_ALIASES.get(name, name)
        return self.adapter_dir / ("%s.sh" % real)

    def child_env(self, out, phase, subdir, allow_input, neg=False):
        e = dict(self.env)
        e.update({
            "FIXTURE_OUT": str(out) if out else "",
            "FIXTURE_ROOT": str(self.fixture_root),
            "FIXTURE_ADAPTER_DIR": str(self.adapter_dir),
            "FIXTURE_DEVICE_CTL": str(self.device_ctl),
            "FIXTURE_PHASE": phase,
            "FIXTURE_OUT_SUBDIR": subdir,
            "FIXTURE_DRY": "0",
            "ALLOW_INPUT": "1" if allow_input else "0",
            "FIXTURE_NEG": "1" if neg else "0",
            "ATSPI_PROBE": str(self.root / "phosh/ux/scripts/atspi-probe.sh"),
            "A11Y_CLICK": str(self.root / "phosh/ux/scripts/a11y-click.py"),
        })
        return e


class Outcome:
    def __init__(self, rc, out, err, timed_out=False):
        self.rc = rc
        self.out = out
        self.err = err
        self.timed_out = timed_out


def run_cmd(cmd, env, timeout, cwd):
    try:
        proc = subprocess.run([str(c) for c in cmd], cwd=str(cwd), env=env,
                              capture_output=True, text=True, timeout=timeout)
        return Outcome(proc.returncode, proc.stdout or "", proc.stderr or "")
    except subprocess.TimeoutExpired as exc:
        out = exc.stdout or ""
        err = exc.stderr or ""
        if isinstance(out, bytes):
            out = out.decode(errors="replace")
        if isinstance(err, bytes):
            err = err.decode(errors="replace")
        return Outcome(124, out, err + "\n[timeout %.1fs]" % timeout, timed_out=True)
    except FileNotFoundError as exc:
        return Outcome(127, "", "command not found: %s (%s)" % (cmd[0], exc))
    except Exception as exc:
        return Outcome(126, "", "exec error: %s" % exc)


# ------------------------------------------------------------------ command builders

def build_setup(scene_line, settings):
    args = scene_line.args
    target = args[0]
    rest = args[1:]
    if target == "device-ctl":
        return [str(settings.device_ctl)] + rest
    return [str(settings.adapter(target))] + rest


def build_action(scene_line, settings):
    adapter = scene_line.args[0]
    rest = scene_line.args[1:]
    return [str(settings.adapter(adapter)), "act"] + rest


def build_restore(scene_line, settings, baseline_name):
    args = scene_line.args
    if args[0] == "restore-baseline":
        return [str(settings.adapter("observe")), "readback", baseline_name]
    if args[0] == "device-ctl":
        return [str(settings.device_ctl)] + args[1:]
    return [str(settings.adapter(args[0]))] + args[1:]


class Plan:
    """把一条 DSL 行映射为具体命令 + 期望证据文件。"""
    def __init__(self, cmd, phase, subdir, expect=None, expect_stdout=False, is_observe=False):
        self.cmd = cmd
        self.phase = phase
        self.subdir = subdir
        self.expect = expect      # 期望落盘的证据文件（相对 OUT）
        self.expect_stdout = expect_stdout
        self.is_observe = is_observe


def build_baseline_or_capture(scene_line, settings, out, phase_name):
    verb = scene_line.verb
    sub = scene_line.args[0]
    rest = scene_line.args[1:]
    obs = str(settings.adapter("observe"))
    if sub == "frame":
        name = rest[0]
        expect = ("effects/baseline-%s.png" % name) if phase_name == "baseline" \
            else ("effects/capture-%s.png" % name)
        return Plan([obs, "frame", name], phase_name, "effects", expect=expect, is_observe=True)
    if sub == "a11y-dump":
        expect = ("effects/baseline-a11y-dump.txt" if phase_name == "baseline"
                  else "effects/capture-a11y-dump.txt")
        return Plan([obs, "a11y-dump"] + rest, phase_name, "effects",
                    expect=expect, expect_stdout=True, is_observe=True)
    if sub == "readback":
        name = rest[0] if rest else "readback"
        if phase_name == "baseline":
            expect = "restore/baseline-%s.txt" % name
        else:
            expect = "effects/readback-%s.txt" % name
        return Plan([obs, "readback", name], phase_name, "effects", expect=expect, is_observe=True)
    if sub == "log-window":
        return Plan([obs, "log-window", rest[0]], phase_name, "effects",
                    expect="effects/log-window.txt", expect_stdout=True, is_observe=True)
    if sub == "screencap":
        name = rest[0] if rest else "screen"
        return Plan([obs, "screencap", name], phase_name, "effects",
                    expect="effects/screen-%s.png" % name, is_observe=True)
    if sub == "record":
        return Plan([obs, "record"] + rest, phase_name, "effects", is_observe=True)
    if verb == "baseline" and sub == "capture":
        # baseline capture <k>：按 readback 处理（兼容草案 baseline capture 写法）
        name = rest[0] if rest else "readback"
        return Plan([obs, "readback", name], "baseline", "effects",
                    expect="restore/baseline-%s.txt" % name, is_observe=True)
    raise DslError("第 %d 行：不支持的 %s %s" % (scene_line.lineno, verb, sub))


# ------------------------------------------------------------------ execution

class RunState:
    def __init__(self, settings, scene, out, tag, allow_input, dry_run, layer, max_fail):
        self.settings = settings
        self.scene = scene
        self.out = Path(out) if out else None
        self.tag = tag
        self.allow_input = allow_input
        self.dry_run = dry_run
        self.layer = layer
        self.max_fail = max_fail
        self.status = "PASS"
        self.exit_code = 0
        self.stop_reason = "none"
        self.asserts_total = 0
        self.asserts_pass = 0
        self.asserts_fail = 0
        self.asserts_skip = 0
        self.asserts_blocked = 0
        self.neg_asserts = 0
        self.neg_fail = 0
        self.neg_blocked = 0
        self.neg_skip = 0
        self.assert_rows = []
        self.neg_rows = []
        self.aborted = False
        self.hard_blocked = False
        self.blocked_reason = None
        self.action_fail = None
        self.restore_failed = False
        self.restore_reason = None
        self.restore_label = "NOT_RUN"
        self.exit_restore_ran = False
        self.exit_restore_failed = False
        self.screen_teardown = "NOT_RUN"
        self.screen_teardown_reason = ""
        self.baseline_readback_name = "readback"
        self.settle_seconds = 0.0
        self.t0 = time.monotonic()
        self.evidence_seq = 0
        self.log_seq = 0

    def elapsed(self):
        return time.monotonic() - self.t0

    def log(self, text):
        if self.out is None:
            return
        logs = self.out / "logs"
        logs.mkdir(parents=True, exist_ok=True)
        with open(logs / "cmd.log", "a") as f:
            f.write("[%s] %s\n" % (utc_iso(), text))

    def write_evidence_capture(self, rel, text, append=False):
        if self.out is None or not rel:
            return
        p = self.out / rel
        p.parent.mkdir(parents=True, exist_ok=True)
        mode = "a" if append else "w"
        with open(p, mode) as f:
            f.write(text)


def expect_file(state, rel):
    return state.out / rel if state.out else None


def run_observe(state, plan):
    """执行 baseline/capture 的 observe 命令，写日志与期望证据文件。"""
    s = state.settings
    env = s.child_env(state.out, plan.phase, plan.subdir, state.allow_input)
    state.log("run: %s" % " ".join(shq(c) for c in plan.cmd))
    res = run_cmd(plan.cmd, env, s.act_timeout, s.root)
    state.log("rc=%s cmd=%s" % (res.rc, plan.cmd[0]))
    state.log_seq += 1
    logf = "logs/observe-%d.log" % state.log_seq
    state.write_evidence_capture(logf, "$ %s\nrc=%d\n--stdout--\n%s\n--stderr--\n%s\n" % (
        " ".join(plan.cmd), res.rc, res.out, res.err))
    if plan.expect and state.out is not None:
        ep = state.out / plan.expect
        if not ep.is_file() and res.out.strip():
            ep.parent.mkdir(parents=True, exist_ok=True)
            ep.write_text(res.out)
    return res


def run_action(state, line):
    s = state.settings
    neg = line.neg_scope or line.verb == "negative-control"
    subdir = "negative" if neg else "inputs"
    phase = "negative-control" if neg else "action"
    cmd = build_action(line, s)
    env = s.child_env(state.out, phase, subdir, state.allow_input, neg=neg)
    state.log("run: %s" % " ".join(shq(c) for c in cmd))
    res = run_cmd(cmd, env, s.act_timeout, s.root)
    state.log("rc=%s cmd=%s" % (res.rc, cmd[0]))
    state.log_seq += 1
    state.write_evidence_capture("logs/%s-%d.log" % (phase, state.log_seq),
                                 "$ %s\nrc=%d\n--stdout--\n%s\n--stderr--\n%s\n" % (
                                     " ".join(cmd), res.rc, res.out, res.err))
    return res


def run_assert(state, line):
    s = state.settings
    args = line.args
    name = args[0]
    neg = line.neg_scope or (line.tag == "neg")
    cmd = [sys.executable, str(s.assert_lib)] + args
    env = s.child_env(state.out, "assert", "negative" if neg else "effects",
                      state.allow_input, neg=neg)
    env["FIXTURE_EVIDENCE_DIR"] = str((state.out / ("negative" if neg else "effects")) if state.out else "")
    state.log("run: %s" % " ".join(shq(c) for c in cmd))
    res = run_cmd(cmd, env, s.assert_timeout, s.root)
    state.log("rc=%s assert=%s" % (res.rc, name))
    state.evidence_seq += 1
    rel = "%s/assert-%d-%s.txt" % ("negative" if neg else "effects", state.evidence_seq, name)
    state.write_evidence_capture(rel, "$ %s\nrc=%d\n--stdout--\n%s\n--stderr--\n%s\n" % (
        " ".join(cmd), res.rc, res.out, res.err))

    # 统计
    if line.tag:
        status = {0: "PASS", 1: "FAIL", 4: "BLOCKED", 5: "SKIP"}.get(res.rc, "FAIL")
    else:
        status = {0: "PASS", 1: "FAIL", 4: "BLOCKED", 5: "SKIP"}.get(res.rc, "FAIL")
    kv = []
    for ln in res.out.splitlines():
        if "=" in ln and not ln.startswith("$"):
            kv.append(ln.strip())
    kv_s = " ".join(kv)[:400].replace("\t", " ")
    arg_s = " ".join(args[1:])[:160].replace("\t", " ")
    row = ["assert", str(state.asserts_total + 1), name, status, kv_s,
           arg_s, "neg=1" if neg else "neg=0"]
    state.assert_rows.append(row)
    if neg:
        state.neg_asserts += 1
        state.neg_rows.append(row)
        if res.rc == 1:
            state.neg_fail += 1
        elif res.rc == 4:
            state.neg_blocked += 1
        elif res.rc == 5:
            state.neg_skip += 1
    state.asserts_total += 1
    if res.rc == 0:
        state.asserts_pass += 1
    elif res.rc == 1:
        state.asserts_fail += 1
    elif res.rc == 4:
        state.asserts_blocked += 1
    elif res.rc == 5:
        state.asserts_skip += 1
    else:
        state.asserts_fail += 1

    if name == "exit_restore":
        state.exit_restore_ran = True
        if res.rc != 0:
            state.exit_restore_failed = True
            state.restore_failed = True
            state.restore_reason = "exit_restore_rc%d" % res.rc
            state.restore_label = "RESTORE_FAIL(%s)" % state.restore_reason
            state.aborted = True
        else:
            state.restore_label = "BASELINE_MATCH"
        return res

    if res.rc == 1:
        if line.tag or state.asserts_fail >= state.max_fail:
            state.aborted = True
        if state.stop_reason == "none":
            state.stop_reason = "FAIL:assert_%s%s" % (name, "(neg)" if neg else "")
    elif res.rc == 4:
        state.blocked_reason = "assert_%s_blocked" % name
        state.aborted = True
    return res


def run_restore(state, line):
    s = state.settings
    if line.args[0] == "restore-baseline":
        cmd = build_restore(line, s, state.baseline_readback_name)
        plan = Plan(cmd, "restore", "restore",
                    expect="restore/restore-%s.txt" % state.baseline_readback_name,
                    is_observe=True)
        res = run_observe(state, plan)
        if res.rc != 0 or not (state.out / plan.expect).is_file():
            state.restore_failed = True
            state.restore_reason = "restore_readback_rc%d" % res.rc
            state.restore_label = "RESTORE_FAIL(%s)" % state.restore_reason
            state.aborted = True
        return res
    # adapter teardown
    cmd = build_restore(line, s, state.baseline_readback_name)
    env = s.child_env(state.out, "restore", "restore", state.allow_input)
    state.log("run: %s" % " ".join(shq(c) for c in cmd))
    res = run_cmd(cmd, env, s.act_timeout, s.root)
    state.log("rc=%s restore=%s" % (res.rc, "-".join(line.args[:2])))
    state.log_seq += 1
    state.write_evidence_capture("restore/restore-%s.log" % "-".join(line.args[:2]),
                                 "$ %s\nrc=%d\n--stdout--\n%s\n--stderr--\n%s\n" % (
                                     " ".join(cmd), res.rc, res.out, res.err))
    if res.rc != 0:
        state.restore_failed = True
        state.restore_reason = "teardown_%s_rc%d" % (line.args[0], res.rc)
        state.restore_label = "RESTORE_FAIL(%s)" % state.restore_reason
        state.aborted = True
    return res


def run_screen_teardown(state, line):
    """收尾统一屏态终态（restore 之后）：blank/suspend 走 adapter + display_off 读回断言；
    na 仅记录原因（无 Linux 面板：host/QEMU/nested/Android）。"""
    s = state.settings
    mode = line.args[0]
    if mode == "na":
        state.screen_teardown = "N/A"
        state.screen_teardown_reason = " ".join(line.args[1:]).strip()
        state.log("screen-teardown na reason=%s" % state.screen_teardown_reason)
        return None
    if mode in ("blank", "auto"):
        sub = "blank"
        assert_args = ["display_off", "--file", "restore/screen-teardown.txt"]
    else:
        sub = "suspend"
        assert_args = ["display_off", "--file", "restore/screen-teardown.txt", "--mode", "suspend"]
    cmd = [str(s.adapter("screen")), sub]
    env = s.child_env(state.out, "restore", "restore", state.allow_input)
    state.log("run: %s" % " ".join(shq(c) for c in cmd))
    res = run_cmd(cmd, env, s.act_timeout, s.root)
    state.log("rc=%s screen-teardown=%s" % (res.rc, sub))
    state.log_seq += 1
    state.write_evidence_capture(
        "logs/screen-teardown-%d.log" % state.log_seq,
        "$ %s\nrc=%d\n--stdout--\n%s\n--stderr--\n%s\n" % (
            " ".join(cmd), res.rc, res.out, res.err))
    if res.rc != 0:
        if res.rc == 4:
            state.screen_teardown = "BLOCKED"
            state.screen_teardown_reason = "adapter_%s_rc4" % sub
            if state.blocked_reason is None:
                state.blocked_reason = "screen_teardown_rc4"
            if state.stop_reason == "none":
                state.stop_reason = "BLOCKED:screen_teardown"
        else:
            state.screen_teardown = "FAIL"
            state.screen_teardown_reason = "adapter_%s_rc%d" % (sub, res.rc)
            state.action_fail = "screen_teardown"
            if state.stop_reason == "none":
                state.stop_reason = "FAIL:screen_teardown_rc%d" % res.rc
        state.aborted = True
        return res
    fake = Line(line.lineno, "assert", assert_args,
                "screen-teardown -> assert " + " ".join(assert_args))
    res2 = run_assert(state, fake)
    state.screen_teardown = {0: "PASS", 1: "FAIL", 4: "BLOCKED", 5: "SKIP"}.get(res2.rc, "FAIL")
    if res2.rc not in (0, 5):
        state.screen_teardown_reason = "display_off_rc%d" % res2.rc
    return res2


def execute(scene, state):
    s = state.settings
    out = state.out
    if out is not None:
        for d in ("inputs", "effects", "negative", "restore", "logs"):
            (out / d).mkdir(parents=True, exist_ok=True)
        (out / "scene.txt").write_text(scene.text)
    deadline = state.t0 + s.scene_timeout
    iport_phase = 0
    for line in scene.lines:
        if line.verb in ("fixture", "layer"):
            continue
        if state.hard_blocked:
            break
        # 失败停手：仍执行 restore 与 exit_restore；screen-teardown 也必须跑（不能把屏留在亮态）
        is_post_restore_assert = (line.verb == "assert" and line.args and line.args[0] == "exit_restore")
        is_screen_teardown = (line.verb == "screen-teardown")
        if state.aborted and line.verb != "restore" and not is_post_restore_assert and not is_screen_teardown:
            continue
        if time.monotonic() > deadline and not is_screen_teardown:
            state.aborted = True
            state.action_fail = "scene_timeout"
            if state.stop_reason == "none":
                state.stop_reason = "FAIL:scene_timeout(%.0fs)" % s.scene_timeout
            continue

        if line.verb == "setup":
            cmd = build_setup(line, s)
            env = s.child_env(out, "setup", "logs", state.allow_input)
            state.log("run: %s" % " ".join(shq(c) for c in cmd))
            res = run_cmd(cmd, env, s.act_timeout, s.root)
            state.log("rc=%s setup=%s" % (res.rc, cmd[0]))
            state.log_seq += 1
            state.write_evidence_capture("logs/setup-%d.log" % state.log_seq,
                                         "$ %s\nrc=%d\n--stdout--\n%s\n--stderr--\n%s\n" % (
                                             " ".join(cmd), res.rc, res.out, res.err))
            if res.rc != 0:
                state.hard_blocked = True
                state.blocked_reason = "setup_rc%d" % res.rc
                state.stop_reason = "BLOCKED:setup_rc%d" % res.rc
        elif line.verb == "baseline":
            plan = build_baseline_or_capture(line, s, out, "baseline")
            res = run_observe(state, plan)
            if line.args[0] == "readback":
                state.baseline_readback_name = line.args[1] if len(line.args) > 1 else "readback"
            if line.args[0] == "capture":
                state.baseline_readback_name = line.args[1] if len(line.args) > 1 else "readback"
            if res.rc != 0 or (plan.expect and not (out / plan.expect).is_file()):
                state.hard_blocked = True
                state.blocked_reason = "baseline_%s_failed" % line.args[0]
                state.stop_reason = "BLOCKED:baseline_%s" % line.args[0]
        elif line.verb == "capture":
            plan = build_baseline_or_capture(line, s, out, "capture")
            res = run_observe(state, plan)
            if res.rc != 0:
                state.action_fail = "capture_%s" % line.args[0]
                if state.stop_reason == "none":
                    state.stop_reason = "FAIL:capture_%s" % line.args[0]
                state.aborted = True
        elif line.verb == "settle":
            secs = float(line.args[0])
            t = time.monotonic()
            if secs > 0:
                time.sleep(secs)
            state.settle_seconds += max(0.0, time.monotonic() - t)
            state.log("settle %.3fs" % secs)
        elif line.verb in ("action", "negative-control"):
            res = run_action(state, line)
            if res.rc != 0:
                if res.rc == 4 or res.rc == 3:
                    state.blocked_reason = "action_%s_rc%d" % (line.args[0], res.rc)
                    if state.stop_reason == "none":
                        state.stop_reason = "BLOCKED:action_%s_rc%d" % (line.args[0], res.rc)
                else:
                    state.action_fail = line.verb
                    if state.stop_reason == "none":
                        state.stop_reason = "FAIL:action_%s_rc%d" % (line.args[0], res.rc)
                state.aborted = True
        elif line.verb == "assert":
            run_assert(state, line)
        elif line.verb == "restore":
            run_restore(state, line)
        elif line.verb == "screen-teardown":
            run_screen_teardown(state, line)


def compute_five_pieces(state, neg_status):
    out = state.out
    res = {}
    if out is None:
        return {k: "missing" for k in ("inputs", "effects", "negative", "restore", "evidence_dir")}, False

    def has_file(sub, prefix=None, exclude_prefix=None, require_nonempty=True):
        d = out / sub
        if not d.is_dir():
            return False
        for p in sorted(d.rglob("*")):
            if not p.is_file():
                continue
            if prefix and not p.name.startswith(prefix):
                continue
            if exclude_prefix and p.name.startswith(exclude_prefix):
                continue
            if require_nonempty and p.stat().st_size <= 0:
                continue
            return True
        return False

    res["inputs"] = "ok" if has_file("inputs") else "missing"
    res["effects"] = "ok" if has_file("effects") else "missing"
    # negative：必须含 negative-control 动作本身的投递证据（assert-*.txt 只是判据输出，不算）
    neg_ok = has_file("negative", exclude_prefix="assert-") and neg_status != "MISSING"
    res["negative"] = "ok" if neg_ok else "missing"
    res["restore"] = "ok" if (has_file("restore") and has_file("restore", prefix="restore")) else "missing"
    res["evidence_dir"] = "ok" if (out.is_dir() and (out / "scene.txt").is_file()) else "missing"
    all_ok = all(v == "ok" for v in res.values())
    return res, all_ok


def neg_control_status(state):
    if state.neg_asserts == 0:
        return "MISSING"
    if state.neg_fail > 0 or state.neg_blocked > 0:
        return "FAIL"
    return "PASS"


def finalize(scene, state):
    st = state
    if st.hard_blocked:
        st.status = "BLOCKED"
        st.exit_code = 4
        if st.stop_reason == "none":
            st.stop_reason = "BLOCKED:%s" % (st.blocked_reason or "setup")
    else:
        if scene.layer != "L4" and not st.exit_restore_ran:
            st.restore_failed = True
            st.restore_reason = "exit_restore_not_run"
            st.restore_label = "RESTORE_FAIL(%s)" % st.restore_reason
        if st.restore_failed:
            st.status = "FAIL"
            st.exit_code = 1
            st.stop_reason = "RESTORE_FAIL(%s)" % (st.restore_reason or "unknown")
            if st.restore_label == "NOT_RUN":
                st.restore_label = "RESTORE_FAIL"
        elif st.action_fail or st.asserts_fail > 0:
            st.status = "FAIL"
            st.exit_code = 1
            if st.stop_reason == "none":
                st.stop_reason = "FAIL:assert"
        elif st.blocked_reason or st.asserts_blocked > 0:
            st.status = "BLOCKED"
            st.exit_code = 4
            if st.stop_reason == "none":
                st.stop_reason = "BLOCKED:%s" % (st.blocked_reason or "assert_blocked")
        elif st.asserts_total > 0 and st.asserts_pass == 0 and st.asserts_skip == st.asserts_total:
            st.status = "SKIP"
            st.exit_code = 5
            st.stop_reason = "SKIP:all_asserts_skipped"
        else:
            st.status = "PASS"
            st.exit_code = 0
            st.stop_reason = "none"
    neg_status = neg_control_status(st)
    if st.status == "PASS" and st.screen_teardown not in ("PASS", "N/A"):
        st.status = "FAIL"
        st.exit_code = 1
        st.stop_reason = "SCREEN_TEARDOWN_%s" % (st.screen_teardown or "NOT_RUN")
    pieces, all_ok = compute_five_pieces(st, neg_status)
    st.five_pieces = pieces
    if st.status == "PASS" and not all_ok:
        missing = [k for k, v in pieces.items() if v != "ok"]
        st.status = "FAIL"
        st.exit_code = 1
        st.stop_reason = "FIVE_PIECES_MISSING(%s)" % ",".join(missing)
    if st.status == "PASS" and neg_status != "PASS":
        st.status = "FAIL"
        st.exit_code = 1
        st.stop_reason = "NEGATIVE_CONTROL_%s" % neg_status
    return neg_status


def labels_for(layer):
    if layer == "L4":
        return "human-only", "not-executed"
    if layer == "L3":
        return "hil-not-executed", "not-executed"
    return "unverified", "not-executed"


def write_outputs(scene, state, tag, neg_status, force_status=None, force_rc=None, reason=None):
    out = state.out
    if out is None:
        return
    for d in ("inputs", "effects", "negative", "restore", "logs"):
        (out / d).mkdir(parents=True, exist_ok=True)
    layer = state.layer
    if layer not in LAYERS:
        raise DslError("内部错误：无有效 layer，拒写 summary")
    pr, hil = labels_for(layer)
    status = force_status if force_status is not None else state.status
    rc = force_rc if force_rc is not None else state.exit_code
    stop_reason = reason if reason is not None else state.stop_reason
    utc = utc_iso()
    pieces = getattr(state, "five_pieces", None) or {k: "missing" for k in
                                                     ("inputs", "effects", "negative", "restore", "evidence_dir")}
    pieces_s = " ".join("%s:%s" % (k, pieces.get(k, "missing"))
                        for k in ("inputs", "effects", "negative", "restore", "evidence_dir"))
    try:
        ev_dir = os.path.relpath(str(out), str(ROOT))
    except Exception:
        ev_dir = str(out)
    lines = [
        "fixture=%s" % scene.fixture,
        "utc=%s" % utc,
        "tag=%s" % tag,
        "status=%s" % status,
        "layer=%s" % layer,
        "layers_observed=%s" % layer,
        "physical_residual=%s" % pr,
        "hil=%s" % hil,
        "exit_code=%d" % rc,
        "asserts_total=%d" % state.asserts_total,
        "asserts_pass=%d" % state.asserts_pass,
        "asserts_fail=%d" % state.asserts_fail,
        "asserts_skip=%d" % state.asserts_skip,
        "asserts_blocked=%d" % state.asserts_blocked,
        "negative_control=%s" % neg_status,
        "five_pieces=%s" % pieces_s,
        "restore=%s" % state.restore_label,
        "screen_teardown=%s" % (state.screen_teardown or "NOT_RUN"),
    ]
    if state.screen_teardown_reason:
        lines.append("screen_teardown_reason=%s" % state.screen_teardown_reason)
    lines += [
        "settle_seconds=%.3f" % state.settle_seconds,
        "stop_reason=%s" % stop_reason,
        "evidence_dir=%s" % ev_dir,
    ]
    for row in state.assert_rows:
        lines.append("\t".join(row))
    if layer in ("L0", "L1", "L2"):
        lines.append("residual=物理触摸控制器/真实压力: HIL 未执行 (L3)")
        lines.append("residual=传感器 SSC/音频 codec 模拟通路: 未上机 (L1 假源不覆盖)")
    elif layer == "L3":
        lines.append("residual=物理通路: hil-not-executed（HIL 未执行）")
    else:
        lines.append("residual=主观项（手感/观感/听感）: human-only")
    (out / "summary.txt").write_text("\n".join(lines) + "\n")

    # MANIFEST.tsv + SHA256SUMS.txt (自证)
    files = []
    for p in sorted(out.rglob("*")):
        if not p.is_file():
            continue
        if p.name in ("MANIFEST.tsv", "SHA256SUMS.txt"):
            continue
        files.append(p)
    manifest = ["idx\tcategory\tname\tutc\telapsed_ms\tsha256\tbytes\tfile"]
    for i, p in enumerate(files, 1):
        rel = p.relative_to(out)
        cat = rel.parts[0] if len(rel.parts) > 1 else "root"
        manifest.append("\t".join([
            str(i), cat, p.name, utc, "0", sha256_file(p), str(p.stat().st_size), str(rel)]))
    (out / "MANIFEST.tsv").write_text("\n".join(manifest) + "\n")
    sums = []
    for p in sorted(out.rglob("*")):
        if not p.is_file() or p.name == "SHA256SUMS.txt":
            continue
        sums.append("%s  %s" % (sha256_file(p), p.relative_to(out)))
    (out / "SHA256SUMS.txt").write_text("\n".join(sums) + "\n")


def dry_run_scene(scene, settings, tag, out):
    layer = scene.layer
    print("[dry-run] scene=%s fixture=%s layer=%s tag=%s" % (scene.path, scene.fixture, layer, tag))
    print("[dry-run] 证据目录将落 %s（本次不建目录、不执行、不连设备）" % out)
    for line in scene.lines:
        if line.verb in ("fixture", "layer"):
            continue
        if line.verb == "setup":
            cmd = build_setup(line, settings)
            print("[dry-run] setup   => %s" % " ".join(shq(c) for c in cmd))
        elif line.verb in ("baseline", "capture"):
            plan = build_baseline_or_capture(line, settings, out,
                                             "baseline" if line.verb == "baseline" else "capture")
            print("[dry-run] %-8s => %s  # expect=%s" % (line.verb, " ".join(shq(c) for c in plan.cmd),
                                                         plan.expect or ""))
        elif line.verb == "action":
            cmd = build_action(line, settings)
            print("[dry-run] action  => %s" % " ".join(shq(c) for c in cmd))
        elif line.verb == "negative-control":
            cmd = build_action(line, settings)
            print("[dry-run] negative-control => %s" % " ".join(shq(c) for c in cmd))
        elif line.verb == "settle":
            print("[dry-run] settle  => sleep %s" % line.args[0])
        elif line.verb == "assert":
            cmd = [sys.executable, str(settings.assert_lib)] + line.args
            print("[dry-run] assert  => %s" % " ".join(shq(c) for c in cmd))
        elif line.verb == "restore":
            cmd = build_restore(line, settings, "readback")
            print("[dry-run] restore => %s" % " ".join(shq(c) for c in cmd))
        elif line.verb == "screen-teardown":
            if line.args[0] == "na":
                print("[dry-run] screen-teardown => na (%s)" % " ".join(line.args[1:]))
            else:
                sub = "blank" if line.args[0] in ("blank", "auto") else "suspend"
                scmd = [str(settings.adapter("screen")), sub]
                acmd = [sys.executable, str(settings.assert_lib), "display_off",
                        "--file", "restore/screen-teardown.txt"]
                if sub == "suspend":
                    acmd += ["--mode", "suspend"]
                print("[dry-run] screen-teardown => %s ; %s" % (
                    " ".join(shq(c) for c in scmd), " ".join(shq(c) for c in acmd)))
    return 0


def run_scene(path, opts):
    settings = Settings()
    try:
        scene = parse_scene(path)
    except DslError as exc:
        print("fixture-run: DSL error: %s" % exc, file=sys.stderr)
        return 2
    layer = scene.layer
    if opts.get("layer"):
        if opts["layer"] not in LAYERS:
            print("fixture-run: --layer 必须是 L0..L4（收到 %r）" % opts["layer"], file=sys.stderr)
            return 2
        layer = opts["layer"]
    tag = opts.get("tag") or scene.fixture
    out_s = opts.get("out")
    if not out_s:
        base_out = os.environ.get("FIXTURE_OUT") or str(
            ROOT / "device/reports/artifacts/%s-%s" % (scene.fixture, utc_tag()))
        out_s = base_out
    out = Path(out_s).resolve()
    allow_input = bool(opts.get("allow_input"))
    dry = bool(opts.get("dry_run"))
    max_fail = opts.get("max_fail")
    if max_fail is not None:
        try:
            max_fail = int(max_fail)
        except ValueError:
            print("fixture-run: --max-fail 必须是整数", file=sys.stderr)
            return 2
    else:
        max_fail = settings.max_fail

    state = RunState(settings, scene, out, tag, allow_input, dry, layer, max_fail)

    if opts.get("blocked_reason"):
        state.status = "BLOCKED"
        state.exit_code = 4
        state.stop_reason = "BLOCKED:%s" % opts["blocked_reason"]
        write_outputs(scene, state, tag, "MISSING",
                      force_status="BLOCKED", force_rc=4,
                      reason="BLOCKED:%s" % opts["blocked_reason"])
        print("fixture-run: status=BLOCKED exit=4 reason=%s" % opts["blocked_reason"])
        return 4

    if dry:
        return dry_run_scene(scene, settings, tag, out)

    if scene.has_input and not allow_input:
        # 零设备访问：先写 BLOCKED summary 后直接返回 3，不调任何适配器。
        if out is not None:
            for d in ("inputs", "effects", "negative", "restore", "logs"):
                (out / d).mkdir(parents=True, exist_ok=True)
            (out / "scene.txt").write_text(scene.text)
        state.five_pieces = {k: "missing" for k in
                             ("inputs", "effects", "negative", "restore", "evidence_dir")}
        state.stop_reason = "BLOCKED:needs--allow-input"
        write_outputs(scene, state, tag, "MISSING", force_status="BLOCKED", force_rc=3,
                      reason="BLOCKED:needs--allow-input")
        print("fixture-run: 场景含输入动作，需 --allow-input/--yes；未访问设备（rc=3）",
              file=sys.stderr)
        return 3

    execute(scene, state)
    neg_status = finalize(scene, state)
    write_outputs(scene, state, tag, neg_status)
    print("fixture-run: fixture=%s status=%s layer=%s exit=%d stop=%s" % (
        scene.fixture, state.status, state.layer, state.exit_code, state.stop_reason))
    print("fixture-run: evidence=%s" % out)
    return state.exit_code


def validate_only(paths):
    bad = 0
    for p in paths:
        try:
            scene = parse_scene(p)
            print("VALID  %s fixture=%s layer=%s asserts=%d" % (
                p, scene.fixture, scene.layer, sum(1 for x in scene.lines if x.verb == "assert")))
        except DslError as exc:
            print("INVALID %s: %s" % (p, exc), file=sys.stderr)
            bad += 1
    return 0 if bad == 0 else 2


# ------------------------------------------------------------------ selftest

def selftest():
    ok = bad = 0

    def chk(name, cond, extra=""):
        nonlocal ok, bad
        if cond:
            ok += 1
            print("PASS  %-46s %s" % (name, extra))
        else:
            bad += 1
            print("FAIL  %-46s %s" % (name, extra))

    print("== fixture_runner --selftest（桩适配器 + 合成证据，纯离线，不碰设备）==")
    with tempfile.TemporaryDirectory(prefix="fixture-runner-selftest.") as td:
        tmp = Path(td)
        stub_dir = tmp / "adapters"
        stub_dir.mkdir()
        bin_dir = tmp / "bin"
        bin_dir.mkdir()
        stub_ctl = bin_dir / "device-ctl"
        stub_ctl.write_text("""#!/bin/bash
[ -n "${STUB_SENTINEL:-}" ] && printf 'device-ctl %s\\n' "$*" >> "$STUB_SENTINEL"
case "${1:-}" in
  who) echo "stub who (host-only)"; exit 0;;
  *) echo "[stub-ctl] $*"; exit 0;;
esac
""")
        stub_ctl.chmod(0o755)

        stub_observe = stub_dir / "observe.sh"
        stub_observe.write_text("""#!/bin/bash
set -u
[ -n "${STUB_SENTINEL:-}" ] && printf 'observe %s\\n' "$*" >> "$STUB_SENTINEL"
P=${FIXTURE_PHASE:-capture}
OUT=${FIXTURE_OUT:-}
SUB=${FIXTURE_OUT_SUBDIR:-effects}
[ -z "$OUT" ] && { echo "stub observe: FIXTURE_OUT missing" >&2; exit 2; }
mkdir -p "$OUT/effects" "$OUT/restore" "$OUT/inputs" "$OUT/negative" "$OUT/logs"
case "${1:-}" in
  probe) echo "probe=ok"; exit 0;;
  readback)
    name=${2:-readback}
    if [ "$P" = baseline ]; then
      f="$OUT/restore/baseline-$name.txt"; tr=${STUB_BASE_TRANSFORM:-0}
    elif [ "$P" = restore ]; then
      f="$OUT/restore/restore-$name.txt"; tr=${STUB_RESTORE_TRANSFORM:-${STUB_BASE_TRANSFORM:-0}}
    else
      f="$OUT/effects/readback-$name.txt"; tr=${STUB_TRANSFORM:-${STUB_BASE_TRANSFORM:-0}}
    fi
    printf 'uname_r=stub\\ngeom=1904x3042\\ntransform=%s\\nscale=3.0\\noutputs=DSI-1\\nps_phoc=1\\n' "$tr" > "$f"
    cat "$f"; exit 0;;
  frame)
    name=${2:-frame}; f="$OUT/effects/${P}-${name}.png"; printf 'PNGSTUB\\n' > "$f"; echo "frame=$f"; exit 0;;
  log-window)
    f="$OUT/effects/log-window.txt"; printf '== source=journal ==\\nSOURCE_ABSENT journal\\n== source=dmesg ==\\n' > "$f"; echo "log=$f"; exit 0;;
  a11y-dump)
    f="$OUT/effects/${P}-a11y-dump.txt"; printf 'depth=0|app=phosh|role=frame|name=设置|actions=0\\n' > "$f"; cat "$f"; exit 0;;
  screencap) printf 'PNGSTUB\\n' > "$OUT/effects/screen-stub.png"; exit 0;;
  record) printf 'RAW' > "$OUT/effects/${2:-audio.raw}"; exit 0;;
  teardown) exit 0;;
  *) echo "stub observe: unknown $*" >&2; exit 2;;
esac
""")
        stub_observe.chmod(0o755)

        stub_touch = stub_dir / "touch.sh"
        stub_touch.write_text("""#!/bin/bash
set -u
[ -n "${STUB_SENTINEL:-}" ] && printf 'touch %s\\n' "$*" >> "$STUB_SENTINEL"
cmd=${1:-}; shift || true
OUT=${FIXTURE_OUT:-}
SUB=${FIXTURE_OUT_SUBDIR:-inputs}
case "$cmd" in
  probe)
    exit "${STUB_TOUCH_PROBE_RC:-0}";;
  act)
    if [ "${STUB_TOUCH_RC:-0}" != 0 ]; then echo "stub touch failure" >&2; exit "${STUB_TOUCH_RC}"; fi
    if [ -n "${STUB_LOCK_REPORT:-}" ] && [ -n "$OUT" ]; then
      busy=0
      flock -n "${DEVICE_LOCK:-/tmp/fixture-selftest-nolock}" true 2>/dev/null || busy=1
      nested=0
      if [ -n "${STUB_LIB_LOCK:-}" ]; then
        ( . "$STUB_LIB_LOCK"; device_lock_acquire ) || nested=$?
      fi
      printf 'held_env=%s\\nouter_lock_busy=%s\\nnested_rc=%s\\n' "${DEVICE_LOCK_HELD:-0}" "$busy" "$nested" > "$OUT/env-lock.txt"
    fi
    skip=0
    if [ "${STUB_NO_EVIDENCE_SUBDIR:-none}" = "$SUB" ]; then skip=1; fi
    if [ "$skip" = 0 ] && [ -n "$OUT" ]; then
      mkdir -p "$OUT/$SUB"
      n=$(ls "$OUT/$SUB"/touch-*.json 2>/dev/null | wc -l); n=$((n+1))
      printf '{"adapter":"touch","action":"%s","rc":0}\\n' "$*" > "$OUT/$SUB/touch-$n.json"
    fi
    echo "touch=ok action=$*"
    exit 0;;
  teardown) exit 0;;
  *) echo "stub touch: unknown $cmd" >&2; exit 2;;
esac
""")
        stub_touch.chmod(0o755)

        stub_screen = stub_dir / "screen.sh"
        stub_screen.write_text("""#!/bin/bash
set -u
[ -n "${STUB_SENTINEL:-}" ] && printf 'screen %s\\n' "$*" >> "$STUB_SENTINEL"
sub=${1:-}; OUT=${FIXTURE_OUT:-}
[ -z "$OUT" ] && { echo "stub screen: FIXTURE_OUT missing" >&2; exit 2; }
mkdir -p "$OUT/restore" "$OUT/logs" "$OUT/effects"
case "$sub" in
  blank)
    if [ "${STUB_SCREEN_RC:-0}" != 0 ]; then echo "stub screen: blocked" >&2; exit "${STUB_SCREEN_RC}"; fi
    dpms=${STUB_SCREEN_DPMS:-Off}; blp=${STUB_SCREEN_BLP:-4}
    printf 'drm_dpms=%s\\nbl_power=%s\\nfb_blank=4\\nactual_brightness=1024\\nblanked=%s\\nscreen_off=%s\\n' \\
      "$dpms" "$blp" "$([ "$dpms" = Off ] && echo 1 || echo 0)" "$([ "$dpms" = Off ] && echo 1 || echo 0)" \\
      > "$OUT/restore/screen-teardown.txt"
    echo "screen_teardown=OFF"; exit 0;;
  suspend)
    printf 'suspend_ok_before=0\\nsuspend_ok_after=1\\nsuspend_success_delta=1\\ndrm_dpms=On\\nbl_power=0\\n' \\
      > "$OUT/restore/screen-teardown.txt"
    echo "screen_teardown=SUSPENDED"; exit 0;;
  status) printf 'drm_dpms=On\\nbl_power=0\\nfb_blank=4\\n' > "$OUT/effects/screen-status.txt"; exit 0;;
  probe) echo "probe=ok"; exit 0;;
  teardown) exit 0;;
  *) echo "stub screen: unknown $sub" >&2; exit 2;;
esac
""")
        stub_screen.chmod(0o755)

        base_env = dict(os.environ)
        base_env.pop("DEVICE_LOCK_HELD", None)
        base_env.update({
            "FIXTURE_ADAPTER_DIR": str(stub_dir),
            "FIXTURE_DEVICE_CTL": str(stub_ctl),
            "FIXTURE_ROOT": str(ROOT / "device/fixtures"),
            "DEVICE_LOCK": str(tmp / "device.lock"),
            "LOCK_WAIT": "5",
        })

        good_scene = """fixture stub-ok
layer L1
setup observe probe
baseline readback
action touch tap 10 20
settle 0.01
capture readback
assert prop --key transform --eq 0
negative-control touch tap 1 1
assert prop --key transform --eq 0 --tag neg
restore restore-baseline
assert exit_restore
screen-teardown blank
"""

        def write_scene(name, text):
            p = tmp / ("%s.scene" % name)
            p.write_text(text)
            return p

        def run_case(name, scene_path, extra_args=None, extra_env=None, expect_rc=0,
                     out_name=None):
            out = tmp / (out_name or ("out-" + name))
            env = dict(base_env)
            if extra_env:
                env.update(extra_env)
            cmd = [sys.executable, str(Path(__file__)), str(scene_path),
                   "--out", str(out)] + (extra_args or [])
            proc = subprocess.run(cmd, env=env, capture_output=True, text=True, timeout=90)
            return proc, out

        # 1) 桩场景绿
        p_good = write_scene("good", good_scene)
        sent = tmp / "sentinel-ok"
        sent.write_text("")
        proc, out = run_case("ok", p_good, ["--allow-input"], {"STUB_SENTINEL": str(sent)})
        summary = (out / "summary.txt").read_text() if (out / "summary.txt").is_file() else ""
        chk("桩场景 PASS rc=0", proc.returncode == 0, "rc=%d %s" % (proc.returncode, proc.stderr.strip()[:80]))
        chk("summary 含 status=PASS 与标签", "status=PASS" in summary and "layer=L1" in summary
            and "physical_residual=unverified" in summary and "hil=not-executed" in summary)
        chk("summary 五件套全 ok", "five_pieces=inputs:ok effects:ok negative:ok restore:ok evidence_dir:ok" in summary)
        chk("summary 含 ASSERT 明细/阴性对照 PASS", "negative_control=PASS" in summary and "\tPASS\t" in summary)
        chk("summary screen_teardown=PASS", "screen_teardown=PASS" in summary)
        chk("SHA256SUMS/MANIFEST 存在", (out / "SHA256SUMS.txt").is_file() and (out / "MANIFEST.tsv").is_file())

        # 2) 断言失败 => rc1 FAIL，仍执行 restore
        proc, out = run_case("fail", p_good, ["--allow-input"], {"STUB_TRANSFORM": "90"})
        summary = (out / "summary.txt").read_text() if (out / "summary.txt").is_file() else ""
        chk("断言失败 rc=1 且 status=FAIL", proc.returncode == 1 and "status=FAIL" in summary,
            "rc=%d" % proc.returncode)
        chk("失败后仍执行 restore 读回", (out / "restore/restore-readback.txt").is_file(),
            "restore-readback=%s" % (out / "restore/restore-readback.txt").is_file())

        # 3) 恢复读回不一致 => RESTORE_FAIL rc1（即使断言绿）
        proc, out = run_case("restorefail", p_good, ["--allow-input"], {"STUB_RESTORE_TRANSFORM": "90"})
        summary = (out / "summary.txt").read_text() if (out / "summary.txt").is_file() else ""
        chk("恢复不一致 rc=1 RESTORE_FAIL",
            proc.returncode == 1 and "RESTORE_FAIL" in summary and "status=FAIL" in summary,
            "rc=%d" % proc.returncode)

        # 4) 五件套缺件门（negative 目录无文件）=> 不得 PASS
        proc, out = run_case("fivepieces", p_good, ["--allow-input"],
                             {"STUB_NO_EVIDENCE_SUBDIR": "negative"})
        summary = (out / "summary.txt").read_text() if (out / "summary.txt").is_file() else ""
        chk("五件套缺 negative 必红",
            proc.returncode == 1 and "negative:missing" in summary and "FIVE_PIECES_MISSING" in summary,
            "rc=%d" % proc.returncode)

        # 5) setup 失败 => BLOCKED rc4，不注入输入
        p_setup = write_scene("setupfail", """fixture stub-setup-fail
layer L1
setup touch probe
baseline readback
action touch tap 1 1
assert prop --key transform --eq 0
negative-control touch tap 1 1
assert prop --key transform --eq 0 --tag neg
restore restore-baseline
assert exit_restore
screen-teardown blank
""")
        sent = tmp / "sentinel-setup"
        sent.write_text("")
        proc, out = run_case("setupfail", p_setup, ["--allow-input"],
                             {"STUB_TOUCH_PROBE_RC": "4", "STUB_SENTINEL": str(sent)})
        summary = (out / "summary.txt").read_text() if (out / "summary.txt").is_file() else ""
        sent_text = sent.read_text()
        chk("setup 失败 BLOCKED rc=4", proc.returncode == 4 and "status=BLOCKED" in summary,
            "rc=%d" % proc.returncode)
        chk("setup 失败零输入注入", "touch act" not in sent_text, sent_text.replace("\n", " "))

        # 6) action 失败 => FAIL rc1（仍 restore）
        proc, out = run_case("actionfail", p_good, ["--allow-input"], {"STUB_TOUCH_RC": "1"})
        summary = (out / "summary.txt").read_text() if (out / "summary.txt").is_file() else ""
        chk("action 失败 rc=1", proc.returncode == 1 and "status=FAIL" in summary,
            "rc=%d" % proc.returncode)

        # 7) 缺 --allow-input => rc3 且零设备访问
        sent = tmp / "sentinel-confirm"
        sent.write_text("")
        proc, out = run_case("confirm", p_good, [], {"STUB_SENTINEL": str(sent)})
        summary = (out / "summary.txt").read_text() if (out / "summary.txt").is_file() else ""
        chk("缺 --allow-input rc=3", proc.returncode == 3 and "status=BLOCKED" in summary,
            "rc=%d" % proc.returncode)
        chk("rc=3 零设备访问（哨兵为空）", sent.read_text().strip() == "",
            "sentinel=%r" % sent.read_text()[:60])

        # 8) dry-run => rc0、不建证据目录、不执行
        sent = tmp / "sentinel-dry"
        sent.write_text("")
        proc, out = run_case("dry", p_good, ["--dry-run"], {"STUB_SENTINEL": str(sent)})
        chk("--dry-run rc=0 且打印计划",
            proc.returncode == 0 and "[dry-run]" in proc.stdout, "rc=%d" % proc.returncode)
        chk("--dry-run 不建证据目录不执行", not out.exists() and sent.read_text().strip() == "")

        # 9) DSL 负例必红 rc=2
        dsl_cases = [
            ("zero-assert", "fixture f\nlayer L1\nbaseline readback\naction touch tap 1 1\nnegative-control touch tap 1 1\nrestore restore-baseline\nscreen-teardown blank\n"),
            ("missing-layer", "fixture f\nsetup observe probe\nassert prop --key transform --eq 0\n"),
            ("unknown-verb", "fixture f\nlayer L1\nbogus x\nassert prop --key transform --eq 0\n"),
            ("out-of-order", "fixture f\nlayer L1\nbaseline readback\naction touch tap 1 1\nbaseline readback\nassert prop --key transform --eq 0\n"),
            ("missing-neg", "fixture f\nlayer L1\nbaseline readback\naction touch tap 1 1\nassert prop --key transform --eq 0\nrestore restore-baseline\nscreen-teardown blank\nassert exit_restore\n"),
            ("neg-no-assert", "fixture f\nlayer L1\nbaseline readback\naction touch tap 1 1\nnegative-control touch tap 1 1\nrestore restore-baseline\nassert exit_restore\nscreen-teardown blank\n"),
            ("missing-screen-teardown", "fixture f\nlayer L1\nbaseline readback\naction touch tap 1 1\nassert prop --key transform --eq 0\nnegative-control touch tap 1 1\nassert prop --key transform --eq 0 --tag neg\nrestore restore-baseline\nassert exit_restore\n"),
            ("screen-teardown-before-restore", "fixture f\nlayer L1\nbaseline readback\naction touch tap 1 1\nassert prop --key transform --eq 0\nnegative-control touch tap 1 1\nassert prop --key transform --eq 0 --tag neg\nscreen-teardown blank\nrestore restore-baseline\nassert exit_restore\n"),
            ("screen-teardown-na-no-reason", "fixture f\nlayer L1\nbaseline readback\naction touch tap 1 1\nassert prop --key transform --eq 0\nnegative-control touch tap 1 1\nassert prop --key transform --eq 0 --tag neg\nrestore restore-baseline\nassert exit_restore\nscreen-teardown na\n"),
        ]
        for nm, txt in dsl_cases:
            sp = write_scene(nm, txt)
            proc = subprocess.run([sys.executable, str(Path(__file__)), "--validate-only", str(sp)],
                                  env=base_env, capture_output=True, text=True, timeout=30)
            chk("DSL 负例 %s rc=2" % nm, proc.returncode == 2,
                proc.stderr.strip().splitlines()[-1][:70] if proc.stderr.strip() else "")

        # 10) validate-only 正例
        proc = subprocess.run([sys.executable, str(Path(__file__)), "--validate-only", str(p_good)],
                              env=base_env, capture_output=True, text=True, timeout=30)
        chk("validate-only 正例 rc=0", proc.returncode == 0 and "VALID" in proc.stdout)

        # 11) 锁继承：入口持锁 → 子进程继承 DEVICE_LOCK_HELD=1 且嵌套 acquire 不自锁
        sent = tmp / "sentinel-lock"
        sent.write_text("")
        out_lock = tmp / "out-lock"
        entry = ROOT / "device/scripts/fixture-run.sh"
        env_lock = dict(base_env)
        env_lock.update({
            "FIXTURE_OUT": str(out_lock),
            "STUB_SENTINEL": str(sent),
            "STUB_LOCK_REPORT": "1",
            "STUB_LIB_LOCK": str(ROOT / "device/scripts/lib-device-lock.sh"),
        })
        proc = subprocess.run(["bash", str(entry), str(p_good), "--allow-input"],
                              env=env_lock, capture_output=True, text=True, timeout=90)
        lock_rep = (out_lock / "env-lock.txt").read_text() if (out_lock / "env-lock.txt").is_file() else ""
        chk("入口+锁继承：子进程见 DEVICE_LOCK_HELD=1",
            proc.returncode == 0 and "held_env=1" in lock_rep,
            "rc=%d %s" % (proc.returncode, lock_rep.replace("\n", " ")))
        chk("入口+锁继承：运行中锁被外层持有",
            "outer_lock_busy=1" in lock_rep and "nested_rc=0" in lock_rep,
            lock_rep.replace("\n", " "))

        # 12) screen-teardown：N/A 带原因（纯 host/QEMU）与 adapter 失败必红
        p_na = write_scene("screen-na", """fixture stub-screen-na
layer L0
setup observe probe
baseline readback
action touch tap 1 1
assert prop --key transform --eq 0
negative-control touch tap 1 1
assert prop --key transform --eq 0 --tag neg
restore restore-baseline
assert exit_restore
screen-teardown na host-only QEMU（无 Linux 面板）
""")
        proc, out = run_case("screenna", p_na, ["--allow-input"])
        summary = (out / "summary.txt").read_text() if (out / "summary.txt").is_file() else ""
        chk("screen-teardown na ⇒ rc=0 且 summary=N/A+原因",
            proc.returncode == 0 and "screen_teardown=N/A" in summary
            and "screen_teardown_reason=host-only QEMU（无 Linux 面板）" in summary,
            "rc=%d %s" % (proc.returncode, [x for x in summary.splitlines() if "screen_teardown" in x]))
        proc, out = run_case("screenfail", p_good, ["--allow-input"],
                             {"STUB_SCREEN_DPMS": "On", "STUB_SCREEN_BLP": "0"})
        summary = (out / "summary.txt").read_text() if (out / "summary.txt").is_file() else ""
        chk("screen-teardown 屏仍亮 ⇒ rc=1 screen_teardown=FAIL",
            proc.returncode == 1 and "screen_teardown=FAIL" in summary,
            "rc=%d %s" % (proc.returncode, [x for x in summary.splitlines() if "screen_teardown" in x]))
        proc, out = run_case("screenblock", p_good, ["--allow-input"],
                             {"STUB_SCREEN_RC": "4"})
        summary = (out / "summary.txt").read_text() if (out / "summary.txt").is_file() else ""
        chk("screen-teardown adapter rc=4 ⇒ BLOCKED",
            proc.returncode == 4 and "status=BLOCKED" in summary and "screen_teardown=BLOCKED" in summary,
            "rc=%d %s" % (proc.returncode, [x for x in summary.splitlines() if "screen_teardown" in x]))

    total = ok + bad
    print("== fixture-run selftest %d/%d PASS ==" % (ok, total))
    return 0 if bad == 0 else 1


# ------------------------------------------------------------------ CLI

def parse_cli(argv):
    opts = {}
    scenes = []
    i = 0
    while i < len(argv):
        a = argv[i]
        if a in ("-h", "--help"):
            opts["help"] = True
        elif a == "--selftest":
            opts["selftest"] = True
        elif a == "--validate-only":
            opts["validate_only"] = True
        elif a == "--allow-input":
            opts["allow_input"] = True
        elif a == "--yes":
            opts["allow_input"] = True
        elif a == "--dry-run":
            opts["dry_run"] = True
        elif a in ("--out", "--tag", "--layer", "--max-fail", "--blocked-reason"):
            if i + 1 >= len(argv):
                raise DslError("%s 缺值" % a)
            opts[a[2:].replace("-", "_")] = argv[i + 1]
            i += 1
        elif a.startswith("--"):
            raise DslError("未知选项 %r" % a)
        else:
            scenes.append(a)
        i += 1
    return opts, scenes


def main(argv):
    if len(argv) < 2:
        print(HELP, file=sys.stderr)
        return 2
    try:
        opts, scenes = parse_cli(argv[1:])
    except DslError as exc:
        print("fixture-run: %s" % exc, file=sys.stderr)
        return 2
    if opts.get("help"):
        print(HELP)
        return 0
    if opts.get("selftest"):
        return selftest()
    if opts.get("validate_only"):
        if not scenes:
            print("fixture-run: --validate-only 需要至少一个场景文件", file=sys.stderr)
            return 2
        return validate_only(scenes)
    if len(scenes) != 1:
        print("fixture-run: 需要且只需要 1 个场景（收到 %d）" % len(scenes), file=sys.stderr)
        return 2
    return run_scene(scenes[0], opts)


if __name__ == "__main__":
    sys.exit(main(sys.argv))
