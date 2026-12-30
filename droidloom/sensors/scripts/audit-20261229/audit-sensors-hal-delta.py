#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""只读离线审计：sensors HAL 在 2026-12-28（droidloom 67→74 窗口）的 6 层差异。

用途
----
对照 r94/r95（2026-12-13）的 sensors HAL 交付契约与 2026-12-28 上机落盘读数，
逐层给出「已证实差异 / 回退值 / 未证实」判定。**纯读本地仓库文本与日志**：
不连设备、不调用 device-ctl、不挂载/改写任何镜像、不写仓库文件。

分层（--layer 可单选，缺省全跑）
--------------------------------
L1_registration  注册面：rc / VINTF 片段 + 2026-12-28 设备读数（devInitCheck / service list）
L2_image         镜像面：vendor.raw.img 体积/日期演变 + r95 注入件清单
L3_projection    cell.json 面：android_runtime_directories 投影是否在 recipe / cell.json
L4_socket        宿主 socket 面：路径 / 权限 / cell 内映射点
L5_hoststub      宿主桩面：unit 形态 + 该窗口设备侧状态读数有无
L6_samples       真样本与回退值面：r94 合成 / r95 真样本 / 本窗口无数据通路

用法
----
  python3 audit-sensors-hal-delta.py [--root <repo>] [--layer L1_registration]
                                     [--json] [--selftest]
