#!/usr/bin/env python3
# SPDX-License-Identifier: MIT
"""apk_install.py — droidloom APK 安装 MVP 第 1–3 步（plan / install / verify）。

设计约束（见 archive/20261219-reports-old/native-apk-install-feasibility-20261128.md §3）：
  * 纯标准库；宿主机没有 aapt/aapt2/apksigner（实测），所以自带二进制
    AndroidManifest.xml(AXML) 解析器，从包里读 package / versionCode / versionName /
    split / minSdk / targetSdk / ABI。
  * 分片判定：单包 base.apk → `droidloomctl install <apk>`；
    base + config.* / feature 分片 → 组**恰好一条** `adb -s <serial> install-multiple`，
    顺序 = base → config.<abi> → 其余 config.* → data/asset(feature) 包。
  * `install` 默认 dry-run（只打印）；`--execute` 真执行，**装完必须能查到包名**（cell adb
    `pm list packages <pkg>` 命中），否则判失败（防「命令 rc=0 但界面没应用」假绿）；
    `--no-postcheck` 可跳过（离线/夹具场景）。
  * `uninstall <pkg>` 默认 dry-run；前置 = 该包在 cell 里存在（查不到/查不了就拒绝，fail-closed），
    `--execute` 后必须查不到该包才算成功。`--keep-data` → `adb uninstall -k`。
  * `verify` 校验 .desktop + 图标的三种一致性，支持 `--ssh <host>` 只读取设备现役数据，
    或 `--applications/--desktop-dir/--icon-dir` 读本地夹具。
  * `--self-test` 用**内置夹具**（自己用 AXML 写入器造的 mini apk + 假 desktop）自测，
    并给出「兔子上位」反例自证（把对的改错，门必须变红）。

用法示例：
  ./apk_install.py --self-test
  ./apk_install.py plan ~/apk-20261125/limbus --json
  ./apk_install.py plan ~/apk-20261125/xhs/base.apk
  ./apk_install.py install ~/apk-20261125/limbus            # dry-run
  ./apk_install.py install ~/apk-20261125/limbus --execute   # 真装 + 装完查包名
  ./apk_install.py uninstall com.example.game                # dry-run
  ./apk_install.py uninstall com.example.game --keep-data --execute
  ./apk_install.py verify --ssh elden --json
  ./apk_install.py verify --applications apps.txt \\
      --desktop-dir ~/.local/share/applications --icon-dir ~/.local/share/icons/hicolor/128x128/apps
"""

from __future__ import annotations

import argparse
import hashlib
import json
import os
import re
import shlex
import struct
import subprocess
import sys
import tempfile
import zipfile

SCHEMA = 1
ICON_MIN_BYTES = 1024
MODE_SINGLE = "droidloomctl"
MODE_MULTI = "adb-install-multiple"
APPLICATIONS_ARCHIVE = "application/vnd.android.package-archive"


# --------------------------------------------------------------------------
# 1. 二进制 AXML（AndroidManifest.xml）解析
# --------------------------------------------------------------------------

CHUNK_XML = 0x0003
CHUNK_STRING_POOL = 0x0001
CHUNK_RESOURCE_MAP = 0x0180
CHUNK_START_ELEMENT = 0x0102
TYPE_STRING = 0x03
TYPE_INT_DEC = 0x10
TYPE_INT_HEX = 0x11


class AxmlError(ValueError):
    pass


def _pool_len8(data, i):
    n = data[i]
    i += 1
    if n & 0x80:
        n = ((n & 0x7F) << 8) | data[i]
        i += 1
    return n, i


def _parse_string_pool(buf, off):
    _typ, header_size, chunk_size = struct.unpack_from("<HHI", buf, off)
    count, _style_count, flags, strings_start, _styles_start = struct.unpack_from(
        "<IIIII", buf, off + 8
    )
    offsets = struct.unpack_from("<%dI" % count, buf, off + header_size) if count else ()
    utf8 = bool(flags & 0x100)
    data = buf[off + strings_start: off + chunk_size]
    out = []
    for rel in offsets:
        if utf8:
            _chars, i = _pool_len8(data, rel)
            blen, i = _pool_len8(data, i)
            out.append(data[i:i + blen].decode("utf-8", "replace"))
        else:
            n = struct.unpack_from("<H", data, rel)[0]
            if n & 0x8000:
                n = ((n & 0x7FFF) << 16) | struct.unpack_from("<H", data, rel + 2)[0]
                raw = data[rel + 4: rel + 4 + n * 2]
            else:
                raw = data[rel + 2: rel + 2 + n * 2]
            out.append(raw.decode("utf-16-le", "replace"))
    return out


def parse_axml(buf):
    """返回 [(element_name, {attr_name: value}), ...]；只依赖 string pool（不需要 resmap）。"""
    typ, header_size, total = struct.unpack_from("<HHI", buf, 0)
    if typ != CHUNK_XML:
        raise AxmlError("not a binary XML document (chunk type %#06x)" % typ)
    strings = []
    elements = []
    off = header_size
    while off + 8 <= total:
        ctype, _hsize, csize = struct.unpack_from("<HHI", buf, off)
        if csize < 8:
            raise AxmlError("bad chunk size at %d" % off)
        if ctype == CHUNK_STRING_POOL:
            strings = _parse_string_pool(buf, off)
        elif ctype == CHUNK_START_ELEMENT:
            _line, _cmt, _ns, name_idx = struct.unpack_from("<IIII", buf, off + 8)
            attr_start, attr_size, attr_count = struct.unpack_from("<HHH", buf, off + 24)
            attrs = {}
            for i in range(attr_count):
                aoff = off + 16 + attr_start + i * attr_size
                _ans, aname, araw, _vsize, _res0, dtype, ddata = struct.unpack_from(
                    "<IIIHBBI", buf, aoff
                )
                if aname >= len(strings):
                    continue
                key = strings[aname]
                if dtype == TYPE_STRING and ddata < len(strings):
                    value = strings[ddata]
                elif araw != 0xFFFFFFFF and araw < len(strings):
                    value = strings[araw]
                elif dtype in (TYPE_INT_DEC, TYPE_INT_HEX):
                    value = ddata
                else:
                    value = ddata
                attrs[key] = value
            elements.append((strings[name_idx] if name_idx < len(strings) else "", attrs))
        elif ctype == CHUNK_RESOURCE_MAP:
            pass
        off += csize
    return elements


# --------------------------------------------------------------------------
# 2. APK 元数据
# --------------------------------------------------------------------------

def sha256_file(path, chunk=1 << 20):
    h = hashlib.sha256()
    with open(path, "rb") as fh:
        while True:
            block = fh.read(chunk)
            if not block:
                break
            h.update(block)
    return h.hexdigest()


def apk_meta(path):
    """读一个 .apk 的 {package, version_code, version_name, split, kind, min_sdk,
    target_sdk, abis, size}。split=None 表示 base。"""
    with zipfile.ZipFile(path) as zf:
        if "AndroidManifest.xml" not in zf.namelist():
            raise AxmlError("%s: no AndroidManifest.xml" % path)
        manifest_buf = zf.read("AndroidManifest.xml")
        names = zf.namelist()
    elements = parse_axml(manifest_buf)
    root = None
    for name, attrs in elements:
        if name == "manifest":
            root = attrs
            break
    if root is None:
        raise AxmlError("%s: no <manifest> element" % path)
    package = root.get("package")
    if not isinstance(package, str) or not package:
        raise AxmlError("%s: manifest without package attribute" % path)
    split = root.get("split")
    if not isinstance(split, str) or not split or split == "base":
        split = None
    abis = sorted({n.split("/")[1] for n in names if n.startswith("lib/") and n.count("/") >= 2})
    try:
        size = os.path.getsize(path)
    except OSError:
        size = 0
    meta = {
        "file": os.path.abspath(path),
        "package": package,
        "version_code": root.get("versionCode"),
        "version_name": root.get("versionName"),
        "split": split,
        "min_sdk": root.get("minSdkVersion"),
        "target_sdk": root.get("targetSdkVersion"),
        "abis": abis,
        "size": size,
    }
    meta["kind"] = split_kind(meta)
    return meta


FIXED_ABIS = ("arm64-v8a", "armeabi-v7a", "armeabi", "x86_64", "x86")