退出码：0 = 审计完成（各层均给出判定）；2 = 输入缺失但审计仍输出；3 = 自测失败。
"""
import argparse
import json
import os
import re
import shutil
import sys
import tempfile

LAYERS = ["L1_registration", "L2_image", "L3_projection",
          "L4_socket", "L5_hoststub", "L6_samples"]

P_PATCH = "droidloom/sensors/patches/droidloom-sensors-hal-20261213"
P_ART67 = "droidloom/reports/artifacts/droidloom-74-upgrade-20261228"
P_ART74U = "droidloom/reports/artifacts/droidloom-74-userland-20261228"
P_RECIPE = "droidloom/external/dl-droidloom-67/cell-spec-arm64.json"
P_REDEPLOY = "droidloom/external/projects/armlinux-droidloom/reports/droidloom-67-redeploy-20261220.md"
P_PREFLIGHT = "droidloom/reports/droidloom-74-upgrade-preflight-20261228.md"

INJECTED = ["android.hardware.sensors-service", "droidloom-sensors.rc",
            "droidloom-sensors.xml", "libfmq.so", "liblog.so"]


def read(root, rel):
    p = os.path.join(root, rel)
    try:
        with open(p, "r", encoding="utf-8", errors="replace") as fh:
            return fh.read()
    except OSError:
        return None


def exists(root, rel):
    return os.path.exists(os.path.join(root, rel))


def grep(text, pattern, flags=0):
    return re.findall(pattern, text, flags) if text else []


# ---------------------------------------------------------------- 层判定

def layer_registration(root):
    rc = read(root, P_PATCH + "/payload/droidloom-sensors.rc")
    xml = read(root, P_PATCH + "/payload/droidloom-sensors.xml")
    before = read(root, P_ART67 + "/before-baseline.txt")
    after = read(root, P_ART67 + "/after-baseline.txt")
    audit = read(root, P_ART67 + "/05-backup-audit.txt")

    contract = {
        "rc_declares_iface": bool(rc and "interface aidl android.hardware.sensors.ISensors/default" in rc),
        "rc_service_bin": bool(rc and "/vendor/bin/hw/android.hardware.sensors-service" in rc),
        "vintf_fqname": bool(xml and "<fqname>ISensors/default</fqname>" in xml),
        "vintf_version": grep(xml, r"<version>(\d+)</version>"),
    }
    obs = {
        "before_no_sensors": bool(before and "No Sensors on the device" in before),
        "before_devinit_neg19": bool(before and "devInitCheck : -19" in before),
        "after_no_sensors": bool(after and "No Sensors on the device" in after),
        "after_devinit_neg19": bool(after and "devInitCheck : -19" in after),
        "service_list_has_isensors": grep(audit, r"android\.hardware\.sensors\.ISensors") != [],
        "service_list_has_framework": grep(audit, r"android\.frameworks\.sensorservice\.ISensorManager") != [],
        "service_list_has_sensorservice": grep(audit, r"\bsensorservice\b") != [],
    }
    if not (before and after):
        verdict = "unverified-no-artifact"
    elif obs["before_devinit_neg19"] and obs["after_devinit_neg19"] and not obs["service_list_has_isensors"]:
        verdict = "confirmed-absent-both-sides"
    else:
        verdict = "present-or-changed"
    return {
        "layer": "L1_registration",
        "contract": contract,
        "observed": obs,
        "verdict": verdict,
        "evidence": [P_PATCH + "/payload/droidloom-sensors.rc",
                     P_PATCH + "/payload/droidloom-sensors.xml",
                     P_ART67 + "/before-baseline.txt",
                     P_ART67 + "/after-baseline.txt",
                     P_ART67 + "/05-backup-audit.txt"],
    }


def _vendor_sizes(root):
    out = {}
    for tag, name in (("before", "before-baseline.txt"), ("after", "after-baseline.txt")):
        t = read(root, P_ART67 + "/" + name)
        m = grep(t, r"(\d{6,})\s+(?:\S+\s+){1,3}/usr/lib/droidloom/images/images/vendor\.raw\.img")
        out[tag] = int(m[0]) if m else None
    return out


def layer_image(root):
    sizes = _vendor_sizes(root)
    nlog = read(root, P_PATCH + "/narrow-decl.log")
    repack = read(root, P_PATCH + "/repack.sh")
    pre = read(root, P_PREFLIGHT)
    inj_present = [f for f in INJECTED if repack and f in repack]
    prev_img = read(root, P_PATCH + "/README.md")
    r95_sha = grep(nlog, r"([0-9a-f]{64})\s+\S*vendor-r95-sensors-narrow")
    base_sha = grep(prev_img, r"vendor\.raw\.img（基础镜像 = 设备现役 64 代，sha ([0-9a-f]{8})")
    obs = {
        "vendor_size_before": sizes.get("before"),
        "vendor_size_after": sizes.get("after"),
        "vendor_shrunk": (sizes.get("before") is not None and sizes.get("after") is not None
                          and sizes["after"] < sizes["before"]),
        "injected_files_in_repack": inj_present,
        "injected_file_count": len(inj_present),
        "r95_narrow_img_sha": r95_sha[0] if r95_sha else None,
        "r95_base_sha_prefix": base_sha[0] if base_sha else None,
        "preflight_74_vendor_bytes": (grep(pre, r"vendor\.raw\.img[^0-9]{0,20}(76\s?345\s?344|73 MiB)") or [None])[0],
        "injected_sha_vs_observed_sha_comparable": False,
    }
    if sizes.get("before") is None or sizes.get("after") is None:
        verdict = "unverified-no-artifact"
    elif len(inj_present) == 5 and sizes["after"] == 76345344:
        verdict = "official-images-both(74 shrink not causal; injected 5 files unverified by content)"
    else:
        verdict = "unexpected"
    return {
        "layer": "L2_image",
        "contract": {"injected_files": INJECTED, "baseline": "r95 注入 5 件入 vendor.raw.img（零改既有件）"},
        "observed": obs,
        "verdict": verdict,
        "evidence": [P_ART67 + "/before-baseline.txt", P_ART67 + "/after-baseline.txt",
                     P_PATCH + "/repack.sh", P_PATCH + "/narrow-decl.log"],
    }


def layer_projection(root):
    recipe = read(root, P_RECIPE)
    redeploy = read(root, P_REDEPLOY)
    script = read(root, P_PATCH + "/enable-sensors-projection.py")
    dirs = []
    if recipe:
        try:
            spec = json.loads(recipe)
            dirs = [d.get("source", "") + "->" + d.get("target", "")
                    for d in spec.get("android_runtime_directories", [])]
        except ValueError:
            dirs = []
    has_sensors_entry = any("/var/lib/droidloom-sensors" in d for d in dirs)
    obs = {
        "recipe_android_runtime_directories": dirs,
        "recipe_has_sensors_projection": has_sensors_entry,
        "redeploy_diff_recipe_pass": bool(redeploy and "无漏项" in redeploy),
        "projection_helper_present": bool(script and "android_runtime_directories" in script),
        "cell_json_sha12_67": (grep(redeploy, r"sha256 = ([0-9a-f]{12})") or [None])[0],
    }
    if recipe is None:
        verdict = "unverified-no-artifact"
    elif (not has_sensors_entry) and obs["redeploy_diff_recipe_pass"]:
        verdict = "confirmed-absent(cell.json==recipe; projection dropped)"
    elif has_sensors_entry:
        verdict = "present"
    else:
        verdict = "unverified"
    return {
        "layer": "L3_projection",
        "contract": {"required_entry": "/var/lib/droidloom-sensors -> /droidloom/sensors"},
        "observed": obs,
        "verdict": verdict,
        "evidence": [P_RECIPE, P_REDEPLOY, P_PATCH + "/enable-sensors-projection.py"],
    }


def layer_socket(root):
    stub = read(root, P_PATCH + "/host-stub/droidloom-sensors-stub.py")
    hal = read(root, P_PATCH + "/src/hoststub_main.cpp")
    unit = read(root, P_PATCH + "/host-stub/droidloom-sensors-stub.service")
    u74 = read(root, P_ART74U + "/logs/01-recon.txt") or ""
    obs = {
        "host_socket_path": (grep(stub, r'--socket",\s*default="([^"]+)"') or [None])[0],
        "host_socket_chmod": (grep(stub, r"os\.chmod\(args\.socket,\s*(0o[0-7]+)\)") or [None])[0],
        "cell_socket_path": (grep(hal, r'kSocketPath\[\]\s*=\s*"([^"]+)"') or [None])[0],
        "statedir_in_unit": bool(unit and "StateDirectory=droidloom-sensors" in unit),
        "statedir_mode_0775": bool(unit and "StateDirectoryMode=0775" in unit),
        "device_socket_reading_20261228": False,
        "iio_sensor_proxy_reading_20261228": bool("iio-sensor-proxy" in u74),
    }
    if obs["device_socket_reading_20261228"]:
        verdict = "present"
    elif obs["host_socket_path"] and obs["cell_socket_path"]:
        verdict = "contract-known/device-reading-unverified"
    else:
        verdict = "unverified-no-artifact"
    return {
        "layer": "L4_socket",
        "contract": {"socket": "/var/lib/droidloom-sensors/sensors.sock (0666)",
                     "cell_side": "/droidloom/sensors/sensors.sock"},
        "observed": obs,
        "verdict": verdict,
        "evidence": [P_PATCH + "/host-stub/droidloom-sensors-stub.py",
                     P_PATCH + "/src/hoststub_main.cpp",
                     P_PATCH + "/host-stub/droidloom-sensors-stub.service",
                     P_ART74U + "/logs/01-recon.txt"],
    }


def layer_hoststub(root):
    unit = read(root, P_PATCH + "/host-stub/droidloom-sensors-stub.service")
    userunit = read(root, P_PATCH + "/host-stub/droidloom-sensors-stub.service.user-unit")
    redeploy = read(root, P_REDEPLOY) or ""
    obs = {
        "unit_user": (grep(unit, r"^User=(\S+)", re.M) or [None])[0],
        "unit_restart": (grep(unit, r"^Restart=(\S+)", re.M) or [None])[0],
        "unit_wantedby": (grep(unit, r"^WantedBy=(\S+)", re.M) or [None])[0],
        "legacy_user_unit_kept": bool(userunit),
        "redeploy_says_iio_inactive": "iio-sensor-proxy` `is-active=inactive`" in redeploy or "iio-sensor-proxy=inactive" in redeploy,
        "device_stub_state_reading_20261228": bool(grep(redeploy, r"sensors-stub")),
    }
    if obs["device_stub_state_reading_20261228"]:
        verdict = "state-recorded-20261220"
    elif obs["unit_user"] and obs["unit_restart"]:
        verdict = "unit-form-known/state-unverified-since-20261220"
    else:
        verdict = "unverified-no-artifact"
    return {
        "layer": "L5_hoststub",
        "contract": {"unit": "system unit, User=xuqianhui1001, StateDirectoryMode=0775, Restart=on-failure, enabled"},
        "observed": obs,
        "verdict": verdict,
        "evidence": [P_PATCH + "/host-stub/droidloom-sensors-stub.service", P_REDEPLOY],
    }


def layer_samples(root):
    readme = read(root, P_PATCH + "/README.md") or ""
    following = read(root, P_PATCH + "/../droidloom-sensors-20261212/followup-121.md") or ""
    before = read(root, P_ART67 + "/before-baseline.txt") or ""
    obs = {
        "r94_synth_sensor_count": 10 if "10 h/w sensors" in readme else None,
        "r94_synth_fixed_value": "0,0,9.80" if "0,0,9.80" in readme else None,
        "r94_event_rate_hz": 15 if "15 Hz" in readme else None,
        "r95_real_count": ("3" if "Total 3 h/w sensors, 3 running" in readme else None),
        "r95_real_rate_hz": (grep(readme, r"事件\s*([0-9]+)\s*Hz") or [None])[0],
        "r95_host_counter": (grep(readme, r"宿主计数\s*([0-9]+→[0-9]+)") or [None])[0],
        "fallback_stop_stub": ("list empty / 0 samples, devInitCheck stays 0"
                               if "devInitCheck` 保持 0" in readme or "devInitCheck 保持 0" in following else None),
        "window_20261228_has_samples": bool("Sensor List" in before and "Recent Sensor events" in before),
        "window_20261228_devinit_neg19": "devInitCheck : -19" in before,
    }
    if obs["window_20261228_has_samples"]:
        verdict = "samples-present"
    elif obs["window_20261228_devinit_neg19"]:
        verdict = "no-data-path(-19: service absent; real-vs-synth not distinguishable)"
    else:
        verdict = "unverified-no-artifact"
    obs["real_vs_synth_distinguishable_20261228"] = False
    return {
        "layer": "L6_samples",
        "contract": {"r95": "3 台（Accelerometer/Light/Proximity）~5 Hz，cell 值 == 宿主同刻",
                     "r94": "10 台合成样本（离线探针，不作验收基线）"},
        "observed": obs,
        "verdict": verdict,
        "evidence": [P_PATCH + "/README.md",
                     P_PATCH + "/../droidloom-sensors-20261212/followup-121.md",
                     P_ART67 + "/before-baseline.txt"],
    }


HANDLERS = {
    "L1_registration": layer_registration,
    "L2_image": layer_image,
    "L3_projection": layer_projection,
    "L4_socket": layer_socket,
    "L5_hoststub": layer_hoststub,
    "L6_samples": layer_samples,
}


def run_audit(root, only=None):
    return [HANDLERS[name](root) for name in LAYERS if not only or name == only]


def render_text(rows):
    lines = ["layer\tverdict\tevidence"]
    for r in rows:
        lines.append("%s\t%s\t%s" % (r["layer"], r["verdict"], r["evidence"][0]))
    return "\n".join(lines)


# ---------------------------------------------------------------- 自测

FIXTURE = {
    P_PATCH + "/payload/droidloom-sensors.rc":
        "service vendor.sensors-droidloom /vendor/bin/hw/android.hardware.sensors-service\n"
        "    interface aidl android.hardware.sensors.ISensors/default\n",
    P_PATCH + "/payload/droidloom-sensors.xml":
        "<manifest><hal format=\"aidl\"><name>android.hardware.sensors</name>"
        "<version>3</version><fqname>ISensors/default</fqname></hal></manifest>\n",
    P_PATCH + "/repack.sh":
        "for f in android.hardware.sensors-service droidloom-sensors.rc droidloom-sensors.xml libfmq.so liblog.so; do :; done\n",
    P_PATCH + "/narrow-decl.log":
        "after_sha=d029bbfcd480122c2ab318924d88fc856613178da3bc3464da259ff938da73f7\n"
        + "30e25dda213233e9f44181f0d9d897c247e58f5c85f021291527c0c0b5465ef4  out/sensors-r95/vendor-r95-sensors-narrow.img\n",
    P_PATCH + "/README.md":
        "10 h/w sensors ... 0,0,9.80 ... 15 Hz ... Total 3 h/w sensors, 3 running ... 事件 5 Hz ... 宿主计数 19→24 ... devInitCheck` 保持 0\n"
        "vendor.raw.img（基础镜像 = 设备现役 64 代，sha eb0551fe…a2a3）\n",
    P_PATCH + "/../droidloom-sensors-20261212/followup-121.md": "devInitCheck 保持 0\n",
    P_PATCH + "/host-stub/droidloom-sensors-stub.py":
        'os.chmod(args.socket, 0o666)\nap.add_argument("--socket", default="/var/lib/droidloom-sensors/sensors.sock")\n',
    P_PATCH + "/host-stub/droidloom-sensors-stub.service":
        "[Service]\nUser=xuqianhui1001\nStateDirectory=droidloom-sensors\nStateDirectoryMode=0775\nRestart=on-failure\n[Install]\nWantedBy=graphical.target\n",
    P_PATCH + "/host-stub/droidloom-sensors-stub.service.user-unit": "legacy\n",
    P_PATCH + "/src/hoststub_main.cpp":
        'constexpr char kSocketPath[] = "/droidloom/sensors/sensors.sock";\n',
    P_PATCH + "/enable-sensors-projection.py":
        'key = "android_runtime_directories"\n',
    P_ART67 + "/before-baseline.txt":
        "### vendor-size\n-rw-r--r-- 1 root root 1073741824 12月21日 16:19 /usr/lib/droidloom/images/images/vendor.raw.img\n"
        "No Sensors on the device\ndevInitCheck : -19\n",
    P_ART67 + "/after-baseline.txt":
        "### vendor-size\n-rw-r--r-- 1 root root 76345344 12月28日 13:35 /usr/lib/droidloom/images/images/vendor.raw.img\n"
        "No Sensors on the device\ndevInitCheck : -19\n",
    P_ART67 + "/05-backup-audit.txt":
        "No Sensors on the device\ndevInitCheck : -19\n"
        "16\tandroid.frameworks.sensorservice.ISensorManager/default: [x]\n"
        "217\tsensorservice: [android.gui.SensorServer]\n",
    P_RECIPE: json.dumps({"android_runtime_directories": [
        {"source": "/usr/lib/droidloom/current/ime", "target": "/droidloom/ime"}]}),
    P_REDEPLOY: "`--diff-recipe` = `PASS（无漏项）`；sha256 = b5b32135aa30f6c3\n`iio-sensor-proxy` `is-active=inactive`\n",
    P_PREFLIGHT: "vendor.raw.img 1 GiB → 73 MiB；76 345 344 B\n",
    P_ART74U + "/logs/01-recon.txt": "== sensors ==\nNo Sensors on the device\ndevInitCheck : -19\n",
}


def selftest():
    tmp = tempfile.mkdtemp(prefix="hal-delta-selftest-")
    ok = bad = 0
    try:
        def put(root, rel, content):
            p = os.path.join(root, rel)
            os.makedirs(os.path.dirname(p), exist_ok=True)
            with open(p, "w", encoding="utf-8") as fh:
                fh.write(content)

        for rel, content in FIXTURE.items():
            put(tmp, rel, content)

        rows = {r["layer"]: r for r in run_audit(tmp)}
        cases = [
            ("L1 absent", rows["L1_registration"]["verdict"], "confirmed-absent-both-sides"),
            ("L2 official", rows["L2_image"]["verdict"],
             "official-images-both(74 shrink not causal; injected 5 files unverified by content)"),
            ("L3 absent", rows["L3_projection"]["verdict"], "confirmed-absent(cell.json==recipe; projection dropped)"),
            ("L4 unverified", rows["L4_socket"]["verdict"], "contract-known/device-reading-unverified"),
            ("L5 unverified", rows["L5_hoststub"]["verdict"], "unit-form-known/state-unverified-since-20261220"),
            ("L6 no-path", rows["L6_samples"]["verdict"],
             "no-data-path(-19: service absent; real-vs-synth not distinguishable)"),
        ]
        for name, got, want in cases:
            if got == want:
                ok += 1
            else:
                bad += 1
                print("FAIL %s: got=%r want=%r" % (name, got, want))

        # 负例 1：service list 里出现 ISensors ⇒ L1 不再是 absent
        put(tmp, P_ART67 + "/05-backup-audit.txt",
            "217\tsensorservice: [x]\n99\tandroid.hardware.sensors.ISensors/default: [x]\n")
        v = run_audit(tmp, "L1_registration")[0]["verdict"]
        if v != "confirmed-absent-both-sides":
            ok += 1
        else:
            bad += 1
            print("FAIL neg1: L1 应翻转，得 %r" % v)

        # 负例 2：recipe 含 sensors 投影 ⇒ L3 = present
        put(tmp, P_RECIPE, json.dumps({"android_runtime_directories": [
            {"source": "/var/lib/droidloom-sensors", "target": "/droidloom/sensors"}]}))
        v = run_audit(tmp, "L3_projection")[0]["verdict"]
        if v == "present":
            ok += 1
        else:
            bad += 1
            print("FAIL neg2: L3 应为 present，得 %r" % v)

        # 负例 3：artifact 缺失 ⇒ 各层 unverified-*
        empty = tempfile.mkdtemp(prefix="hal-delta-empty-")
        try:
            rs = run_audit(empty)
            allun = all("unverified" in r["verdict"] for r in rs)
            if allun:
                ok += 1
            else:
                bad += 1
                print("FAIL neg3: 空树应全 unverified，得 %r" % [r["verdict"] for r in rs])
        finally:
            shutil.rmtree(empty, ignore_errors=True)

        print("selftest ok=%d bad=%d" % (ok, bad))
        return 0 if bad == 0 else 3
    finally:
        shutil.rmtree(tmp, ignore_errors=True)


def main(argv=None):
    ap = argparse.ArgumentParser(description="只读离线 sensors HAL 分层差异审计")
    here = os.path.dirname(os.path.abspath(__file__))
    ap.add_argument("--root", default=os.path.abspath(os.path.join(here, "..", "..", "..", "..")),
                    help="仓库根（缺省由脚本位置推 4 级）")
    ap.add_argument("--layer", choices=LAYERS, default=None)
    ap.add_argument("--json", action="store_true")
    ap.add_argument("--selftest", action="store_true")
    a = ap.parse_args(argv)
    if a.selftest:
        return selftest()
    rows = run_audit(a.root, a.layer)
    if a.json:
        print(json.dumps(rows, ensure_ascii=False, indent=2))
    else:
        print(render_text(rows))
        missing = [r["layer"] for r in rows
                   if any(e and not exists(a.root, e) for e in r["evidence"])]
        if missing:
            print("# NOTE: 下列层证据文件不全（判定按已读内容给出）: %s" % ",".join(missing),
                  file=sys.stderr)
    return 0


if __name__ == "__main__":
    sys.exit(main())