def split_kind(meta):
    """base / config-abi / config-other / feature(data|asset)"""
    split = meta.get("split")
    if split is None:
        return "base"
    if split.startswith("config."):
        tail = split[len("config."):]
        if tail in FIXED_ABIS or tail.replace("-", "_") in {a.replace("-", "_") for a in FIXED_ABIS}:
            return "config-abi"
        return "config-other"
    if "data" in split.lower() or "asset" in split.lower() or not meta.get("abis"):
        return "feature"
    return "feature"


def split_abi(meta):
    split = meta.get("split") or ""
    if split.startswith("config."):
        tail = split[len("config."):]
        for abi in FIXED_ABIS:
            if tail.replace("-", "_") == abi.replace("-", "_"):
                return abi
    if len(meta.get("abis") or []) == 1:
        return meta["abis"][0]
    return None


ORDER_BUCKET = {"base": 0, "config-abi": 1, "config-other": 2, "feature": 3}


def order_key(meta):
    kind = meta["kind"]
    abi = split_abi(meta) or ""
    abi_rank = FIXED_ABIS.index(abi) if abi in FIXED_ABIS else len(FIXED_ABIS)
    if kind == "config-abi":
        return (ORDER_BUCKET[kind], abi_rank, meta["split"] or "")
    return (ORDER_BUCKET[kind], 0, meta["split"] or "")


# --------------------------------------------------------------------------
# 3. 输入收集（目录 / .apk / .xapk / .apks）
# --------------------------------------------------------------------------

APK_ARCHIVE_SUFFIXES = (".apks", ".xapk", ".apkm", ".zip")


def _extract_archive(path, dest):
    """把 .apks/.xapk 里的 *.apk 流式解到 dest（不能随机读嵌套 zip 的成员）。"""
    out = []
    with zipfile.ZipFile(path) as zf:
        for info in zf.infolist():
            if info.is_dir() or not info.filename.lower().endswith(".apk"):
                continue
            safe = os.path.basename(info.filename)
            target = os.path.join(dest, safe)
            with zf.open(info) as src, open(target, "wb") as dst:
                while True:
                    block = src.read(1 << 20)
                    if not block:
                        break
                    dst.write(block)
            out.append(target)
    return out


def collect_apks(inputs, tmp_root=None):
    """返回 (apk 路径列表, 解包记录, 输入目录集合)。"""
    apks = []
    extracted = []
    dirs = set()
    for item in inputs:
        path = os.path.abspath(os.path.expanduser(item))
        if os.path.isdir(path):
            dirs.add(path)
            for name in sorted(os.listdir(path)):
                if name.lower().endswith(".apk"):
                    apks.append(os.path.join(path, name))
        elif path.lower().endswith(APK_ARCHIVE_SUFFIXES):
            dirs.add(os.path.dirname(path))
            dest = tempfile.mkdtemp(prefix="apk-install-", dir=tmp_root)
            members = _extract_archive(path, dest)
            extracted.append({"archive": path, "extracted_dir": dest, "members": members})
            apks.extend(members)
        elif path.lower().endswith(".apk"):
            dirs.add(os.path.dirname(path))
            apks.append(path)
        else:
            raise SystemExit("apk-install: 不认识的输入（既不是目录也不是 .apk/.xapk/.apks）: %s" % path)
    return apks, extracted, sorted(dirs)


# --------------------------------------------------------------------------
# 4. SHA256SUMS 校验（逐字一致）
# --------------------------------------------------------------------------

def load_sha256sums(dirs, explicit=None):
    candidates = []
    if explicit:
        candidates.append(os.path.abspath(os.path.expanduser(explicit)))
    for d in dirs:
        seen = []
        cur = os.path.abspath(d)
        for _ in range(3):  # 输入目录 + 上溯两级（~/apk-20261125/{limbus,xhs}/SHA256SUMS 在根上）
            seen.append(cur)
            parent = os.path.dirname(cur)
            if parent == cur:
                break
            cur = parent
        for cand in seen:
            p = os.path.join(cand, "SHA256SUMS")
            if os.path.isfile(p) and p not in candidates:
                candidates.append(p)
    return candidates[0] if candidates else None


def check_sha256sums(sums_path, apks):
    """对 SHA256SUMS 里每条与本批 apk 相关的记录做逐字（十六进制小写）比较。"""
    if not sums_path or not os.path.isfile(sums_path):
        return {"path": sums_path, "present": False, "checked": 0, "ok": True, "entries": []}
    root = os.path.dirname(sums_path)
    by_basename = {}
    for a in apks:
        by_basename.setdefault(os.path.basename(a), a)
    entries = []
    ok = True
    with open(sums_path, "r", encoding="utf-8", errors="replace") as fh:
        for line in fh:
            line = line.rstrip("\n")
            if not line.strip() or line.lstrip().startswith("#"):
                continue
            parts = line.split(None, 1)
            if len(parts) != 2:
                entries.append({"line": line, "status": "malformed"})
                ok = False
                continue
            digest, rel = parts[0].strip(), parts[1].strip().lstrip("*")
            base = os.path.basename(rel)
            target = os.path.join(root, rel)
            if not os.path.isfile(target):
                target = by_basename.get(base) or target
            if not os.path.isfile(target):
                entries.append({"rel": rel, "expected": digest, "status": "missing"})
                ok = False
                continue
            actual = sha256_file(target)
            status = "ok" if actual == digest.strip().lower() else "mismatch"
            if status != "ok":
                ok = False
            entries.append({"rel": rel, "file": target, "expected": digest, "actual": actual,
                            "status": status})
    checked = sum(1 for e in entries if e.get("status") in ("ok", "mismatch"))
    return {"path": sums_path, "present": True, "checked": checked, "ok": ok, "entries": entries}


# --------------------------------------------------------------------------
# 5. plan：分组 + 分片判定 + 命令行组装
# --------------------------------------------------------------------------

def build_commands(splits, package, serial, droidloomctl="droidloomctl"):
    """splits 已按 order_key 排好。返回 (mode, argv)。"""
    if len(splits) == 1 and splits[0]["kind"] == "base":
        return MODE_SINGLE, [droidloomctl, "install", splits[0]["file"]]
    return MODE_MULTI, ["adb", "-s", serial, "install-multiple", "-r"] + [s["file"] for s in splits]


class PlanError(RuntimeError):
    pass


def build_plan(inputs, serial="10.177.0.2:5555", device_abis=("arm64-v8a",),
               sha256sums=None, droidloomctl="droidloomctl", tmp_root=None, ssh=None):
    apks, extracted, dirs = collect_apks(inputs, tmp_root=tmp_root)
    if not apks:
        raise PlanError("没有找到任何 .apk")
    metas = [apk_meta(p) for p in apks]
    groups = {}
    for meta in metas:
        groups.setdefault((meta["package"], meta["version_code"]), []).append(meta)

    packages = []
    for (package, version_code), members in sorted(groups.items()):
        members.sort(key=order_key)
        bases = [m for m in members if m["kind"] == "base"]
        if not bases:
            raise PlanError("%s (versionCode=%s): 缺 base.apk，只有 split %s"
                            % (package, version_code, [m["split"] for m in members]))
        if len(bases) > 1:
            raise PlanError("%s (versionCode=%s): 出现 %d 个 base.apk"
                            % (package, version_code, len(bases)))
        version_codes = {m["version_code"] for m in members}
        if len(version_codes) > 1:
            raise PlanError("%s: 分片 versionCode 不一致 %s" % (package, sorted(version_codes)))
        abi_split = [m for m in members if m["kind"] == "config-abi"]
        warnings = []
        if len(abi_split) > 1:
            warnings.append("多个 ABI 分片（%s）：install-multiple 会一起装，按需裁剪"
                            % ", ".join(m["split"] for m in abi_split))
        for m in abi_split:
            abi = split_abi(m)
            if device_abis and abi and abi not in device_abis:
                warnings.append("ABI 分片 %s 不在设备 ABI %s 内" % (abi, list(device_abis)))
        mode, argv = build_commands(members, package, serial, droidloomctl=droidloomctl)
        packages.append({
            "package": package,
            "version_code": version_code,
            "version_name": bases[0]["version_name"],
            "abi_split": [split_abi(m) for m in abi_split],
            "abis_in_payload": sorted({a for m in members for a in m["abis"]}),
            "mode": mode,
            "splits": [{
                "file": m["file"],
                "split": m["split"] or "base",
                "kind": m["kind"],
                "abis": m["abis"],
                "size": m["size"],
            } for m in members],
            "command": argv,
            "command_line": " ".join(shlex.quote(a) for a in wrap_remote(argv, ssh)),
            "warnings": warnings,
        })

    sums = check_sha256sums(load_sha256sums(dirs, sha256sums), apks)
    return {
        "schema": SCHEMA,
        "verb": "plan",
        "inputs": [os.path.abspath(os.path.expanduser(i)) for i in inputs],
        "device": {"serial": serial, "abis": list(device_abis), "ssh": ssh,
                   "executed_on": ("ssh %s" % ssh) if ssh else "this host"},
        "apk_count": len(apks),
        "extracted": extracted,
        "sha256sums": sums,
        "packages": packages,
        "ok": sums["ok"] and all(p["mode"] for p in packages),
    }


def cmd_plan(args):
    serial, err = resolve_serial(args.serial, ssh=getattr(args, "ssh", None))
    if err:
        print("apk-install plan: %s" % err, file=sys.stderr)
        return 2
    args.serial = serial
    try:
        plan = build_plan(args.inputs, serial=args.serial,
                          device_abis=tuple(args.device_abi.split(",")) if args.device_abi else (),
                          sha256sums=args.sha256sums, tmp_root=args.tmp_root,
                          ssh=getattr(args, "ssh", None))
    except (PlanError, AxmlError, zipfile.BadZipFile, OSError) as exc:
        if args.json:
            print(json.dumps({"schema": SCHEMA, "verb": "plan", "ok": False,
                              "error": str(exc)}, ensure_ascii=False, indent=2))
        else:
            print("apk-install plan: FAIL: %s" % exc, file=sys.stderr)
        return 2
    if args.json:
        print(json.dumps(plan, ensure_ascii=False, indent=2))
    else:
        print(render_plan(plan))
    return 0 if plan["ok"] else 1


def render_plan(plan):
    out = []
    out.append("inputs: %s" % ", ".join(plan["inputs"]))
    out.append("executed on: %s（serial=%s）" % (plan["device"].get("executed_on", "this host"),
                                               plan["device"]["serial"]))
    if plan["device"].get("ssh"):
        out.append("note: ssh 模式 —— `--execute` 会先把下面这些 apk scp 到 `--remote-dir`"
                   "（默认 /tmp/apk-install），再把命令里的路径换成平板侧路径")
    for rec in plan["extracted"]:
        out.append("extracted %s -> %s (%d apk)"
                   % (rec["archive"], rec["extracted_dir"], len(rec["members"])))
    sums = plan["sha256sums"]
    if sums["present"]:
        out.append("SHA256SUMS %s: %s (%d 条)"
                   % (sums["path"], "逐字一致" if sums["ok"] else "不一致", sums["checked"]))
    for pkg in plan["packages"]:
        out.append("")
        out.append("%s  versionCode=%s versionName=%s  abi=%s  mode=%s"
                   % (pkg["package"], pkg["version_code"], pkg["version_name"],
                      ",".join(pkg["abi_split"]) or "-", pkg["mode"]))
        for s in pkg["splits"]:
            out.append("    [%s] %-9s %s (%s B)"
                       % (s["kind"], s["split"], s["file"], s["size"]))
        out.append("    $ " + pkg["command_line"])
        for w in pkg["warnings"]:
            out.append("    ! " + w)
    return "\n".join(out)


# --------------------------------------------------------------------------
# 6. install（默认 dry-run）
# --------------------------------------------------------------------------

PKG_NAME_RE = re.compile(r"^[A-Za-z][A-Za-z0-9_]*(\.[A-Za-z0-9_]+)+$")


RUNNER = subprocess.run  # 自测可替换（不碰设备）


def wrap_remote(argv, ssh_host=None, timeout=1800):
    """把「设备上的命令」包成主机侧可执行形式。

    cell 的 adb 端点（`10.177.0.2:5555`）与 `droidloomctl` **只在平板本机上可达**
    （项目口径：adb 只用于 droidloom cell 内部），所以主机侧要跑这些命令必须经
    `ssh <host> '<cmd>'`。ssh_host=None 时按原样返回（本机/夹具）。
    """
    if not ssh_host:
        return list(argv)
    remote = " ".join(shlex.quote(a) for a in argv)
    return ["timeout", "-k", "5", str(timeout), "ssh", ssh_host, remote]


def remote_apk_path(remote_dir, local_path):
    """本地 apk → 平板上同名路径（只换目录，不做花活）。"""
    return remote_dir.rstrip("/") + "/" + os.path.basename(local_path)


def copy_apks_to_remote(apks, ssh_host, remote_dir, runner=None, timeout=3600):
    """把 apk 传上平板（cell adb 与 droidloomctl 只在平板本机可达）。

    返回 {local: remote}；任何一步失败抛 RuntimeError（fail-closed，不装半套）。
    """
    runner = runner or RUNNER
    mk = ["timeout", "-k", "5", "120", "ssh", ssh_host, "mkdir -p " + shlex.quote(remote_dir)]
    proc = runner(mk, capture_output=True, text=True)
    if proc.returncode != 0:
        raise RuntimeError("平板侧建目录失败：%s" % (proc.stderr.strip() or proc.returncode))
    mapping = {}
    for local in apks:
        remote = remote_apk_path(remote_dir, local)
        scp = ["timeout", "-k", "5", str(timeout), "scp", "-q",
               os.path.expanduser(local), "%s:%s" % (ssh_host, remote)]
        proc = runner(scp, capture_output=True, text=True)
        if proc.returncode != 0:
            raise RuntimeError("传 %s 上平板失败：%s" % (local, proc.stderr.strip()))
        mapping[local] = remote
    return mapping


ADB_DEVICES_RE = re.compile(r"^(?P<serial>\S+)\t(?P<state>device|recovery|sideload|bootloader)$")


def parse_adb_devices(text):
    """`adb devices` 输出 → [(serial, state)]（跳过表头与空行）。"""
    out = []
    for line in (text or "").splitlines():
        line = line.rstrip()
        if not line or line.startswith("List of devices") or line.startswith("* daemon"):
            continue
        parts = line.split()
        if len(parts) == 2:
            out.append((parts[0], parts[1]))
    return out


def resolve_serial(serial, ssh=None, runner=None, timeout=120):
    """serial == 'auto' 时从 `adb devices` 里挑**唯一**的 device 条目（多台/零台都报错，
    避免“装到不确定的设备上”）。返回 (serial, error)。"""
    if serial and serial != "auto":
        return serial, None
    runner = runner or RUNNER
    argv = wrap_remote(["adb", "devices"], ssh, timeout)
    try:
        proc = runner(argv, capture_output=True, text=True)
    except OSError as exc:
        return None, "跑 adb devices 失败：%s" % exc
    if proc.returncode != 0:
        return None, "adb devices rc=%s：%s" % (proc.returncode, (proc.stderr or "").strip())
    devices = parse_adb_devices(proc.stdout)
    ready = [s for s, st in devices if st == "device"]
    if not ready:
        return None, "没有可用设备（adb devices 里 0 个 state=device；cell 没起？）"
    if len(ready) > 1:
        return None, "有 %d 台设备可选（%s）⇒ 不自动挑，请显式 --serial" % (len(ready),
                                                                     ", ".join(ready))
    return ready[0], None


def installed_packages(serial, package=None, runner=None, timeout=120, ssh=None):
    """`adb -s <serial> shell pm list packages [<pkg>]` → set。异常/超时返回 None。"""
    runner = runner or RUNNER
    inner = ["adb", "-s", serial, "shell", "pm", "list", "packages"]
    if package:
        inner.append(package)
    argv = wrap_remote(inner, ssh, timeout)
    try:
        proc = runner(argv, capture_output=True, text=True)
    except OSError:
        return None
    if proc.returncode != 0:
        return None
    return {line.strip()[len("package:"):] for line in proc.stdout.splitlines()
            if line.strip().startswith("package:")}


def check_installed(packages, package):
    """packages = installed_packages() 的结果。fail-closed：读不到就报错。"""
    if packages is None:
        return {"ok": False, "reason": "unavailable", "package": package}
    return {"ok": package in packages, "reason": "present" if package in packages else "absent",
            "package": package, "count": len(packages)}


def cmd_install(args):
    serial, err = resolve_serial(args.serial, ssh=args.ssh)
    if err:
        print("apk-install install: %s" % err, file=sys.stderr)
        return 2
    args.serial = serial
    plan = build_plan(args.inputs, serial=args.serial,
                      device_abis=tuple(args.device_abi.split(",")) if args.device_abi else (),
                      sha256sums=args.sha256sums, tmp_root=args.tmp_root,
                      ssh=getattr(args, "ssh", None))
    if not plan["ok"]:
        if args.json:
            print(json.dumps(plan, ensure_ascii=False, indent=2))
        else:
            print("apk-install install: 拒绝继续（plan 未通过：SHA256SUMS 或分片判定失败）",
                  file=sys.stderr)
            print(render_plan(plan), file=sys.stderr)
        return 1
    copied = {}
    if args.ssh and args.execute and not args.no_copy:
        apks = [sp["file"] for pkg in plan["packages"] for sp in pkg["splits"]]
        if apks and not all(os.path.exists(os.path.expanduser(a)) for a in apks):
            print("apk-install install: 输入里含不存在的文件 ⇒ 传上平板会失败，拒绝继续",
                  file=sys.stderr)
            return 1
        try:
            copied = copy_apks_to_remote(apks, args.ssh, args.remote_dir)
        except RuntimeError as exc:
            print("apk-install install: %s" % exc, file=sys.stderr)
            return 1
    results = []
    for pkg in plan["packages"]:
        if not args.execute:
            results.append({"package": pkg["package"], "mode": pkg["mode"],
                            "executed": False,
                            "command_line": " ".join(shlex.quote(a) for a in
                                                     wrap_remote(pkg["command"], args.ssh))})
            continue
        command = list(pkg["command"])
        if copied:
            command = [copied.get(a, a) for a in command]
        argv = wrap_remote(command, args.ssh)
        proc = RUNNER(argv, capture_output=True, text=True)
        rec = {"package": pkg["package"], "mode": pkg["mode"], "executed": True,
               "argv": argv, "returncode": proc.returncode,
               "stdout": proc.stdout.strip(), "stderr": proc.stderr.strip()}
        if copied:
            rec["remote_argv"] = argv
        # 装完必须能在 cell 里查到包名（否则“命令 rc=0 但界面没应用”这类假绿会被当成成功）
        if not args.no_postcheck:
            rec["postcheck"] = check_installed(
                installed_packages(args.serial, ssh=args.ssh), pkg["package"])
        results.append(rec)
    ok = all((not r["executed"]) or (r.get("returncode") == 0
                                     and (args.no_postcheck or r["postcheck"]["ok"]))
             for r in results)
    if args.json:
        print(json.dumps({"schema": SCHEMA, "verb": "install", "dry_run": not args.execute,
                          "ok": ok, "plan": plan, "results": results},
                         ensure_ascii=False, indent=2))
    else:
        print("DRY-RUN（未执行，加 --execute 才真装）" if not args.execute else "EXECUTED")
        for r in results:
            if not r["executed"]:
                print("  $ " + r["command_line"])
                continue
            print("  $ %s -> rc=%s" % (" ".join(shlex.quote(a) for a in r["argv"]),
                                       r["returncode"]))
            pc = r.get("postcheck")
            if pc:
                print("    postcheck %s: %s%s" % (
                    pc["package"], pc["reason"],
                    "" if pc["ok"] else
                    " ⇒ 装完查不到包名（cell adb 不可达或真是失败），判失败"))
    return 0 if ok else 1


# --------------------------------------------------------------------------
# 6b. uninstall：cell 内 `adb uninstall`，默认 dry-run、目标不存在即拒绝
# --------------------------------------------------------------------------

def build_uninstall_argv(serial, package, keep_data=False, ssh=None):
    inner = ["adb", "-s", serial, "uninstall"]
    if keep_data:
        inner.append("-k")
    inner.append(package)
    return wrap_remote(inner, ssh, timeout=300)


def cmd_uninstall(args):
    serial, err = resolve_serial(args.serial, ssh=args.ssh)
    if err:
        print("apk-install uninstall: %s" % err, file=sys.stderr)
        return 2
    args.serial = serial
    pkg = args.package.strip()
    if not PKG_NAME_RE.match(pkg):
        msg = "包名不合法：%r（要形如 com.example.app）" % pkg
        if args.json:
            print(json.dumps({"schema": SCHEMA, "verb": "uninstall", "ok": False,
                              "error": msg}, ensure_ascii=False, indent=2))
        else:
            print("apk-install uninstall: FAIL: %s" % msg, file=sys.stderr)
        return 2
    pre = check_installed(installed_packages(args.serial, ssh=args.ssh), pkg)
    if not pre["ok"]:
        msg = ("目标包不在 cell 里（%s）⇒ 拒绝卸载" % pre["reason"]
               if pre["reason"] == "absent" else
               "查不到 cell 的应用列表（cell 没起 / adb 不可达）⇒ 拒绝卸载")
        if args.json:
            print(json.dumps({"schema": SCHEMA, "verb": "uninstall", "ok": False,
                              "precheck": pre, "error": msg}, ensure_ascii=False, indent=2))
        else:
            print("apk-install uninstall: FAIL: %s" % msg, file=sys.stderr)
        return 1
    argv = build_uninstall_argv(args.serial, pkg, keep_data=args.keep_data,
                                ssh=args.ssh)
    line = " ".join(shlex.quote(a) for a in argv)
    if not args.execute:
        if args.json:
            print(json.dumps({"schema": SCHEMA, "verb": "uninstall", "dry_run": True,
                              "ok": True, "precheck": pre, "command_line": line},
                             ensure_ascii=False, indent=2))
        else:
            print("DRY-RUN（未执行，加 --execute 才真卸）: %s" % line)
        return 0
    proc = RUNNER(argv, capture_output=True, text=True)
    after = check_installed(installed_packages(args.serial, ssh=args.ssh), pkg)
    ok = proc.returncode == 0 and after["ok"] is False and after["reason"] == "absent"
    rec = {"schema": SCHEMA, "verb": "uninstall", "dry_run": False, "ok": ok,
           "package": pkg, "argv": argv, "returncode": proc.returncode,
           "stdout": proc.stdout.strip(), "stderr": proc.stderr.strip(),
           "precheck": pre, "postcheck": after}
    if args.json:
        print(json.dumps(rec, ensure_ascii=False, indent=2))
    else:
        print("$ %s -> rc=%s" % (line, proc.returncode))
        print("  %s" % (proc.stdout.strip() or proc.stderr.strip()))
        print("  卸载后 %s: %s%s" % (pkg, after["reason"], "" if ok else " ⇒ 判失败"))
    return 0 if ok else 1


# --------------------------------------------------------------------------
# 7. verify：.desktop + 图标一致性
# --------------------------------------------------------------------------

APP_LINE_RE = re.compile(r"^\s*(?P<label>\S+)\s+(?P<package>[A-Za-z0-9_.]+)/(?P<component>\S+)\s*$")
EXEC_LAUNCH_RE = re.compile(r"droidloomctl\s+launch\s+([A-Za-z0-9_.]+)")


def parse_applications(text):
    apps = []
    for line in text.splitlines():
        if line.startswith("listed ") or line.startswith("Waiting for") \
                or line.startswith("Android is ready") or not line.strip():
            continue
        m = APP_LINE_RE.match(line)
        if m:
            apps.append({"label": m.group("label"), "package": m.group("package"),
                         "component": m.group("component")})
    return apps


def parse_desktop(text):
    fields = {}
    in_entry = False
    for line in text.splitlines():
        s = line.strip()
        if not s or s.startswith("#"):
            continue
        if s.startswith("[") and s.endswith("]"):
            in_entry = s == "[Desktop Entry]"
            continue
        if not in_entry or "=" not in line:
            continue
        key, value = line.split("=", 1)
        fields[key.strip()] = value.strip()
    return fields


def verify_desktops(applications, desktops, icons, source="local"):
    """desktops: [(name, text)]；icons: {pname: size_bytes}。

    三条硬断言（对应报告 §3 第 3 步）：
      listed    : Exec 里 droidloomctl launch 的包名 ∈ droidloomctl applications
      icon      : Icon= 指向的 png 存在且 >= 1 KiB
      wmclass   : StartupWMClass == 包名
    """
    listed = {a["package"] for a in applications}
    entries = []
    for name, text in desktops:
        f = parse_desktop(text)
        exec_line = f.get("Exec", "")
        m = EXEC_LAUNCH_RE.search(exec_line)
        pkg = m.group(1) if m else None
        declared = f.get("X-Droidloom-Package")
        icon_name = f.get("Icon", "")
        icon_bytes = icons.get(icon_name)
        wmclass = f.get("StartupWMClass")
        checks = {
            "exec_is_launch": bool(m),
            "package_listed": bool(pkg) and pkg in listed,
            "icon_exists": icon_bytes is not None,
            "icon_size_ok": icon_bytes is not None and icon_bytes >= ICON_MIN_BYTES,
            "wmclass_matches": bool(pkg) and wmclass == pkg,
            "x_package_matches": declared in (None, pkg),
        }
        hard = ("exec_is_launch", "package_listed", "icon_exists", "icon_size_ok",
                "wmclass_matches", "x_package_matches")
        failed = [k for k in hard if not checks[k]]
        entries.append({
            "desktop": name,
            "name": f.get("Name"),
            "package": pkg,
            "declared_package": declared,
            "icon": icon_name,
            "icon_bytes": icon_bytes,
            "wmclass": wmclass,
            "checks": checks,
            "pass": not failed,
            "failed": failed,
        })
    passed = sum(1 for e in entries if e["pass"])
    return {
        "schema": SCHEMA,
        "verb": "verify",
        "source": source,
        "applications": applications,
        "total": len(entries),
        "passed": passed,
        "failed": len(entries) - passed,
        "ok": bool(entries) and passed == len(entries),
        "entries": entries,
    }


SSH_SCRIPT = r"""
set -u
echo "@@APPS"
droidloomctl applications 2>&1 || echo "@@APPS-ERROR rc=$?"
echo "@@DESKTOPS"
for f in "$HOME"/.local/share/applications/droidloom-*.desktop; do
  [ -e "$f" ] || continue
  echo "@@FILE $f"
  cat "$f"
done
echo "@@ICONS"
for p in "$HOME"/.local/share/icons/hicolor/128x128/apps/droidloom-*.png; do
  [ -e "$p" ] || continue
  printf '%s\t%s\n' "$(basename "$p" .png)" "$(stat -c %s "$p" 2>/dev/null || echo 0)"
done
echo "@@END"
"""


def gather_ssh(host, timeout=300):
    cmd = ["timeout", "-k", "5", str(timeout), "ssh", host, SSH_SCRIPT]
    proc = subprocess.run(cmd, capture_output=True, text=True)
    if proc.returncode != 0:
        raise RuntimeError("ssh %s 失败 rc=%s: %s" % (host, proc.returncode, proc.stderr.strip()))
    apps_text, desktops, icons = [], [], {}
    section = None
    current = None
    buffer = []
    for line in proc.stdout.splitlines():
        if line.startswith("@@APPS"):
            section, apps_text = "apps", []
            continue
        if line.startswith("@@DESKTOPS"):
            section = "desktops"
            continue
        if line.startswith("@@FILE "):
            if current:
                desktops.append((current, "\n".join(buffer)))
            current = line[len("@@FILE "):]
            buffer = []
            continue
        if line.startswith("@@ICONS"):
            if current:
                desktops.append((current, "\n".join(buffer)))
            current, buffer = None, []
            section = "icons"
            continue
        if line.startswith("@@END"):
            break
        if section == "apps":
            apps_text.append(line)
        elif section == "desktops":
            buffer.append(line)
        elif section == "icons":
            parts = line.split("\t")
            if len(parts) == 2 and parts[1].isdigit():
                icons[parts[0]] = int(parts[1])
    if current:
        desktops.append((current, "\n".join(buffer)))
    return "\n".join(apps_text), desktops, icons


def gather_local(args):
    with open(args.applications, "r", encoding="utf-8", errors="replace") as fh:
        apps_text = fh.read()
    desktops = []
    if args.desktop_dir:
        d = os.path.expanduser(args.desktop_dir)
        for name in sorted(os.listdir(d)):
            if name.endswith(".desktop"):
                with open(os.path.join(d, name), "r", encoding="utf-8", errors="replace") as fh:
                    desktops.append((os.path.join(d, name), fh.read()))
    icons = {}
    if args.icon_dir:
        d = os.path.expanduser(args.icon_dir)
        for name in sorted(os.listdir(d)):
            if name.startswith("droidloom-") and name.endswith(".png"):
                icons[name[:-4]] = os.path.getsize(os.path.join(d, name))
    return apps_text, desktops, icons


def render_verify(rep):
    out = []
    out.append("source: %s" % rep["source"])
    out.append("applications listed: %d (%s)"
               % (len(rep["applications"]), ", ".join(a["package"] for a in rep["applications"])))
    for e in rep["entries"]:
        flag = "PASS" if e["pass"] else "FAIL"
        out.append("%s  %-24s pkg=%-34s icon=%-32s %s B wmclass=%s%s"
                   % (flag, e["name"] or os.path.basename(e["desktop"]), e["package"],
                      e["icon"], e["icon_bytes"], e["wmclass"],
                      "" if e["pass"] else "  failed=" + ",".join(e["failed"])))
    out.append("RESULT %d/%d" % (rep["passed"], rep["total"]))
    return "\n".join(out)


def cmd_verify(args):
    try:
        if args.ssh:
            apps_text, desktops, icons = gather_ssh(args.ssh, timeout=args.timeout)
            source = "ssh %s" % args.ssh
        else:
            if not args.applications:
                print("apk-install verify: 需要 --ssh <host> 或 --applications <file>",
                      file=sys.stderr)
                return 2
            apps_text, desktops, icons = gather_local(args)
            source = "local"
    except (RuntimeError, OSError) as exc:
        if args.json:
            print(json.dumps({"schema": SCHEMA, "verb": "verify", "ok": False,
                              "error": str(exc)}, ensure_ascii=False, indent=2))
        else:
            print("apk-install verify: FAIL: %s" % exc, file=sys.stderr)
        return 2
    report = verify_desktops(parse_applications(apps_text), desktops, icons, source=source)
    if args.json:
        print(json.dumps(report, ensure_ascii=False, indent=2))
    else:
        print(render_verify(report))
    return 0 if report["ok"] else 1


# --------------------------------------------------------------------------
# 8. 自测：内置夹具（自带 AXML 写入器）
# --------------------------------------------------------------------------

def _pool_str(s):
    b = s.encode("utf-8")
    if len(b) < 0x80:
        return bytes([len(s), len(b)]) + b + b"\x00"
    return bytes([0x80 | (len(s) >> 8), len(s) & 0xFF, 0x80 | (len(b) >> 8),
                  len(b) & 0xFF]) + b + b"\x00"


def build_axml(attrs):
    """造一个最小但结构正确的二进制 AndroidManifest.xml：<manifest .../>。

    attrs: [(name, value, dtype)]，dtype ∈ {"string","int"}。
    """
    strings, index = [], {}

    def sid(s):
        if s not in index:
            index[s] = len(strings)
            strings.append(s)
        return index[s]

    sid("manifest")
    entries = []
    for name, value, dtype in attrs:
        n = sid(name)
        if dtype == "string":
            entries.append((n, sid(str(value)), 0x03, sid(str(value))))
        else:
            entries.append((n, 0xFFFFFFFF, 0x10, int(value)))

    # string pool
    offsets, data = [], b""
    for s in strings:
        offsets.append(len(data))
        data += _pool_str(s)
    pool_header = 28
    strings_start = pool_header + 4 * len(strings)
    pool_size = strings_start + len(data)
    while len(data) % 4:
        data += b"\x00"
    pool_size = strings_start + len(data)
    pool = struct.pack("<HHI", CHUNK_STRING_POOL, pool_header, pool_size)
    pool += struct.pack("<IIIII", len(strings), 0, 0x100, strings_start, 0)
    pool += struct.pack("<%dI" % len(strings), *offsets) + data

    attr_count = len(entries)
    elem_header = 36
    elem_size = elem_header + 20 * attr_count
    elem = struct.pack("<HHI", CHUNK_START_ELEMENT, elem_header, elem_size)
    elem += struct.pack("<IIII", 1, 0xFFFFFFFF, 0xFFFFFFFF, index["manifest"])
    elem += struct.pack("<HHHHHH", 20, 20, attr_count, 0, 0, 0)
    for n, raw, dtype, ddata in entries:
        elem += struct.pack("<IIIHBBI", 0xFFFFFFFF, n, raw, 8, 0, dtype, ddata)
    end = struct.pack("<HHI", 0x0103, 16, 16) + struct.pack("<II", 0xFFFFFFFF, index["manifest"])

    body = pool + elem + end
    return struct.pack("<HHI", CHUNK_XML, 8, 8 + len(body)) + body


def make_fixture_apk(path, package, version_code, version_name="1.0",
                     split=None, abis=(), lib_names=()):
    attrs = [("package", package, "string"), ("versionCode", version_code, "int"),
             ("versionName", version_name, "string")]
    if split:
        attrs.append(("split", split, "string"))
    manifest = build_axml(attrs)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with zipfile.ZipFile(path, "w") as zf:
        zf.writestr("AndroidManifest.xml", manifest)
        for abi in abis:
            for lib in (lib_names or ("libfixture.so",)):
                zf.writestr("lib/%s/%s" % (abi, lib), b"\x7fELF fixture")
        zf.writestr("classes.dex", b"dex\n035\x00fixture")
    return path


DESKTOP_TEMPLATE = """[Desktop Entry]
Type=Application
Version=1.0
Name={name}
Comment=Android application via Droidloom
TryExec=/usr/bin/droidloomctl
Exec=/usr/bin/droidloomctl launch {pkg} --component {pkg}/{component} --user 0
Icon={icon}
Terminal=false
StartupNotify=true
StartupWMClass={wmclass}
X-Droidloom-Managed=true
X-Droidloom-Package={xpkg}
X-Droidloom-Component={pkg}/{component}
X-Droidloom-User=0
"""


SIX_APPS = [
    ("LimbusCompany", "com.ProjectMoon.LimbusCompany", "com.ProjectMoon.LimbusCompany.LimbusCompanyActivity"),
    ("Files", "com.android.documentsui", "com.android.documentsui.LauncherActivity"),
    ("Settings", "com.android.settings", "com.android.settings.Settings"),
    ("Trime", "com.osfans.trime", "com.osfans.trime.MainLauncherAlias"),
    ("rednote", "com.xingin.xhs", "com.xingin.xhs.index.v2.IndexActivityV2"),
    ("Keyboard", "org.fossify.keyboard", "org.fossify.keyboard.activities.SplashActivity.Green"),
]


def applications_text(apps):
    lines = ["listed %d Android applications" % len(apps)]
    lines += ["%s\t%s/%s" % (n, p, c) for n, p, c in apps]
    return "\n".join(lines) + "\n"


class SelfTest:
    def __init__(self):
        self.results = []
        self.root = tempfile.mkdtemp(prefix="apk-install-selftest-")

    def check(self, tid, name, fn):
        try:
            ok, detail = fn()
        except Exception as exc:  # noqa: BLE001 - 自测里要看到任何异常
            ok, detail = False, "%s: %s" % (type(exc).__name__, exc)
        self.results.append({"id": tid, "name": name, "ok": bool(ok), "detail": detail})
        print("%s  %s  %s — %s" % ("PASS" if ok else "FAIL", tid, name, detail))
        return ok

    # -- 夹具 --
    def fx_multisplit(self):
        base = os.path.join(self.root, "multisplit")
        make_fixture_apk(os.path.join(base, "base.apk"), "com.example.game", 487, "1.118.0")
        make_fixture_apk(os.path.join(base, "split_config.arm64_v8a.apk"), "com.example.game",
                         487, "1.118.0", split="config.arm64_v8a", abis=("arm64-v8a",))
        make_fixture_apk(os.path.join(base, "split_UnityDataAssetPack.apk"), "com.example.game",
                         487, "1.118.0", split="UnityDataAssetPack")
        self.write_sums(base)
        return base

    def write_sums(self, d):
        lines = []
        for name in sorted(os.listdir(d)):
            if name.endswith(".apk"):
                lines.append("%s  %s" % (sha256_file(os.path.join(d, name)), name))
        with open(os.path.join(d, "SHA256SUMS"), "w", encoding="utf-8") as fh:
            fh.write("\n".join(lines) + "\n")

    def fx_single(self):
        d = os.path.join(self.root, "single")
        make_fixture_apk(os.path.join(d, "base.apk"), "com.xingin.xhs", 9491803, "9.49.1",
                         abis=("arm64-v8a",))
        self.write_sums(d)
        return d

    def fx_desktops(self, override=None, tag="base"):
        """override: {pkg: {field: value}} —— 用于造「兔子上位」反例。"""
        apps_dir = os.path.join(self.root, "applications-" + tag)
        icon_dir = os.path.join(self.root, "icons-" + tag)
        os.makedirs(apps_dir, exist_ok=True)
        os.makedirs(icon_dir, exist_ok=True)
        override = override or {}
        for i, (name, pkg, component) in enumerate(SIX_APPS):
            icon = "droidloom-%032x" % (0x5DA1 + i)
            field = {"name": name, "pkg": pkg, "component": component, "icon": icon,
                     "wmclass": pkg, "xpkg": pkg}
            field.update(override.get(pkg, {}))
            with open(os.path.join(apps_dir, "droidloom-%032x.desktop" % (0x5DA1 + i)),
                      "w", encoding="utf-8") as fh:
                fh.write(DESKTOP_TEMPLATE.format(**field))
            if not override.get(pkg, {}).get("skip_icon"):
                with open(os.path.join(icon_dir, icon + ".png"), "wb") as fh:
                    fh.write(b"\x89PNG fixture" + b"\x00" * 2048)
            else:
                stale = os.path.join(icon_dir, icon + ".png")
                if os.path.exists(stale):
                    os.remove(stale)
        return apps_dir, icon_dir

    # -- 断言 --
    def run(self):
        print("== apk_install.py --self-test（内置夹具，零设备写入）")

        # T1 单包 → droidloomctl install
        def t1():
            d = self.fx_single()
            plan = build_plan([d], serial="10.177.0.2:5555")
            pkg = plan["packages"][0]
            ok = (pkg["mode"] == MODE_SINGLE
                  and pkg["command"][:2] == ["droidloomctl", "install"]
                  and pkg["package"] == "com.xingin.xhs"
                  and pkg["version_code"] == 9491803)
            return ok, "mode=%s cmd=%s vc=%s" % (pkg["mode"], pkg["command_line"], pkg["version_code"])
        self.check("T1", "单包 base.apk -> droidloomctl install", t1)

        # T2 三分片 → 恰好一条 install-multiple，顺序 base→config.arm64_v8a→UnityDataAssetPack
        def t2():
            d = self.fx_multisplit()
            plan = build_plan([d], serial="10.177.0.2:5555")
            pkgs = plan["packages"]
            orders = [s["split"] for s in pkgs[0]["splits"]]
            multi_cmds = [p for p in pkgs if p["mode"] == MODE_MULTI]
            argv = pkgs[0]["command"]
            ok = (len(pkgs) == 1 and len(multi_cmds) == 1
                  and argv[:5] == ["adb", "-s", "10.177.0.2:5555", "install-multiple", "-r"]
                  and len(argv) == 8
                  and orders == ["base", "config.arm64_v8a", "UnityDataAssetPack"]
                  and all(os.path.basename(a) == expected for a, expected in
                          zip(argv[5:], ["base.apk", "split_config.arm64_v8a.apk",
                                         "split_UnityDataAssetPack.apk"])))
            return ok, "1 条 install-multiple, order=%s" % (orders,)
        self.check("T2", "三分片 -> 恰好一条 install-multiple, base→abi→data", t2)

        # T3 SHA256SUMS 逐字一致 + 篡改必红
        def t3():
            d = self.fx_multisplit()
            plan = build_plan([d])
            sums = plan["sha256sums"]
            good = sums["present"] and sums["ok"] and sums["checked"] == 3
            # 兔子上位：改一个字节
            target = os.path.join(d, "split_UnityDataAssetPack.apk")
            with zipfile.ZipFile(target, "a") as zf:
                zf.writestr("tamper.txt", b"x")
            bad = check_sha256sums(os.path.join(d, "SHA256SUMS"),
                                   [os.path.join(d, n) for n in os.listdir(d) if n.endswith(".apk")])
            return (good and not bad["ok"]
                    and any(e.get("status") == "mismatch" for e in bad["entries"])), \
                "good=%s tampered_ok=%s" % (good, bad["ok"])
        self.check("T3", "SHA256SUMS 逐字一致 + 篡改必判红", t3)

        # T4 真样本形态 6/6 desktop 通过
        def t4():
            apps_dir, icon_dir = self.fx_desktops()
            args = argparse.Namespace(applications=None, desktop_dir=apps_dir, icon_dir=icon_dir)
            with open(os.path.join(self.root, "apps.txt"), "w", encoding="utf-8") as fh:
                fh.write(applications_text(SIX_APPS))
            args.applications = os.path.join(self.root, "apps.txt")
            apps_text, desktops, icons = gather_local(args)
            rep = verify_desktops(parse_applications(apps_text), desktops, icons, source="fixture")
            return rep["passed"] == 6 and rep["total"] == 6, "RESULT %d/%d" % (rep["passed"], rep["total"])
        self.check("T4", "6 条 .desktop + 图标 一致性 6/6", t4)

        # T5 明錯样本：缺 Icon（Icon= 指向不存在的 png）
        def t5():
            apps_dir, icon_dir = self.fx_desktops({"com.android.settings": {"skip_icon": True}},
                                                  tag="no-icon")
            args = argparse.Namespace(applications=os.path.join(self.root, "apps.txt"),
                                      desktop_dir=apps_dir, icon_dir=icon_dir)
            apps_text, desktops, icons = gather_local(args)
            rep = verify_desktops(parse_applications(apps_text), desktops, icons, source="fixture")
            bad = [e for e in rep["entries"] if not e["pass"]]
            ok = (not rep["ok"] and len(bad) == 1 and bad[0]["package"] == "com.android.settings"
                  and "icon_exists" in bad[0]["failed"])
            return ok, "failed=%d (%s) icon_exists=%s" % (
                rep["failed"], bad[0]["package"] if bad else "-",
                bad[0]["checks"]["icon_exists"] if bad else "-")
        self.check("T5", "缺 Icon 样本 -> 判红一条", t5)

        # T6 明錯样本：package 不在 droidloomctl applications
        def t6():
            apps_dir, icon_dir = self.fx_desktops()
            args = argparse.Namespace(applications=os.path.join(self.root, "apps.txt"),
                                      desktop_dir=apps_dir, icon_dir=icon_dir)
            apps_text, desktops, icons = gather_local(args)
            ghost = [(n, p, c) for (n, p, c) in SIX_APPS if p != "com.xingin.xhs"]
            rep = verify_desktops(parse_applications(applications_text(ghost)), desktops, icons,
                                  source="fixture")
            bad = [e for e in rep["entries"] if not e["pass"]]
            ok = (not rep["ok"] and len(bad) == 1 and bad[0]["package"] == "com.xingin.xhs"
                  and "package_listed" in bad[0]["failed"])
            return ok, "failed=%d (%s) package_listed=%s" % (
                rep["failed"], bad[0]["package"] if bad else "-",
                bad[0]["checks"]["package_listed"] if bad else "-")
        self.check("T6", "包名不存在样本 -> 判红一条", t6)

        # T7 uninstall 命令组装（keep-data → -k；包名必须原样出现在最后）
        def t7():
            a = build_uninstall_argv("10.177.0.2:5555", "com.example.game")
            b = build_uninstall_argv("10.177.0.2:5555", "com.example.game", keep_data=True)
            ok = (a[-1] == "com.example.game" and "-k" not in a and a[:3] == ["adb", "-s",
                  "10.177.0.2:5555"] and "uninstall" in a
                  and b[-1] == "com.example.game" and "-k" in b)
            return ok, "argv=%s keep=%s" % (" ".join(a[-3:]), " ".join(b[-3:]))
        self.check("T7", "uninstall 命令组装（含 -k 分支）", t7)

        # T8 fail-closed：查不到 cell 列表 / 包不存在 ⇒ 拒绝，不构造卸载
        def t8():
            unavailable = check_installed(None, "com.example.game")
            absent = check_installed({"com.other.app"}, "com.example.game")
            present = check_installed({"com.example.game", "com.other.app"}, "com.example.game")
            ok = (unavailable["ok"] is False and unavailable["reason"] == "unavailable"
                  and absent["ok"] is False and absent["reason"] == "absent"
                  and present["ok"] is True)
            return ok, "unavailable=%s absent=%s present=%s" % (
                unavailable["reason"], absent["reason"], present["ok"])
        self.check("T8", "uninstall 前置 fail-closed（读不到/不存在都拒绝）", t8)

        # T9 空跑真流程：假 runner（不碰设备）—— dry-run 只打印、--execute 后必须查不到包
        def t9():
            global RUNNER
            calls = []

            class P:
                def __init__(self, rc, out=""):
                    self.returncode, self.stdout, self.stderr = rc, out, ""

            state = {"installed": True}

            def fake(argv, capture_output=True, text=True):
                calls.append(argv)
                if argv[-3:] == ["pm", "list", "packages"]:
                    return P(0, "package:com.example.game\n" if state["installed"] else "")
                if "uninstall" in argv:
                    state["installed"] = False
                    return P(0, "Success")
                return P(0, "")

            saved = RUNNER
            RUNNER = fake
            try:
                ns = argparse.Namespace(package="com.example.game", serial="s", keep_data=False,
                                        execute=False, json=True, ssh=None)
                import io
                import contextlib
                buf = io.StringIO()
                with contextlib.redirect_stdout(buf):
                    rc_dry = cmd_uninstall(ns)
                ns.execute = True
                with contextlib.redirect_stdout(io.StringIO()):
                    rc_exec = cmd_uninstall(ns)
                # 卸载后二次调用必须拒绝（包已不在）
                with contextlib.redirect_stderr(io.StringIO()), contextlib.redirect_stdout(io.StringIO()):
                    rc_again = cmd_uninstall(ns)
                ok = rc_dry == 0 and rc_exec == 0 and rc_again == 1 and not state["installed"]
                return ok, "dry=%s exec=%s again=%s calls=%d" % (rc_dry, rc_exec, rc_again, len(calls))
            finally:
                RUNNER = saved
        self.check("T9", "uninstall 端到端（假 runner）：dry-run/execute/重复卸载拒绝", t9)

        # T10 ssh 包装：远程形态必须是 `timeout … ssh <host> 'adb -s S uninstall pkg'`
        def t10():
            a = build_uninstall_argv("S", "com.example.game", ssh="elden")
            remote = a[-1]
            ok = (a[-2] == "elden" and a[0] == "timeout" and remote.startswith("adb -s S uninstall")
                  and remote.endswith("com.example.game")
                  and shlex.split(remote) == ["adb", "-s", "S", "uninstall", "com.example.game"])
            pm = wrap_remote(["adb", "-s", "S", "shell", "pm", "list", "packages"], "elden")
            return (ok and pm[-2] == "elden"
                    and pm[-1] == "adb -s S shell pm list packages"), "remote=%r" % remote
        self.check("T10", "ssh 包装（平板本机才有 cell adb）", t10)

        # T11 ssh 模式路径映射（本地 apk → 平板同名路径，只换目录）
        def t11():
            m = remote_apk_path("/tmp/apk-install/", "/home/u/apk/base.apk")
            n = remote_apk_path("/data/tmp", "split_config.arm64_v8a.apk")
            return (m == "/tmp/apk-install/base.apk"
                    and n == "/data/tmp/split_config.arm64_v8a.apk"), "m=%s n=%s" % (m, n)
        self.check("T11", "ssh 模式 apk 路径映射", t11)

        # T12 serial=auto 的挑机判据（0 台/多台都拒，1 台才接受）
        def t12():
            one = parse_adb_devices("List of devices attached\n10.177.0.2:5555\tdevice\n")
            two = parse_adb_devices("List of devices attached\nA\tdevice\nB\tdevice\n")
            none = parse_adb_devices("List of devices attached\n")
            ok_parse = one == [("10.177.0.2:5555", "device")] and len(two) == 2 and none == []
            # resolve_serial 走假 runner：三种输出
            global RUNNER
            saved = RUNNER

            class P:
                def __init__(self, rc, out):
                    self.returncode, self.stdout, self.stderr = rc, out, ""

            results = []
            for out, expect in (("List of devices attached\n10.177.0.2:5555\tdevice\n", "10.177.0.2:5555"),
                                ("List of devices attached\nA\tdevice\nB\tdevice\n", None),
                                ("List of devices attached\n", None)):
                RUNNER = lambda argv, capture_output=True, text=True, _o=out: P(0, _o)
                try:
                    got, err = resolve_serial("auto")
                finally:
                    RUNNER = saved
                results.append(got == expect and (err is None) == (expect is not None))
            # 显式 serial 不查设备
            got, err = resolve_serial("10.9.9.9:5555")
            explicit_ok = got == "10.9.9.9:5555" and err is None
            return ok_parse and all(results) and explicit_ok, "parse=%s auto=%s explicit=%s" % (
                ok_parse, results, explicit_ok)
        self.check("T12", "serial=auto 挑机（0/多台拒绝，1 台接受）", t12)

        # T13 plan 的 ssh 形态：command_line 必须是 wrap_remote 后的形态，device.executed_on 写明
        def t13():
            d = self.fx_single()
            p_local = build_plan([d], serial="10.177.0.2:5555")
            p_ssh = build_plan([d], serial="10.177.0.2:5555", ssh="elden")
            local_cmd = p_local["packages"][0]["command_line"]
            ssh_cmd = p_ssh["packages"][0]["command_line"]
            ok = (local_cmd.startswith("droidloomctl install")
                  and ssh_cmd.startswith("timeout -k 5 1800 ssh elden")
                  and p_ssh["device"]["executed_on"] == "ssh elden"
                  and p_local["device"]["executed_on"] == "this host")
            return ok, "local=%s… ssh=%s…" % (local_cmd[:20], ssh_cmd[:34])
        self.check("T13", "plan 的 ssh 形态（command_line/executed_on）", t13)

        # 兔子上位自证：把「对的」改成「错的」，三道门各自必须变红
        def reversal():
            lines = []
            # (a) 顺序反了 -> 计划不再按 base 开头
            d = os.path.join(self.root, "multisplit")
            files = [os.path.join(d, "split_UnityDataAssetPack.apk"),
                     os.path.join(d, "split_config.arm64_v8a.apk"),
                     os.path.join(d, "base.apk")]
            metas = [apk_meta(f) for f in files]
            swapped = sorted(metas, key=lambda m: -ORDER_BUCKET[m["kind"]])
            bad_order = [m["split"] or "base" for m in swapped] != ["base", "config.arm64_v8a",
                                                                   "UnityDataAssetPack"]
            lines.append("order-reversed->red=%s" % bad_order)
            # (b) StartupWMClass 改了 -> wmclass 门变红
            apps_dir, icon_dir = self.fx_desktops({"com.osfans.trime": {"wmclass": "org.wrong.Class"}},
                                                  tag="bad-wmclass")
            args = argparse.Namespace(applications=os.path.join(self.root, "apps.txt"),
                                      desktop_dir=apps_dir, icon_dir=icon_dir)
            apps_text, desktops, icons = gather_local(args)
            rep = verify_desktops(parse_applications(apps_text), desktops, icons, source="fixture")
            bad = [e for e in rep["entries"] if not e["pass"]]
            wm_red = (len(bad) == 1 and "wmclass_matches" in bad[0]["failed"]
                      and bad[0]["package"] == "com.osfans.trime")
            lines.append("wmclass-wrong->red=%s" % wm_red)
            # (c) 图标缩到 512 B -> icon_size_ok 门变红
            apps_dir, icon_dir = self.fx_desktops(tag="small-icon")
            target = [n for n in sorted(os.listdir(icon_dir))][0]
            with open(os.path.join(icon_dir, target), "wb") as fh:
                fh.write(b"\x89PNG" + b"\x00" * 508)
            args = argparse.Namespace(applications=os.path.join(self.root, "apps.txt"),
                                      desktop_dir=apps_dir, icon_dir=icon_dir)
            apps_text, desktops, icons = gather_local(args)
            rep = verify_desktops(parse_applications(apps_text), desktops, icons, source="fixture")
            bad = [e for e in rep["entries"] if not e["pass"]]
            size_red = len(bad) == 1 and "icon_size_ok" in bad[0]["failed"]
            lines.append("icon<1KiB->red=%s" % size_red)
            # (d) 装完查不到包名 -> install 必须判失败（防 rc=0 假绿）
            global RUNNER
            saved = RUNNER

            class P:
                def __init__(self, rc, out=""):
                    self.returncode, self.stdout, self.stderr = rc, out, ""

            def fake_absent(argv, capture_output=True, text=True):
                if "install" in argv or "install-multiple" in argv:
                    return P(0, "Success")
                return P(0, "")

            RUNNER = fake_absent
            try:
                ns = argparse.Namespace(inputs=[os.path.join(self.root, "single")],
                                        serial="s", device_abi="arm64-v8a", sha256sums=None,
                                        tmp_root=None, execute=True, as_is=False,
                                        no_postcheck=False, json=True, ssh=None)
                import io
                import contextlib
                with contextlib.redirect_stdout(io.StringIO()):
                    rc_install = cmd_install(ns)
            finally:
                RUNNER = saved
            post_red = rc_install == 1
            lines.append("postcheck-absent->red=%s" % post_red)
            return all([bad_order, wm_red, size_red, post_red]), "; ".join(lines)
        self.check("R1", "兔子上位反例（改对为错，门必须变红）", reversal)

        hard = [r for r in self.results if r["id"].startswith("T")]
        passed = sum(1 for r in hard if r["ok"])
        rev_ok = all(r["ok"] for r in self.results if r["id"] == "R1")
        total = len(hard)
        ok = passed == total and rev_ok
        print("RESULT %d/%d hard checks + reversal=%s -> %s"
              % (passed, total, "PASS" if rev_ok else "FAIL", "SELF-TEST PASS" if ok else "SELF-TEST FAIL"))
        print("fixtures: %s" % self.root)
        return 0 if ok else 1


# --------------------------------------------------------------------------
# 9. CLI
# --------------------------------------------------------------------------

def add_common(p):
    p.add_argument("--json", action="store_true", help="只输出 JSON")
    p.add_argument("--serial", default=os.environ.get("APK_INSTALL_SERIAL", "auto"),
                   help="adb serial；填 auto = 让工具从 `adb devices` 里挑唯一一台（多台/零台都报错）")
    p.add_argument("--device-abi", default="arm64-v8a", help="逗号分隔，默认 arm64-v8a")
    p.add_argument("--sha256sums", default=None, help="显式指定 SHA256SUMS（默认在输入目录里找）")
    p.add_argument("--tmp-root", default=None, help=".apks/.xapk 解包临时目录的父目录")


def main(argv=None):
    ap = argparse.ArgumentParser(
        prog="apk-install",
        description="droidloom APK 安装 MVP：plan / install / uninstall / verify")
    ap.add_argument("--self-test", action="store_true", help="跑内置夹具自测后退出")
    sub = ap.add_subparsers(dest="verb")

    p_plan = sub.add_parser("plan", help="解析包并输出分片判定 + 命令行")
    p_plan.add_argument("inputs", nargs="+", help="apk 文件 / 目录 / .xapk / .apks")
    add_common(p_plan)
    p_plan.add_argument("--ssh", default=None, help="在 <host> 上解析 serial（--serial auto 时）")

    p_inst = sub.add_parser("install", help="组命令并（默认 dry-run）打印/执行")
    p_inst.add_argument("inputs", nargs="+")
    add_common(p_inst)
    p_inst.add_argument("--execute", action="store_true", help="真的执行（默认 dry-run 只打印）")
    p_inst.add_argument("--as-is", action="store_true", help="（预留）按原样执行不额外改参数")
    p_inst.add_argument("--no-postcheck", action="store_true",
                        help="装完不查包名（默认要查：cell adb `pm list packages` 必须命中）")
    p_inst.add_argument("--ssh", default=None,
                        help="在 <host> 上执行（cell adb/droidloomctl 只在平板本机可达）")
    p_inst.add_argument("--remote-dir", default="/tmp/apk-install",
                        help="ssh 模式下 apk 传到平板后的目录（默认 /tmp/apk-install）")
    p_inst.add_argument("--no-copy", action="store_true",
                        help="ssh 模式下不传文件（假设 apk 已在平板同路径上）")

    p_un = sub.add_parser("uninstall", help="卸载一个包（默认 dry-run；目标不存在即拒绝）")
    p_un.add_argument("package", help="包名，形如 com.example.app")
    add_common(p_un)
    p_un.add_argument("--keep-data", action="store_true", help="保留应用数据（adb uninstall -k）")
    p_un.add_argument("--execute", action="store_true", help="真的执行（默认 dry-run 只打印）")
    p_un.add_argument("--ssh", default=None, help="在 <host> 上执行（同上）")

    p_ver = sub.add_parser("verify", help=".desktop + 图标 一致性校验")
    p_ver.add_argument("--ssh", default=None, help="只读取设备数据：ssh <host>")
    p_ver.add_argument("--applications", default=None, help="droidloomctl applications 的输出文件")
    p_ver.add_argument("--desktop-dir", default=None, help=".desktop 目录")
    p_ver.add_argument("--icon-dir", default=None, help="128x128 图标目录")
    p_ver.add_argument("--timeout", type=int, default=300, help="ssh 超时秒（默认 300）")
    p_ver.add_argument("--json", action="store_true")

    args = ap.parse_args(argv)
    if args.self_test:
        return SelfTest().run()
    if not args.verb:
        ap.print_help()
        return 2
    return {"plan": cmd_plan, "install": cmd_install, "uninstall": cmd_uninstall,
            "verify": cmd_verify}[args.verb](args)


if __name__ == "__main__":
    sys.exit(main())
