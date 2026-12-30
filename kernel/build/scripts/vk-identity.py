#!/usr/bin/env python3
"""vk-identity.py — 构建号(vkN/语义名) ↔ 内核二进制 ↔ 内核源提交 的对齐表生成器。

为什么需要：`vkN` 由 scripts/lane.sh alloc 分配，本质是 **boot image 构建流水号**，
但历史上它同时被当作内核 LOCALVERSION 用。结果三种失真同时存在：
  同号不同内核（vk60/61/62/63 内核实为同一个 vk47clean 二进制）
  不同号同内核（vk42 == vk52-slim；vk54 == vk56/vk57-slim）
  同 UTS 串不同二进制（athm / wifi-* 沿用 vk47clean 的 LOCALVERSION 但重编过）
唯一可靠的「内核身份」= 镜像内核载荷解压后的 sha256。本脚本把它算出来并和
registry 号、manifest 记录、内核仓 ref 状态四列对齐，输出 TSV。

用法：  kernel/build/scripts/vk-identity.py > kernel/build/versions/vk-kernel-identity.tsv
        kernel/build/scripts/vk-identity.py --check    # 与已提交 TSV 比对（行集合，顺序无关），不一致退出 1
        kernel/build/scripts/vk-identity.py --update   # **推荐的更新入口**：增量合并进身份表，绝不删行
                                          #（`> 身份表` 整表重写会丢掉云盘归档/退役件的行）
        kernel/build/scripts/vk-identity.py --gate     # check-doctor §5d 用：输出 OK/WARN/FAIL<TAB>消息
        kernel/build/scripts/vk-identity.py --all      # check-doctor 用：单次全量扫描同时产出
                                          # §5 版本账(L\t…)、§5d 门禁(G\t…)、新鲜度(C\t0|1|2)
        kernel/build/scripts/vk-identity.py --selftest # 退役门自测（临时沙箱树，不碰真实 device/out/ 与身份表）
        kernel/build/scripts/vk-identity.py --src-archive-write   # 源树不在盘时重生成「已档」登记表

命名/溯源规则（2026-10-08 生效，只约束生效时刻之后新打的镜像）：
  硬错（FAIL，除非登记不可）：tree_drift dirty_drift src_missing src_unreachable
                                  uts_dup（同串不同二进制）num_ne_tag（源提交上无任何同名 vkNN ref）
                                  uts_lvs（镜像内 LOCALVERSION 的 vkNN ≠ 源提交 vk tag ⇒ uname 会说谎）
                                  unversioned（无版本号的“当前拷贝”）
  软问题（WARN）：no_manifest tree_head_missing tree_head_diff src_no-sha kbin_shared unversioned
                                  slot_dump（A/B 槽转储，见下）
  生效时刻之前的存量一律汇总为 WARN（欠账清单就在表里，逐镜像登记在
  kernel/build/versions/vk-ledger-known-issues.tsv）。可用 VK_RULE_EPOCH 覆盖生效时刻。

源树不在盘（2026-11-19 起，见下）时的第三种状态 —— **暂不可核 ≠ 核过没问题**：
  优先核对 geekidos-linux/。仅在主仓查不到提交时，完整的带号构建还可用
  kernel/cache/src/ 下独立仓的同名 tag 实证（见 cached_source），不是归档豁免。
  无实证的 src_missing 是**不可核**，不是**核对失败**。直接白名单跳过等于把
  「读不出」当成「没问题」。故：只有 `kernel/build/versions/kernel-src-archive.tsv` 里**逐行登记、
  且 build / image / src_sha 三列与现扫描逐字一致**的行才降级为 WARN；表外的新行、
  或 sha 对不上的行一律仍按 src_missing 判 FAIL（防静默白名单）。新鲜度门同步降级：
  只比对**不依赖源树的列**（C=2），src_ref/src_tag/号标签这类树派生列不参与比对。
  恢复源树后，登记表不会被自动忽略 —— 树在盘时它必须为空（否则 imply 陈旧登记）。

两类补充口径（2026-10-08 二次对账，见 vk-registry.tsv 注记）：
  * **uts_lvs**：`uname -r` 里写着 `-vkNN-` 而该内核源提交的 vk tag 集合里没有 NN，就是
    「设备侧读到假号」。历史 14 个镜像（vk50 / vk54 系列 / vk56-57-slim / vk58* / vk59*）
    全在生效时刻之前 → 计为存量欠账；此后新构建踩到即 FAIL。
    源提交尚无 vk tag 时不判（无从判），所以在途未收口的号不受影响。
  * **槽位转储**：`device/out/` 里非 `boot-elden*` 的镜像此前被整类跳过，理由是「boot_b-*/dtbo-dummy
    无内核载荷」——实测**只有 dtbo-dummy 真无载荷**，`boot_b-live` / `boot_b-before-cdsp-*` /
    `boot_b-vk49` 里都压着内核，属于账外资产。现以 `(slot-dump)` 行入账：只登记事实
    （UTS / kbin / 源 tag），不参与构建号规则（永不 FAIL），因为命名规则约束的是构建载具。
"""
import collections
import glob
import hashlib
import os
import re
import subprocess
import sys

# VK_ROOT：仓库根覆盖（默认 = 本文件上级目录）。用于在 lane/worktree 里跑**已安装的脚本**
# 去对账**主仓或另一份树**的镜像（验收 A/B、缓存重建、CI 式对账），而无需复制 4 G 的 device/out/。
ROOT = os.environ.get('VK_ROOT') or os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', '..'))
OUT = os.path.join(ROOT, 'device', 'out')
# 归档目录（scripts/out-archive.py 把 device/out/ 里的历史镜像 mv 到这里）。
# 归档件**仍参与身份扫描**：文件内容不变、只换路径；账表 image 列是 basename，
# 因此按 basename 排序后扫出来的行与归档前逐行一致 ⇒ §5d 新鲜度门（--check）保持 0，
# 而 `.manifest` 一律留在 device/out/（入库、是身份账），故 manifest 查找要回退到 device/out/。
ARCHIVE_GLOB = os.path.join(ROOT, 'device', 'backup', 'out-history-*')
REG = os.path.join(ROOT, 'kernel', 'build', 'versions', 'vk-registry.tsv')
KERNEL = os.path.join(ROOT, 'kernel', 'geekidos-linux')
TSV = os.path.join(ROOT, 'kernel', 'build', 'versions', 'vk-kernel-identity.tsv')
# 源树「已档/已删」登记表（companion of TSV）：见 src_archive() 与文件头注释。
SRC_ARCHIVE = os.path.join(ROOT, 'kernel', 'build', 'versions', 'kernel-src-archive.tsv')
INFLIGHT = os.path.join(ROOT, 'kernel', 'build', 'versions', 'vk-identity-inflight.txt')
# 退役登记表（2026-11-29 lane H）：device/out/ 里**真删**的镜像逐件登记（image/date/reason/sha256/
# deleted_by）。与 out-archive.py 的「mv 归档」不同，退役件**不在任何扫描目录里**（不在 device/out/、
# 也不在 device/backup/out-history-*），所以 out_images() 扫不到 ⇒ 身份表里它的行会「悬空」。
# 门对悬空行的口径：在 retired 表里 = 已知退役（不 FAIL，§5d 报退役清单）；不在 = 真丢件
# （FAIL，判别力保留）。新鲜度比对同步退役感知：双侧剔除退役行 + 剥掉跨件耦合的聚合 flag
# （kbin_sharedN/uts_dupN 是按「当时全部在场镜像」算的，退役后剩余行的计数值必然变——
# 剥的是**可从全场重算的派生聚合**，kbin_sha/src_sha/UTS 等逐件事实列仍逐字节比对，
# 篡改任一件 sha 依旧判红）。**身份表本身永不重生成**（禁令见 MEMORY.md 2026-10-17/11-05）。
RETIRED = os.path.join(ROOT, 'kernel', 'build', 'versions', 'vk-kernel-identity-retired.tsv')
# 云盘归档台账（2026-12-04 lane G）：`remote` 列的唯一真源，供退役对账的 WARN 文案指路。
# 读不到 / 缺列 ⇒ 文案退回「台账未登记」（诚实降级，不编造恢复位置）。
OFFSITE = os.path.join(ROOT, 'device', 'versions', 'offsite-archives.tsv')
# 退役件 reason 列的前缀：`offsite:<云端归档键>` = 「本地已删、实物在云盘」，与「真删且无副本」
# 分开报（前者 WARN、后者 OK），两者都**不**算真丢件。
OFFSITE_PREFIX = 'offsite:'

COLS = ['build', 'image', 'reg', 'img_uts', 'kbin_sha', 'src_sha', 'src_ref',
        'src_tag', 'tree_head', 'tree_state', 'flag']


def out_images():
    """device/out/ + 归档目录里全部 *.img，按 basename 排序（= 归档之前的顺序）。"""
    ps = []
    for d in [OUT] + sorted(glob.glob(ARCHIVE_GLOB)):
        ps += glob.glob(os.path.join(d, '*.img'))
    return sorted(ps, key=os.path.basename)


def manifest_for(img):
    """镜像对应的 .manifest 路径：同目录优先，其次 device/out/（归档件的账留在 device/out/ 入库）。"""
    base = os.path.basename(img)[:-len('.img')] + '.manifest'
    for p in (img[:-len('.img')] + '.manifest', os.path.join(OUT, base)):
        if os.path.exists(p):
            return p
    return img[:-len('.img')] + '.manifest'


def git(*a):
    return subprocess.run(('git', '-C', KERNEL) + a, capture_output=True,
                          text=True).stdout


def load_registry():
    nums = set()
    if os.path.exists(REG):
        for line in open(REG, errors='replace'):
            # 号后可能是 TAB（vk161）也可能是 '-'+标签（vk137-q28base / vk162-fstype）：
            # 旧正则只认 TAB ⇒ 带标签的构建号永远「未登记」，check-doctor 每轮误报 FAIL。
            m = re.match(r'^vk(\d+)(?!\d)', line)
            if m:
                nums.add(int(m.group(1)))
    return nums


def _retired_rows():
    """kernel/build/versions/vk-kernel-identity-retired.tsv → [(image, reason), …]（保住列序，供分组用）。

    表头注释行（#）与表头行（image\t…）跳过；文件不存在 = 没有退役件（旧行为不变）。
    """
    rows = []
    try:
        with open(RETIRED, errors='replace') as fh:
            for line in fh:
                if line.startswith('#') or not line.strip():
                    continue
                cols = line.rstrip('\n').split('\t')
                if cols and cols[0].strip() and cols[0].strip() != 'image':
                    rows.append((cols[0].strip(),
                                 cols[2].strip() if len(cols) > 2 else ''))
    except OSError:
        pass
    return rows


def retired_images():
    """已退役镜像 basename 集合（第 1 列 image）——口径与 offsite 分组无关，两侧都算退役。"""
    return {img for img, _ in _retired_rows()}


def offsite_remotes():
    """device/versions/offsite-archives.tsv → {归档键: 恢复位置}（第 1 列 = 键，第 2 列 = 恢复位置）。

    表里没有的键 ⇒ 调用方文案写「台账未登记」，不猜一个路径出来。
    """
    out = {}
    try:
        with open(OFFSITE, errors='replace') as fh:
            lines = [l for l in fh if not l.startswith('#') and l.strip()]
        head = [c.strip() for c in lines[0].rstrip('\n').split('\t')] if lines else []
        for line in lines[1:]:
            cols = [c.strip() for c in line.rstrip('\n').split('\t')]
            if len(cols) >= 2 and cols[0] and cols[0] != head[0]:
                out[cols[0]] = cols[1]
    except (OSError, IndexError):
        pass
    return out


def inflight_patterns():
    """在途构建清单原始条目（一行一个 basename，含 `*`/`[`/`?` 的按 glob 处）。

    为什么要 glob：在途 lane 会连续 alloc 新号（2026-10-08 观察到 vk65→vk69 在一个
    子会话内连发），逐文件登记等于每天追写、而且新生成的那一瞬间门禁会误报。
    责任形式：登记人必须把范围写窄（如 `vk6[5-9]` 只覆盖 vk65–vk69）并写明收口后删除。
    """
    if not os.path.exists(INFLIGHT):
        return []
    return [l.split('#')[0].strip() for l in open(INFLIGHT)
            if l.strip() and not l.strip().startswith('#')]


def inflight_images():
    """展开后的在途镜像 basename 集合：不进新鲜度门，也不进硬拦，避免跨会话误击。"""
    pats = inflight_patterns()
    magic = lambda p: any(c in p for c in '*?[')        # 不依赖 glob.has_magic（新版本已废弃）
    out = {p for p in pats if not magic(p)}
    for p in (p for p in pats if magic(p)):
        out |= {os.path.basename(x) for x in glob.glob(os.path.join(OUT, p))}
    return out


def known_issues():
    """kernel/build/versions/vk-ledger-known-issues.tsv → {build: {kind, ...}}。

    check-doctor §5c 早先就用这张表把已审在案的 tree_drift/dirty_drift/no_manifest 降为 WARN；
    §5d 的硬错门过去只认「在途豁免」（vk-identity-inflight.txt，语义=还没收口的在途构建），
    于是「**已定案但故意保留**的硬错」无处登记（典型：为让零写盘 fastboot boot 能加载在机模块，
    测试内核刻意复用 boot_b 的 UTS 串 ⇒ boot_b 被牵连成 uts_dup）。
    现让两个门共用同一张表：在版本账本里显式登记 kind（前缀匹配 flag）才降级，
    没登记一律 FAIL。豁免面从「临时在途」扩到「经审计的例外」，仍需人往受控文件里写一行。
    """
    p = os.path.join(ROOT, 'kernel', 'build', 'versions', 'vk-ledger-known-issues.tsv')
    out = collections.defaultdict(set)
    try:
        with open(p, errors='replace') as fh:
            for line in fh:
                if line.startswith('#') or not line.strip():
                    continue
                cols = line.rstrip('\n').split('\t')
                if len(cols) >= 2 and cols[1].strip():
                    out[cols[0].strip()].add(cols[1].strip())
    except OSError:
        pass
    return out


def kernel_refs():
    """(主线可达集, 任意 ref 可达集) —— 用来判定镜像内 sha 属于哪条线。"""
    return set(git('rev-list', 'HEAD').split()), set(git('rev-list', '--all').split())


def containing_refs(full):
    """非主线 sha 的归属 ref（只在少数儿上调）。archive/* 留档 tag 不算归属。"""
    out = git('for-each-ref', '--contains', full, '--format=%(refname:short)').split()
    return [r for r in out if not r.startswith('archive/')] or out


def _ref_deref(pattern):
    m = {}
    for line in git('for-each-ref', pattern,
                    '--format=%(refname:short)\t%(objectname)\t%(*objectname)').splitlines():
        parts = line.split('\t')
        if len(parts) != 3:
            continue
        name, obj, deref = parts
        sha = deref or obj          # annotated → 指向的 commit；lightweight/分支 → 就是 commit
        if sha:
            m.setdefault(sha, []).append(name)
    return m


def tag_map():
    """{commit: [tag名]}，**只 refs/tags**。annotated 走 %(*objectname)，
    **lightweight 只有 %(objectname)**，两者都得收（vk64 就是别的会话打的 lightweight tag）。"""
    return _ref_deref('refs/tags')


def points_at_map():
    """{commit: [ref名]} = 所有**指在**该提交上的 ref（分支头 + tag，archive/* 除外）。
    号↔源对齐用它：分支头也是证据（elden/vk53-hw 的头就是 vk64 提交）。"""
    m = {}
    for pat in ('refs/heads', 'refs/tags'):
        for sha, names in _ref_deref(pat).items():
            m.setdefault(sha, []).extend(n for n in names if not n.startswith('archive/'))
    return {k: sorted(set(v)) for k, v in m.items()}


def cached_source(img, build, src, uts, kbin, mf):
    """独立内核仓：同名 tag 唯一、可达，且与成品 UTS、manifest 全长提交一致。

    不借用 manifest 中的路径，不跟随软链、不联网。查不到、重名或断链仍报 missing；
    不能仅凭另一棵树碰巧含同一祖先提交，替旧镜像补写身份。
    """
    head = mf.get('kernel_git_head', '')
    digest = mf.get('kernel_payload_sha256', '')
    if not (re.fullmatch(r'vk[1-9]\d*', build) and mf.get('version') == build
            and re.fullmatch('[0-9a-f]{40}', head) and len(src) >= 12 and head.startswith(src)
            and mf.get('kernel_git_state') == 'clean' and mf.get('kernel_release') == uts
            and ('-' + build + '-') in uts and '-dirty' not in uts
            and re.fullmatch('[0-9a-f]{64}', digest) and digest[:12] == kbin):
        return None

    found = None
    root = os.path.join(ROOT, 'kernel', 'cache', 'src')
    for repo in sorted(glob.glob(os.path.join(glob.escape(root), '*'))):
        db = os.path.join(repo, '.git')
        if not os.path.isdir(db) or os.path.islink(repo) or os.path.islink(db):
            continue
        gitdir = ['git', '--no-lazy-fetch', '--no-replace-objects', '--git-dir=' + db]
        tag = 'refs/tags/' + build
        probe = subprocess.run(gitdir + ['show-ref', '--verify', '--quiet', tag], capture_output=True)
        if probe.returncode == 1:
            continue
        if probe.returncode or found is not None:
            return None
        for rev in (tag, src):
            obj = subprocess.run(gitdir + ['rev-parse', '--verify', rev + '^{commit}'],
                                 capture_output=True, text=True)
            if obj.returncode or obj.stdout.strip() != head:
                return None
        if subprocess.run(gitdir + ['fsck', '--connectivity-only', '--no-reflogs',
                                    '--no-dangling', head], capture_output=True).returncode:
            return None
        found = 'cache/src/%s:%s' % (os.path.basename(repo), tag)
    # 不把身份表的 12 位摘要/磁盘缓存当成新来源的充分证据。
    if found and _payload_raw(img, full=True) == (uts, digest, 'ok'):
        return found
    return None


_PAYLOAD_CACHE = {}

# ---- 跨调用载荷缓存（2026-11-05 脚本审计）----
# check-doctor 每轮都跑 `vk-identity.py --all`，而 device/out/*.img 绝大多数是**已归档、不再变动**
# 的历史镜像；旧版每轮重新 gzip 解压全部 129 个镜像（即使 8 进程并行仍 ~3.3 s，串行时代
# 曾 ~110 s）。解压结果只依赖文件内容 ⇒ 用 (path, size, mtime_ns) 做键持久化到磁盘缓存，
# 稳态下零解压（实测 3.3 s → 0.2 s）。
#   失效条件：文件被原地重建（size 或 mtime 变）/ 缓存 schema 升级 / 显式关闭。
#   关闭：`VK_PAYLOAD_CACHE=off` 或 `--no-cache`（调试、怀疑缓存脏时用）。
_CACHE_VER = 1
_CACHE_PATH = os.environ.get('VK_PAYLOAD_CACHE') or ''
if _CACHE_PATH == 'off':
    _CACHE_PATH = ''
_disk = None
_disk_dirty = False


def _cache_path():
    """缓存默认落在**仓库外**（$XDG_CACHE_HOME/elden-doctor/<root 哈希>/）。

    为什么不放仓库里 `$ROOT/.cache/`：`scripts/check-layout.sh`（§14）要求根目录每个条目
    都在 device/archive/2026-12-25-ledgers/layout.tsv 登记 ⇒ 一个工具随手建的 `.cache/` 会把门禁弄成 FAIL。
    缓存是可再生产物，本来就该跟着机器走，而不是跟着 git 走。
    """
    if _CACHE_PATH:
        return _CACHE_PATH
    return os.path.join(_cache_dir(), 'vk-payload.json')


def _cache_dir():
    base = os.environ.get('XDG_CACHE_HOME') or os.path.join(os.path.expanduser('~'), '.cache')
    tag = hashlib.sha256(ROOT.encode()).hexdigest()[:8]      # 每棵树一份（lane/worktree 互不干扰）
    return os.path.join(base, 'elden-doctor', tag)


def _disk_cache():
    global _disk
    if _disk is None:
        _disk = {}
        p = _cache_path()
        if p:
            try:
                import json
                raw = json.load(open(p, encoding='utf-8'))
                if raw.get('ver') == _CACHE_VER:
                    _disk = raw.get('entries', {})
            except Exception:
                _disk = {}
    return _disk


def _cache_key(path):
    try:
        st = os.stat(path)
    except OSError:
        return None
    return [st.st_size, st.st_mtime_ns]


def _disk_get(path):
    key = _cache_key(path)
    ent = _disk_cache().get(path)
    if key and ent and ent[:2] == key and len(ent) == 5:
        return (ent[2] or None, ent[3], ent[4])
    return None


def _disk_put(path, res):
    global _disk_dirty
    key = _cache_key(path)
    if key is None:
        return
    _disk_cache()[path] = key + [res[0], res[1], res[2]]
    _disk_dirty = True


def _disk_flush():
    """原子写回；顺带剪掉已不存在的镜像条目（缓存文件不会无限长）。"""
    global _disk_dirty
    if not _disk_dirty or not _disk_cache():
        return
    import json
    entries = {p: v for p, v in _disk_cache().items() if os.path.exists(p)}
    p = _cache_path()
    try:
        os.makedirs(os.path.dirname(p), exist_ok=True)
        tmp = p + '.tmp.%d' % os.getpid()
        with open(tmp, 'w', encoding='utf-8') as fh:
            json.dump({'ver': _CACHE_VER, 'entries': entries}, fh, ensure_ascii=False)
        os.replace(tmp, p)
        _disk_dirty = False
    except OSError:
        pass


import atexit
atexit.register(_disk_flush)


def _payload_raw(path, *, full=False):
    """boot.img 的内核载荷 → (uts|None, kbin_sha12（full 时完整 SHA256）, status)。

    status ∈ {'ok', 'absent', 'corrupt'}：
      ok      = 解出内核且含 UTS
      absent  = 确实没有内核载荷（如 dtbo-dummy —— 非 Android boot 镜像）
      corrupt = **是 Android boot 镜像、按头里的 kernel_size 切出内核段，但解不出来**
                （CRC 坏 / 段截断 / 结构错）。2026-10-15 增：此前这类会被静默归入
                absent ⇒ 「(无内核载荷)」+ `skip`，**免于身份核对**，把「读不出」伪装成
                「没有」。实测 device/out/boot-elden-e3-dailycfg.img：头合法（ANDROID!,
                kernel_size=20800279），首段 gzip magic 在 4096，但解压 CRC 失败、
                0 字节可恢复 —— 这是「坏镜像」，不是「无内核」。
    """
    import struct
    import zlib

    def digest(data):
        sha = hashlib.sha256(data).hexdigest()
        return sha if full else sha[:12]

    try:
        d = open(path, 'rb').read()
    except OSError:
        return None, '', 'absent'

    # 1) 先按 Android boot header 精确定位内核段（比扫 magic 可靠）
    if d[:8] == b'ANDROID!':
        ks = struct.unpack('<I', d[8:12])[0]
        if ks:
            seg = d[4096:4096 + ks]
            try:
                k = zlib.decompressobj(wbits=16 + zlib.MAX_WBITS).decompress(seg, 512 << 20)
            except Exception:
                return None, '', 'corrupt'      # 有内核段但读不出 → 明确报坏，不静默放过
            m = re.search(rb'Linux version (\S+)', k)
            if m:
                uts = m.group(1).decode('latin1').split(' ')[0]
                return uts or None, digest(k), 'ok'
            return None, '', 'corrupt'

    # 2) 兼容非 Android 头的裸载荷（如 dtbo）：退化为扫 magic，任一命中即可
    start = 0
    while True:
        i = d.find(b'\x1f\x8b\x08', start)
        if i < 0:
            return None, '', 'absent'
        start = i + 1
        try:
            k = zlib.decompressobj(wbits=16 + zlib.MAX_WBITS).decompress(d[i:], 512 << 20)
        except Exception:
            continue
        m = re.search(rb'Linux version (\S+)', k)
        if m:
            uts = m.group(1).decode('latin1').split(' ')[0]
            return uts or None, digest(k), 'ok'
    return None, '', 'absent'


def payload(path):
    """带两层缓存的载荷抽取：进程内 dict + 跨调用磁盘缓存（未变动的镜像零解压）。
    §5 版本账与 §5d 身份表共用同一结果。"""
    if path not in _PAYLOAD_CACHE:
        cached = _disk_get(path)
        if cached is None:
            cached = _payload_raw(path)
            _disk_put(path, cached)
        _PAYLOAD_CACHE[path] = cached
    return _PAYLOAD_CACHE[path]


def prefill_payloads(paths):
    """并行预填载荷缓存：gzip 解压曾是 check-doctor 墙钟的大头。

    ~129 个镜像串行解压约 30 s，8 进程 ~3.3 s；磁盘缓存命中时 **0 解压**。
    """
    todo = []
    for p in paths:
        if p in _PAYLOAD_CACHE:
            continue
        cached = _disk_get(p)
        if cached is not None:
            _PAYLOAD_CACHE[p] = cached
        else:
            todo.append(p)
    if not todo:
        return
    res = []
    try:
        import multiprocessing as mp
        jobs = min(os.cpu_count() or 1, 8)
        if jobs > 1 and len(todo) > 1:
            with mp.Pool(jobs) as pool:
                res = pool.map(_payload_raw, todo, chunksize=1)
    except Exception:
        res = []
    if not res:
        res = [_payload_raw(p) for p in todo]
    for p, r in zip(todo, res):
        _PAYLOAD_CACHE[p] = r
        _disk_put(p, r)


def manifest(path):
    d = {}
    try:
        for line in open(path, errors='replace'):
            if '=' in line and not line.startswith('#'):
                k, v = line.rstrip('\n').split('=', 1)
                d[k.strip()] = v.strip()
    except OSError:
        pass
    return d


HARD = ('tree_drift', 'dirty_drift', 'payload_mismatch', 'src_missing', 'src_unreachable',
        'uts_dup', 'num_ne_tag', 'uts_lvs')
# unversioned = device/out/boot-elden.img 这类**无版本号当前拷贝**。它是 device/scripts/build-boot.sh 的
# 默认输出名（-o $OUT/boot-elden.img），每次构建都会重生，不是人忘改名 —— 所以**不拦构建**，
# 只汇成一条 WARN 提请收口（改名/删除）。“号必须入名”靠命名规则约束，不靠罚这个兵物。
NOTE = ('unversioned',)
EPOCH = float(os.environ.get('VK_RULE_EPOCH', 1791388800))     # 2026-10-08 00:00 本地时区


def is_hard(flag):
    return any(flag.startswith(h) for h in HARD) and not flag.startswith(NOTE)


def src_tree_present():
    """本机是否有可用于核对的内核源树（geekidos-linux/ 或 linux/ 软链指向的树）。

    只看「目录在不在 + 是不是个 git 仓」，不看 refs：树在但 refs 坏了是另一类错
    （src_unreachable，仍然该 FAIL），与「树被删」不能混。
    """
    for p in (KERNEL, os.path.join(ROOT, 'kernel', 'linux')):
        if not os.path.isdir(p):
            continue
        r = subprocess.run(('git', '-C', p, 'rev-parse', '--git-dir'),
                           capture_output=True, text=True)
        if r.returncode == 0 and r.stdout.strip():
            return True
    return False


def src_tree_partial():
    """本机源树在，但历史不全（slim bundle 归档，2026-11-21 实测 18 条祖先断链）。

    为什么需要这个第四态：`device/backup/git-slim-20261113/*.bundle` 是 `--filter=blob:none` 的瘦包，
    `git bundle unbundle` 能落全部 refs 与 tip 的树/blob，但 `rev-list --all` 会在断链处 abort
    ⇒ 每一行都变成 src_unreachable。这与「树被删」同属**不可核**；上面说的「树在但 refs 坏了
    仍然该 FAIL」指的是**本地 refs 矛盾**，不是**归档本身残缺** —— 后者不因多看几眼而变好，需网络补洞。
    故只在**登记表完整覆盖**时把它当降级依据（表外新行仍 FAIL）。

    判据（两条都走命令，不看记忆）：`git rev-list --all --count` rc≠0，或
    `git fsck --connectivity-only` 报 broken link。
    """
    p = KERNEL if os.path.isdir(KERNEL) else os.path.join(ROOT, 'kernel', 'linux')
    if not os.path.isdir(p):
        return False
    r = subprocess.run(('git', '-C', p, 'rev-list', '--all', '--count'),
                       capture_output=True, text=True)
    if r.returncode != 0:
        return True
    f = subprocess.run(('git', '-C', p, 'fsck', '--connectivity-only'),
                       capture_output=True, text=True)
    return 'broken link' in f.stderr or '损坏的链接' in f.stderr


def src_archive():
    """kernel/build/versions/kernel-src-archive.tsv → {build: {'image':…, 'src_sha':…}}。

    这张表回答的问题是「这些行的源提交**当下不可核**」而不是「核过没问题」：
    每行都是镜像内 UTS 自带的事实（build / image / src_sha 均可离线从镜像重算），
    缺的只是「该 sha 在源树里是否可达 / 该提交上有哪些 vk tag」这两个需要源树的判断。
    表头注释带删除日期、仓库证据与恢复命令 —— 复核口径见该文件。
    """
    d = {}
    try:
        with open(SRC_ARCHIVE, errors='replace') as fh:
            for line in fh:
                if line.startswith('#') or not line.strip():
                    continue
                cols = line.rstrip('\n').split('\t')
                if len(cols) < 3 or cols[0] == 'build':
                    continue
                d[cols[0].strip()] = {'image': cols[1].strip(), 'src_sha': cols[2].strip()}
    except OSError:
        pass
    return d


# 不依赖源树的列（可离线从镜像/manifest 重算）：build image reg img_uts kbin_sha src_sha
# tree_head tree_state。src_ref / src_tag 需要 git refs；flag 里的 src_* / num_ne_tag /
# uts_lvs 也由 refs 派生 ⇒ 降级比对时一律剔除。
_OFFLINE_COLS = (0, 1, 2, 3, 4, 5, 8, 9)
_TREE_FLAGS = ('src_', 'num_ne_tag', 'uts_lvs')


def _offline_line(line):
    p = line.split('\t')
    if len(p) < 11:
        return line
    # 'ok' 只是「本行没有逐行标记」的占位（有标记时不写），归一下再比，否则降级比对
    # 会因为一个占位符而永远报不一致（实测：dtbo1 旧行 'ok|kbin_shared4' vs 新行 'kbin_shared4'）。
    flags = [f for f in p[10].split('|') if f and f != 'ok' and not f.startswith(_TREE_FLAGS)]
    return '\t'.join([p[i] for i in _OFFLINE_COLS] + ['|'.join(flags)])


def src_archive_complete(rows):
    """登记表是否覆盖了现扫描里每一个「有源提交」的行（三列逐字相等）。

    不完整 ⇒ 降级无效（新鲜度门只能报 C=1），因为「没登记」与「不可核」在表里无法区分。
    """
    arch = src_archive()
    for r in rows:
        if len(r) < 11 or not r[5] or r[5] == '-':
            continue
        if any(f in r[10] for f in ('slot_dump', 'skip', 'no-payload')):
            continue
        rec = arch.get(r[0])
        if not rec or rec.get('image') != r[1] or rec.get('src_sha') != r[5]:
            return False
    return True


def gate_lines(rows, skip_names):
    """只拦住新构建；存量欠账汇总成 WARN。返回 [(status, msg), ...]，契约同 check-doctor §5。"""
    out = []
    new_hard, legacy, held, noted, exempt = [], 0, [], [], []
    unreadable = []
    known = known_issues()
    # 源树不在盘 ⇒ src_* 是「不可核」而不是「核不上」。只有逐行登记且三列逐字一致的行降级。
    # 源树不在盘（2026-11-19）或**在盘但历史残缺**（2026-11-21，slim bundle 18 条祖先断链 ⇒
    # rev-list --all abort ⇒ 每行 src_unreachable）⇒ src_* 是「不可核」而不是「核不上」。
    # 只有逐行登记且三列逐字一致的行降级；表外新行仍 FAIL。
    arch = {} if (src_tree_present() and not src_tree_partial()) else src_archive()
    archived, unregistered = [], []
    # 归档件不在 device/out/：按 basename 建立“账表 image 列 → 实际路径”的索引，
    # 否则 §5d 的“新构建 vs 存量欠账”归类会把归档件误当存量而放宽。
    img_index = {os.path.basename(p): p for p in out_images()}
    for r in rows:
        img = img_index.get(r[1]) or os.path.join(OUT, r[1])
        name = r[0] if r[0] != '(unversioned)' else r[1]
        flags = r[10].split('|')
        # 内核段不可读 = 坏镜像（2026-10-15 增）：必须显式报出，不得静默归入「无载荷」。
        # 这类镜像**免于一切身份核对**，若不出声就等于「读不出」被当成「没问题」。
        if 'kernel-unreadable' in flags:
            unreadable.append(r[1])
        if any(f.startswith(NOTE) for f in flags):
            noted.append(r[1])
            # NOTE 类（目前 = 无版本号默认拷贝）不参与硬拦：它无号可校，内容跟着本次构建漂，
            # 拦它等于拦构建本身（同一构建的带号镜像已被校）。“号必须入名”靠命名规则约束人。
            continue
        hard = [f for f in flags if is_hard(f)]
        # 源树已档/已删（2026-11-19，见 kernel/build/versions/kernel-src-archive.tsv）：
        # 只把 src_* 这一项从硬错里摘出来，**其它硬错（如 payload_mismatch）照旧 FAIL**；
        # 表外的新行 / sha 对不上的行不降级（强约束：登记表是第一手证据，不是通配符）。
        if arch and any(f.startswith('src_') for f in hard):
            rec = arch.get(name)
            if rec and rec.get('image') == r[1] and rec.get('src_sha') == r[5]:
                hard = [f for f in hard if not f.startswith('src_')]
                archived.append('%s(%s)' % (name, r[5] or '-'))
            else:
                # 已由下面那条 FAIL 点名，这里不再把 src_* 塞回硬错列表（同因两报会把 FAIL 数翻倍，
                # 让人误以为出了两类问题）。其它硬错（payload_mismatch 等）不受影响。
                unregistered.append('%s(%s)' % (name, r[5] or '-'))
                hard = [f for f in hard if not f.startswith('src_')]
        # 版本账本已登记的例外（kind 前缀匹配）→ 降 WARN，不拦构建也不静默吞掉
        kinds = known.get(name, ())
        reg = [f for f in hard if any(f.startswith(k) for k in kinds)]
        if reg:
            exempt.append('%s(%s)' % (name, ','.join(reg)))
            hard = [f for f in hard if f not in reg]
        if not hard:
            continue
        if r[1] in skip_names:
            held.append('%s(%s)' % (name, ','.join(hard)))
        elif os.path.exists(img) and os.path.getmtime(img) >= EPOCH:
            new_hard.append('%s: %s' % (name, ','.join(hard)))
        else:
            legacy += 1
    if new_hard:
        for s in new_hard:
            out.append(('FAIL', '新构建踩到硬错（命名/溯源规则 2026-10-08）→ %s' % s))
    else:
        out.append(('OK', '生效时刻之后的镜像无硬错（在途豁免 %d 个）' % len(held)))
    if archived:
        out.append(('WARN', '源树不可核（geekidos-linux/ 不在盘，或 2026-11-21 恢复的 slim bundle '
                            '历史残缺）：%d 行身份**暂不可核**、'
                            '不是核过没问题 —— 逐行登记见 kernel/build/versions/kernel-src-archive.tsv'
                            '（kernel/cache/build/image/src_sha 三列与现扫描逐字一致才降级；恢复/补齐命令见该文件头）：%s'
                    % (len(archived), ' '.join(archived))))
    if unregistered:
        out.append(('FAIL', '源树缺失且未在 kernel/build/versions/kernel-src-archive.tsv 逐行登记'
                            '（无法证明是「暂不可核」）→ %s' % ' '.join(unregistered)))
    if held:
        out.append(('WARN', '在途豁免（收口后从 vk-identity-inflight.txt 删掉）：%s' % ' '.join(held)))
    if exempt:
        out.append(('WARN', '账本已登记的例外（理由见 vk-ledger-known-issues.tsv）：%s' % ' '.join(exempt)))
    if unreadable:
        out.append(('WARN', '内核段不可读（boot 镜像但载荷解不出 ⇒ 该镜像免于身份核对，'
                            '勿再据其做构建身份判断；重出该镜像或从 device/out/ 移除）：%s'
                    % ' '.join(unreadable)))
    if legacy:
        out.append(('WARN', '存量欠账 %d 个镜像有硬错（逐镜像见 vk-kernel-identity.tsv / '
                    'vk-ledger-known-issues.tsv）' % legacy))
    if noted:
        out.append(('WARN', '无版本号构建拷贝 %d 个（build-boot.sh 默认产物，不拦构建；收口时改名或删）：%s'
                    % (len(noted), ' '.join(noted))))
    # 号↔registry 覆盖：有镜像的构建号必须在 registry，否则 lane.sh alloc（只读本表 max）
    # 会发出已存在的旧号 → 撞号（vk65–70 段记录过的“误发旧号”事故）。
    reg = load_registry()
    unreg = []
    for r in rows:
        m = re.match(r'^vk(\d+)', r[0])
        if not m:
            continue
        if int(m.group(1)) <= 50:        # vk50 = registry seed，之前的 vk42/47 历史号不回溯
            continue
        if int(m.group(1)) in reg or r[1] in skip_names:
            continue
        unreg.append(r[0])
    if unreg:
        out.append(('FAIL', '有镜像但 registry 无号（收口必补登，否则 alloc 会撞号）：%s'
                    % ' '.join(sorted(set(unreg)))))
    else:
        out.append(('OK', 'registry 覆盖所有 ≥vk51 的现存构建号'))
    # 退役对账（2026-11-29 lane H）：身份表有行、扫描（device/out/ + device/backup/out-history-*）里无文件的
    # 悬空行分两路——在 retired 登记表里 = 已知退役（OK，报逐件 basename 供审账，不 FAIL）；
    # 不在 = 真丢件（FAIL：表↔盘失去对账，换机/误删必须显式报红，不得静默）。
    retired = retired_images()
    reasons = dict(_retired_rows())       # image -> reason（第 3 列），用于 offsite 分组
    scanned = {r[1] for r in rows}
    table_imgs = set()
    try:
        with open(tsv_path(), errors='replace') as fh:
            for line in fh:
                p = line.rstrip('\n').split('\t')
                if len(p) > 1 and p[1] and p[1] != 'image':
                    table_imgs.add(p[1])
    except OSError:
        pass
    missing = table_imgs - scanned - skip_names
    gone = missing & retired
    gone_ok = sorted(gone)
    gone_bad = sorted(missing - retired)
    if gone_bad:
        out.append(('FAIL', '身份表有行但镜像文件缺失且未登记退役'
                            '（真丢件；若是按计划删除，先补 kernel/build/versions/vk-kernel-identity-retired.tsv）→ %s'
                    % ' '.join(gone_bad)))
    # 退役两路分开报（2026-12-04 lane G）：reason 以 `offsite:` 开头 = 实物在云盘归档（本地已删、
    # 可恢复）⇒ WARN，不得混进「已退役（真删、无副本）」的 OK 文案里说成同一回事；其余退役行
    # 文案逐字不变。判别力仍由上面那条 FAIL 保有（未登记的名字照旧红）。
    off = sorted(n for n in gone_ok
                 if (reasons.get(n) or '').startswith(OFFSITE_PREFIX))
    gone_ok = [n for n in gone_ok if n not in set(off)]
    if off:
        rem = offsite_remotes()
        # reason = `offsite:<本表第 1 列归档键>` + 可选括注（如 ' (file.tar.zst)'）⇒ 键取到空格前。
        keys = sorted({reasons[n][len(OFFSITE_PREFIX):].split()[0] for n in off})
        where = '；'.join('%s ⇒ %s' % (k, rem.get(k) or '台账 device/versions/offsite-archives.tsv 未登记该键')
                        for k in keys)
        out.append(('WARN', '云盘归档 %d 件（本地已删，可在 %s 恢复；台账 '
                            'device/versions/offsite-archives.tsv，逐件 sha 账见 kernel/build/versions/vk-kernel-identity-retired.tsv 的'
                            ' offsite 行）：%s'
                    % (len(off), where, ' '.join(off))))
    if gone_ok:
        out.append(('OK', '已退役镜像 %d 件（device/out/ 无文件，逐件登记见 '
                          'kernel/build/versions/vk-kernel-identity-retired.tsv；身份表行保持原状不抽走）：%s'
                    % (len(gone_ok), ' '.join(gone_ok))))
    return out


def tsv_path():
    return TSV


def fresh_compare(text, skip_names, tsv=TSV, degraded=False):
    """text 与已提交 TSV 的**行集合**比对 → (ok, 表独有, 扫描独有)。

    2026-12-10 改成顺序无关：原实现按**行序**比 `a == b`，于是「把新行追加到表尾」
    （表的历史顺序）与「扫描按 basename 排序」必然不同 ⇒ 明明内容一致也报「过期」，
    逼人去 `vk-identity.py > 身份表` 整表重生成 —— 而重生成会**丢掉已归档/退役镜像的行**
    （它们不在扫描目录里），这就是一直挂着的「清空整表」隐患。行序不是事实，不该参与判定。
    """
    a, b = _fresh_pair(text, skip_names, tsv, degraded)
    sa, sb = sorted(a), sorted(b)
    if sa == sb:
        return True, [], []
    return False, sorted(set(a) - set(b)), sorted(set(b) - set(a))


def fresh(text, skip_names, tsv=TSV, degraded=False):
    """旧接口：只要布尔结论（顺序无关）。判据细节见 fresh_compare。"""
    ok, _, _ = fresh_compare(text, skip_names, tsv=tsv, degraded=degraded)
    return ok


def _fresh_pair(text, skip_names, tsv=TSV, degraded=False):
    """返回 (表侧行列表, 扫描侧行列表)，已做在途/无版本号/退役/聚合 flag/降级列过滤。

    退役感知（2026-11-29 lane H）：retired 表非空时，双侧剔除退役件所在行（退役件不在
    任何扫描目录，新扫描自然没有它的行），并双侧剥掉跨件耦合的聚合 flag
    （kbin_sharedN/uts_dupN 是按当时全场镜像算的计数，退役后剩余行的计数必然变化；
    这两个 flag 是**派生聚合**，可从全场重算，剥掉不损失判别力——kbin_sha/src_sha/UTS/
    image 等逐件事实列仍逐字节比对，篡改任一件 sha 依旧判红，删未登记件依旧判红）。

    degraded=True = 源树不在盘时的**降级比对**：只比不依赖源树的列（见 _offline_line）。
    这不是「比对通过」，而是「可离线核对的部分没漂」；调用方（--all 的 C=2 与 check-doctor）
    有义务把它报告成「降级」而不是「一致」。
    """
    retired = retired_images()
    old = open(tsv).read() if os.path.exists(tsv) else ''

    def keep(line):
        p = line.split('\t')
        if len(p) < 2:
            return True
        # (unversioned) = device/out/boot-elden.img，build-boot.sh 的默认输出名，**每次构建都重生**，
        # 内容跟着最新一次构建漂。拿它比新鲜度等于「谁最后构建谁让表过期」，是打错对象
        # （行照生成、§5d 仍以 unversioned WARN 提请收口），故排除在比对之外。
        return p[1] not in skip_names and p[0] != '(unversioned)'

    def aggstrip(line):
        """剥跨件聚合 flag（kbin_sharedN/uts_dupN）；其余逐字保留。"""
        p = line.split('\t')
        if len(p) < 11:
            return line
        flags = [f for f in p[10].split('|')
                 if not (f.startswith('kbin_shared') or f.startswith('uts_dup'))]
        return '\t'.join(p[:10] + ['|'.join(flags)])
    # 注：这里原先写成 `[keep(l) for l in ...]` —— 把过滤谓词当映射用，a/b 变成**布尔列表**，
    # 于是“行数相同但内容不同”永远相等 → 新鲜度门对内容漂移**完全空转**（只能报新增/减少）。
    # 2026-10-08 二次对账发现并改为真过滤；负向验证：往表里注入一个假 kbin 必须 rc=1。
    a = [l for l in old.split('\n', 1)[1].splitlines() if l and keep(l)]
    b = [l for l in text.split('\n', 1)[1].splitlines() if l and keep(l)]
    if retired:
        a = [aggstrip(l) for l in a if l.split('\t')[1] not in retired]
        b = [aggstrip(l) for l in b if len(l.split('\t')) > 1
             and l.split('\t')[1] not in retired]
    if degraded:
        a = [_offline_line(l) for l in a]
        b = [_offline_line(l) for l in b]
    return a, b


def ledger_lines():
    """§5 vk 版本账（registry / manifest / 镜像内 UTS）。返回 [(status, msg), ...]。

    与 §5d 共用 _PAYLOAD_CACHE，不再对同一批镜像二次 gzip 解压。
    """
    out = []
    reg = os.path.join(ROOT, 'kernel', 'build', 'versions', 'vk-registry.tsv')
    nums = []
    if os.path.exists(reg):
        for line in open(reg, errors='replace'):
            m = re.match(r'^vk(\d+)\t(\S*)\t(\S*)\t(.*)$', line.rstrip('\n'))
            if m:
                nums.append(int(m.group(1)))

    if not nums:
        out.append(('FAIL', 'registry 无任何 vk 行'))
    else:
        dup = sorted({n for n in nums if nums.count(n) > 1})
        if dup:
            out.append(('FAIL', 'registry 有重复 vkN: %s' % ','.join('vk%d' % n for n in dup)))
        if nums != sorted(nums):
            out.append(('FAIL', 'registry vkN 非单调递增'))
        if not dup and nums == sorted(nums):
            out.append(('OK', 'registry vk50-%d 单调、无重复（%d 行）' % (max(nums), len(nums))))
    regset = set(nums)

    # 已知问题白名单：已审查在案的历史项降 WARN，未登记同类问题仍 FAIL
    known = {}
    kf = os.path.join(ROOT, 'kernel', 'build', 'versions', 'vk-ledger-known-issues.tsv')
    if os.path.exists(kf):
        for line in open(kf, errors='replace'):
            if line.startswith('#') or '\t' not in line:
                continue
            parts = line.rstrip('\n').split('\t')
            if len(parts) >= 2:
                known[(parts[0], parts[1])] = parts[2] if len(parts) > 2 else ''

    def gitdesc(s):
        """从 KV 串里取 (git sha, 是否 -dirty)，忽略 LOCALVERSION 前缀：g<sha>[-dirty]。"""
        m = re.search(r'g([0-9a-f]{12,})(-dirty)?', s or '')
        return (m.group(1), bool(m.group(2))) if m else None

    imgs = [p for p in out_images() if os.path.basename(p).startswith('boot-elden-vk')]
    no_manifest, mismatch, orphan_img, tree_drift, dirty_drift = [], [], [], [], []
    for img in imgs:
        base = os.path.basename(img)[len('boot-elden-'):-len('.img')]
        m = re.match(r'^vk(\d+)', base)
        num = int(m.group(1)) if m else None
        mf = manifest_for(img)
        has_mf = os.path.exists(mf)
        if num is not None and num in regset and not has_mf:
            no_manifest.append(base)
        if num is None or num not in regset:
            if not has_mf:
                orphan_img.append(base)
            continue
        if has_mf:
            kv = {}
            for line in open(mf, errors='replace'):
                if '=' in line:
                    k, v = line.split('=', 1)
                    kv[k] = v.strip()
            mu, kr = kv.get('kernel_uts'), kv.get('kernel_release')
            iu = payload(img)[0]
            if mu and mu != '(unknown)' and iu:
                mr = mu.replace('Linux version ', '').split(' ')[0]
                if mr != iu:
                    mismatch.append('%s: manifest=%s 镜像=%s' % (base, mr, iu))
            # vk52 类事故：打包用的 Image.gz 不是构建时那棵树的内核
            a, b = gitdesc(kr), gitdesc(mu)
            if a and b:
                if a[0] != b[0]:
                    tree_drift.append((base, '%s: 树/构建记录=%s 但镜像内=%s' % (base, kr, mu)))
                elif a[1] != b[1]:
                    dirty_drift.append((base, '%s: 同 sha 但 dirty 位不同（%s vs 镜像内 %s）' % (base, kr, mu)))

    for b in no_manifest:
        if (b, 'no_manifest') in known:
            out.append(('WARN', 'registry 号无 manifest（已知留档：%s）' % known[(b, 'no_manifest')]))
        else:
            out.append(('FAIL', 'registry 号无 manifest（不可复现/无指纹）：%s' % b))
    for s in mismatch:
        out.append(('FAIL', 'manifest 内核 ≡ 镜像内核 不符 → %s' % s))
    for base, detail in tree_drift:
        if (base, 'tree_drift') in known:
            out.append(('WARN', '打包内核非本树内核（已知留档：%s）→ %s' % (known[(base, 'tree_drift')], detail)))
        else:
            out.append(('FAIL', '打包内核非本树内核（树自称 ≠ 镜像内）→ %s' % detail))
    for base, detail in dirty_drift:
        if (base, 'dirty_drift') in known:
            out.append(('WARN', 'dirty 位漂移（已知留档：%s）→ %s' % (known[(base, 'dirty_drift')], detail)))
        else:
            out.append(('FAIL', 'dirty 位漂移（同 commit，镜像含未提交改动）→ %s' % detail))
    if not no_manifest and not mismatch and not tree_drift:
        out.append(('OK', 'registry 号均有 manifest，且树自称 = 镜像内 = manifest'))
    if orphan_img:
        out.append(('WARN', 'registry 前的历史镜像无 manifest（历史留白，见审计档案）：%s' % ','.join(orphan_img)))
    return out


def _selftest():
    """退役/云盘对账门自测（沙箱树；2026-11-29 lane H 三断言 + 2026-12-04 lane G 三态断言）。

    沙箱 = VK_ROOT 指向的临时目录（device/out/ + versions/），用子进程跑本脚本的 --all，
    不触碰真实 device/out/ 与真实身份表。三断言：
      (a) 删一件且登记 retired ⇒ C=0、§5d 无 FAIL、报退役清单（绿）；
      (b) 删一件不登记 ⇒ C=1 且 §5d FAIL 点名缺失件（红，阴性对照，判别力还在）；
      (c) 改某件内核一字节（kbin_sha 变）⇒ C=1（红：篡改仍抓到）。
    另验证聚合 flag 剥离必要性：三件同内核，删一件后剩余行 kbin_shared 3→2，
    若不剥聚合 flag (a) 必红（这正是上一 lane 拆表失败的根因）。
    (d) 三态分开报：普通退役⇒OK / `offsite:` 登记⇒WARN（带云端恢复位置）/ 未登记⇒FAIL，
        且 offsite 件不得混进「已退役（真删）」的 OK 文案；台账查不到该键 ⇒ 写「未登记」。
    """
    import gzip
    import struct
    import tempfile

    root = tempfile.mkdtemp(prefix='vkid-selftest-')
    os.makedirs(os.path.join(root, 'device', 'out'))
    os.makedirs(os.path.join(root, 'kernel', 'build', 'versions'))
    os.makedirs(os.path.join(root, 'device', 'versions'))
    # 沙箱自带 registry：「registry 无任何 vk 行」是 §5(L) 的判据，与 §5d 无关。不给 registry
    # 沙箱就恒 rc=1，且 §5d 的「有镜像但 registry 无号」会把每个带号镜像判成硬错（真树里那 18 条
    # 新构建 FAIL 就是这么来的），(d) 的「普通退役⇒OK」三态断言便永远立不起来。
    # 沙箱镜像因此必须真带号（boot-elden-vk900*，与上面 registry 的 vk900 对上；号 ≤50 才不回溯）。
    open(os.path.join(root, 'kernel', 'build', 'versions', 'vk-registry.tsv'), 'w').write(
            'vk900\tselftest\t-\t退役/云盘对账自测用（沙箱，不入库）\n')
    # 镜像名必须真带号：registry 号若无镜像行，§5d 的「有镜像但 registry 无号」反向判据
    # 与 (d) 的三态断言会互相干扰（构造上就要红），所以沙箱用 boot-elden-vk900* 四个名字。
    files = {}
    for name in ('boot-elden-vk900a.img', 'boot-elden-vk900b.img',
                 'boot-elden-vk900c.img'):
        # 三件**同内核**（同 UTS 同 kbin）⇒ 表里三行都带 kbin_shared3|uts_dup3，
        # 专门用来验证退役后聚合计数值变化的剥离逻辑。
        blob = b'Linux version 9.9.9-selftest-dummy SMP\n'
        gz = gzip.compress(blob)
        img = b'ANDROID!' + struct.pack('<I', len(gz)) + b'\0' * (4096 - 12) + gz
        p = os.path.join(root, 'device', 'out', name)
        open(p, 'wb').write(img)
        files[name] = img

    env = dict(os.environ, VK_ROOT=root, VK_PAYLOAD_CACHE='off')

    def run(*args):
        r = subprocess.run([sys.executable, os.path.abspath(__file__)] + list(args),
                           capture_output=True, text=True, env=env)
        return r.returncode, r.stdout, r.stderr

    def check(name, cond):
        print('%s %s' % ('PASS' if cond else 'FAIL', name))
        if not cond:
            raise SystemExit('selftest FAILED at: %s' % name)

    # 基线：三件齐全，先在本沙箱生成身份表（沙箱表，非真实表）。
    rc, tbl, _ = run()
    assert rc == 0, tbl
    open(os.path.join(root, 'kernel', 'build', 'versions', 'vk-kernel-identity.tsv'), 'w').write(tbl)
    rc, allout, _ = run('--all')
    check('baseline: C=0 且 §5d 无 FAIL',
          '\nC\t0\n' in '\n' + allout and '\nG\tFAIL' not in '\n' + allout)

    retired = os.path.join(root, 'kernel', 'build', 'versions', 'vk-kernel-identity-retired.tsv')
    open(retired, 'w').write('image\tdate\treason\tsha256\tdeleted_by\n')

    # (a) 删 a 且登记 retired ⇒ 绿；聚合计数 3→2 必须被剥离，否则这里就红。
    os.remove(os.path.join(root, 'device', 'out', 'boot-elden-vk900a.img'))
    open(retired, 'a').write('boot-elden-vk900a.img\t2026-11-29\tselftest\tdeadbeef\tlane H\n')
    rc, allout, _ = run('--all')
    check('(a) 删件+登记 retired ⇒ C=0 无 FAIL',
          '\nC\t0\n' in '\n' + allout and '\nG\tFAIL' not in '\n' + allout)
    check('(a) §5d 报退役清单含 basename', 'boot-elden-vk900a.img' in allout and '\nG\tOK' in '\n' + allout)

    # (b) 删 b 不登记 ⇒ 红（真丢件）。
    os.remove(os.path.join(root, 'device', 'out', 'boot-elden-vk900b.img'))
    rc, allout, _ = run('--all')
    check('(b) 删件不登记 ⇒ C=1', '\nC\t1\n' in '\n' + allout)
    check('(b) §5d FAIL 点名缺失件', '\nG\tFAIL' in '\n' + allout and 'boot-elden-vk900b.img' in allout)

    # (c) 复原 b（排除 (b) 的因），改 c 的内核一字节 ⇒ 仍红（篡改抓到）。
    open(os.path.join(root, 'device', 'out', 'boot-elden-vk900b.img'), 'wb').write(files['boot-elden-vk900b.img'])
    blob2 = b'Linux version 9.9.9-selftest-dummX SMP\n'          # 一字节改动
    gz2 = gzip.compress(blob2)
    open(os.path.join(root, 'device', 'out', 'boot-elden-vk900c.img'), 'wb').write(
        b'ANDROID!' + struct.pack('<I', len(gz2)) + b'\0' * (4096 - 12) + gz2)
    rc, allout, _ = run('--all')
    check('(c) 篡改内核一字节 ⇒ C=1（身份表未重生成）', '\nC\t1\n' in '\n' + allout)

    # (d) 退役对账三态（2026-12-04 lane G）：普通退役⇒OK、`offsite:` 登记⇒WARN、未登记⇒FAIL。
    # 沙箱重建：复原 c（排除 (c) 的因）+ 新造 d（与 c 同内核，只为多一个身份表行），
    # 然后 b/c 从盘上消失并各自登记（b 普通退役、c 云盘归档），d 从盘上消失但**故意不登记**。
    open(os.path.join(root, 'device', 'out', 'boot-elden-vk900c.img'), 'wb').write(files['boot-elden-vk900c.img'])
    open(os.path.join(root, 'device', 'out', 'boot-elden-vk900d.img'), 'wb').write(files['boot-elden-vk900c.img'])
    rc, tbl, _ = run()                          # 四件齐全的新表（a/b/c/d 都有行；沙箱表）
    open(os.path.join(root, 'kernel', 'build', 'versions', 'vk-kernel-identity.tsv'), 'w').write(tbl)
    open(os.path.join(root, 'device', 'versions', 'offsite-archives.tsv'), 'w').write(
            'archive_path_local\tremote\n'
            'device/backup/selftest-archive\tpan:device/backup/selftest/archive.tar.zst\n')
    open(retired, 'w').write('image\tdate\treason\tsha256\tdeleted_by\tbytes\tuts\tkbin_sha\n')
    for name, why in (('boot-elden-vk900b.img', 'superseded-selftest'),
                      ('boot-elden-vk900c.img', 'offsite:device/backup/selftest-archive')):
        os.remove(os.path.join(root, 'device', 'out', name))
        open(retired, 'a').write('%s\t2026-12-04\t%s\tdeadbeef\tselftest\t1\t-\t-\n'
                                 % (name, why))
    os.remove(os.path.join(root, 'device', 'out', 'boot-elden-vk900d.img'))    # d 故意不登记 = 真丢件对照
    rc, allout, _ = run('--all')
    gate = [l.split('\t')[1:] for l in allout.splitlines() if l.startswith('G\t')]

    def st_of(sub):
        """含 sub 的那条 §5d 消息的状态集合（空集 = 该文案根本没出现）。"""
        return {s for s, m in gate if sub in m}

    check('(d) 普通退役行 ⇒ OK 且点名 b',
          st_of('已退役镜像') == {'OK'} and 'boot-elden-vk900b.img' in allout)
    check('(d) offsite 登记行 ⇒ WARN 且给出云端恢复位置与台账',
          st_of('云盘归档') == {'WARN'}
          and 'pan:device/backup/selftest/archive.tar.zst' in allout
          and 'device/versions/offsite-archives.tsv' in allout)
    check('(d) offsite 件未被混进「已退役（真删）」的 OK 文案',
          all('boot-elden-vk900c.img' not in m for s, m in gate if s == 'OK'))
    check('(d) 未登记件仍 FAIL 并点名（判别力保留）',
          '\nG\tFAIL' in '\n' + allout and 'boot-elden-vk900d.img' in allout)
    check('(d) 三态同时成立（OK/WARN/FAIL 各至少一条）',
          {s for s, _ in gate} >= {'OK', 'WARN', 'FAIL'})
    # 阴性对照：台账里没有该归档键 ⇒ 文案必须写「未登记」，不许编一个恢复位置出来。
    open(os.path.join(root, 'device', 'versions', 'offsite-archives.tsv'), 'w').write(
            'archive_path_local\tremote\n'
            'device/backup/other-archive\tpan:device/backup/other/archive.tar.zst\n')
    rc, allout, _ = run('--all')
    check('(d) 台账查不到该键 ⇒ 写「未登记」而非编造恢复位置',
          '未登记该键' in allout and 'pan:device/backup/other' not in allout)

    # (e)(f) 2026-12-10 修的两处「逼人整表重写」：
    #   原 `fresh()` 按**行序**比对 ⇒ 追加一行就报过期；而唯一的更新入口是 `> 身份表`
    #   整表重写 ⇒ 扫描面外的行（云盘归档/退役）被静默抹掉。
    for name in ('boot-elden-vk900a.img', 'boot-elden-vk900b.img', 'boot-elden-vk900c.img'):
        open(os.path.join(root, 'device', 'out', name), 'wb').write(files[name])
    open(os.path.join(root, 'device', 'out', 'boot-elden-vk900d.img'), 'wb').write(files['boot-elden-vk900c.img'])
    open(retired, 'w').write('image\tdate\treason\tsha256\tdeleted_by\n')
    rc, tbl, _ = run()
    open(os.path.join(root, 'kernel', 'build', 'versions', 'vk-kernel-identity.tsv'), 'w').write(tbl)
    rc, _, err = run('--check')
    check('(e) 基线：四件齐全 ⇒ --check rc=0', rc == 0)

    # (e) 只调行序（把最后一行的位置换到最前）⇒ 仍必须 rc=0（原实现按行序比 ⇒ 必红）
    tsv_sb = os.path.join(root, 'kernel', 'build', 'versions', 'vk-kernel-identity.tsv')
    lines = open(tsv_sb).read().splitlines()
    reordered = [lines[0]] + [lines[-1]] + lines[1:-1]
    open(tsv_sb, 'w').write('\n'.join(reordered) + '\n')
    rc, _, _ = run('--check')
    check('(e) 只改行序 ⇒ --check 仍 rc=0（判定与行序无关）', rc == 0)

    # (f) 镜像从盘上消失但**不登记** ⇒ --update 必须保留它的行（不许静默删）
    os.remove(os.path.join(root, 'device', 'out', 'boot-elden-vk900b.img'))
    rc, out, err = run('--update')
    kept_b = any(l.split('\t')[1] == 'boot-elden-vk900b.img'
                 for l in open(tsv_sb).read().splitlines()[1:] if '\t' in l)
    check('(f) --update 保留扫描面外的行（不静默清空）', rc == 0 and kept_b)
    check('(f) --update 报「保留」计数', '保留' in out)
    rc, _, err = run('--check')
    check('(f) 未登记丢件仍被判过期（保留行 ⇒ §5d 仍能点名，不是假绿）',
          rc == 1 and 'boot-elden-vk900b.img' in err)

    # (f2) 复原 + --update ⇒ 回到一致（证明 --update 是可日常用的更新入口）
    open(os.path.join(root, 'device', 'out', 'boot-elden-vk900b.img'), 'wb').write(files['boot-elden-vk900b.img'])
    rc, out, err = run('--update')
    rc2, _, _ = run('--check')
    check('(f2) 复原后 --update ⇒ --check rc=0', rc == 0 and rc2 == 0)


    # 独立仓的带号构建：测试真实 git refs 和成品载荷，不能让负例走归档降级。
    repo = os.path.join(root, 'kernel', 'cache', 'src', 'fixture')
    def fixture_git(*args):
        return subprocess.check_output(['git', '-C', repo, '-c', 'user.name=fixture',
                                        '-c', 'user.email=fixture@example.invalid', *args],
                                       input=b'').decode().strip()

    os.makedirs(repo)
    fixture_git('init', '-q', '--object-format=sha1')
    tree = fixture_git('mktree')
    commit = fixture_git('commit-tree', tree, '-m', 'fixture')
    other = fixture_git('commit-tree', tree, '-m', 'other')
    uts = '9.9.9-vk900-g' + commit[:12]
    blob = ('Linux version ' + uts + ' SMP\n').encode()
    gz = gzip.compress(blob)
    base = os.path.join(root, 'device', 'out', 'boot-elden-vk900')
    open(base + '.img', 'wb').write(b'ANDROID!' + struct.pack('<I', len(gz)) + b'\0' * 4084 + gz)
    meta = dict(version='vk900', kernel_release=uts, kernel_git_state='clean',
                kernel_git_head=commit, kernel_payload_sha256=hashlib.sha256(blob).hexdigest())

    def verify_source(label, expected, **changes):
        with open(base + '.manifest', 'w') as f:
            for k, v in (meta | changes).items():
                print(k + '=' + v, file=f)
        rc, scan, _ = run()
        row = next(l.split('\t') for l in scan.splitlines() if l.startswith('vk900\t'))
        rc2, gate, _ = run('--gate')
        failed = any(l.startswith('FAIL\t') and 'vk900:' in l for l in gate.splitlines())
        check('(g) ' + label, rc == rc2 == 0 and failed != expected and
              ((row[6:8] == ['cache/src/fixture:refs/tags/vk900', 'vk900'] and row[10] == 'ok')
               if expected else 'src_missing' in row[10]))

    verify_source('仅对象、无 tag ⇒ FAIL', False)
    fixture_git('update-ref', 'refs/tags/vk900', other)
    verify_source('同名 tag 指错提交 ⇒ FAIL', False)
    fixture_git('update-ref', 'refs/tags/vk900', commit)
    verify_source('短号相同、manifest 完整提交错 ⇒ FAIL', False, kernel_git_head=commit[:12] + '0'*28)
    verify_source('dirty ⇒ FAIL', False, kernel_git_state='dirty')
    verify_source('载荷摘要前 12 位相同、全文错 ⇒ FAIL', False,
                  kernel_payload_sha256=meta['kernel_payload_sha256'][:12] + '0'*52)
    verify_source('独立仓 tag/提交/UTS/载荷一致 ⇒ OK', True)
    import shutil
    shutil.copytree(repo, os.path.join(os.path.dirname(repo), 'ambiguous'))
    verify_source('不同仓同名 tag ⇒ FAIL', False)
    shutil.rmtree(root, ignore_errors=True)
    print('selftest OK（沙箱 %s 已清理）' % root)
    return 0


def update_table(text, tsv=TSV):
    """把本次扫描结果**增量合并**进身份表：同名镜像换新行，表里其它行原样保留（绝不删行）。

    为什么需要（2026-12-10）：文档一直在教 `kernel/build/scripts/vk-identity.py > kernel/build/versions/vk-kernel-identity.tsv`，
    而扫描面只覆盖 device/out/ + 本地归档目录。云盘归档（109 件）与已退役（11 件）的镜像**不在扫描面**，
    整表重生成等于把它们从账上抹掉 —— 这正是「禁重跑 vk-identity.py」那条记忆事故的机制。
    本模式把更新变成「合并」：删行在结构上不可能（下面还有一道断言兜底）。
    返回 (新增, 更新, 保留) 计数。
    """
    fresh_rows = [l for l in text.split('\n')[1:] if l.strip()]
    by_img = {}
    for l in fresh_rows:
        cols = l.split('\t')
        by_img[cols[1]] = l

    old_lines = open(tsv, errors='replace').read().splitlines() if os.path.exists(tsv) else []
    header = old_lines[0] if old_lines and old_lines[0].startswith('build\t') else '\t'.join(COLS)
    out, seen = [], set()
    added = updated = 0
    for l in old_lines[1:]:
        cols = l.split('\t')
        if len(cols) < 2 or not l.strip():
            continue
        img = cols[1]
        if img in by_img:
            new = by_img[img]
            if new != l:
                updated += 1
            out.append(new)
            seen.add(img)
        else:
            out.append(l)                      # 扫描面之外（云盘归档/退役）：原样保留
    for img, l in by_img.items():
        if img not in seen:
            out.append(l)
            added += 1
    kept = len(out) - updated - added
    # 结构保证：行只能增不能减（防将来改动把「合并」退化回「覆盖」）。
    n_before = sum(1 for l in old_lines[1:] if l.strip())
    if n_before and len(out) < n_before:
        raise SystemExit('update_table: 行数会从 %d 掉到 %d，拒绝写（合并绝不删行）'
                         % (n_before, len(out)))
    with open(tsv, 'w') as fh:
        fh.write(header + '\n' + '\n'.join(out) + ('\n' if out else ''))
    return added, updated, kept


def main():
    args = sys.argv[1:]
    if '--selftest' in args:
        return _selftest()
    if args == ['--src-archive-write']:
        # 从**已提交的 TSV**（不是本次扫描）生成登记表：这是「清理前就已在账上」的证据，
        # 不能用当前扫描结果（它会把 missing 写进去，等于自己给自己发豁免）。
        print('build\timage\tsrc_sha')
        for line in open(TSV, errors='replace').read().splitlines()[1:]:
            r = line.split('\t')
            if len(r) < 11 or not r[5] or r[5] == '-':
                continue
            # 槽位转储 / 无载荷行不参与构建号规则（§5d 的 slot_dump 永不 FAIL），
            # 把它们写进登记表只会让「完整性」判据失去意义（多行同名 (slot-dump)）。
            if any(f in r[10] for f in ('slot_dump', 'skip', 'no-payload')):
                continue
            print('%s\t%s\t%s' % (r[0], r[1], r[5]))
        return 0
    if '--no-cache' in args:
        global _CACHE_PATH
        _CACHE_PATH = 'off'
    check = '--check' in args or '--all' in args
    allmode = '--all' in args
    skip_names = inflight_images()
    reg = load_registry()
    head, allrefs = kernel_refs()
    tags = tag_map()
    points = points_at_map()
    head12 = {x[:12] for x in head}
    all12 = {x[:12] for x in allrefs}

    def resolve(src):
        """短 sha → ('main'|'branch:..'|'unreachable'|'missing', full_sha)。"""
        if src in head12:
            return 'main', next(x for x in head if x.startswith(src))
        if src in all12:
            full = next(x for x in allrefs if x.startswith(src))
            return 'branch:' + ','.join(sorted(containing_refs(full))), full
        # stderr 必须一起吞掉：源树不在盘时每行都会打一句 `fatal: cannot change to …`，
        # 76 行就是 76 行噪声（2026-11-19 实测），会把真错误挤出报告视野。
        exists = subprocess.run(('git', '-C', KERNEL, 'cat-file', '-e', src + '^{commit}'),
                                capture_output=True).returncode == 0
        return ('unreachable', src) if exists else ('missing', '')

    # 一次并行抽取全部 device/out/*.img 的内核载荷：§5 版本账与 §5d 身份表共用同一缓存，
    # 不再对同一批镜像各解压一遍（旧版三处扫描 = check-doctor 墙钟 ~110s 的主因）。
    prefill_payloads(out_images())

    dup = collections.defaultdict(list)      # kbin_sha -> [build]
    rows = []

    for img in out_images():
        base = os.path.basename(img)
        if not base.startswith('boot-elden'):
            continue                          # 槽位转储/dtbo：见下方 (slot-dump) 段单独入账
        build = base[len('boot-elden'):-len('.img')].lstrip('-') or '(unversioned)'
        uts, kbin, pstat = payload(img)
        if not uts:
            # corrupt = 是 boot 镜像却读不出内核 ⇒ 是**坏镜像**，必须显式记账、不得当「无载荷」放过；
            # absent  = 真无载荷（非 boot 镜像，如 dtbo-dummy）⇒ 维持 skip。
            flag = 'no-payload' if pstat == 'absent' else 'kernel-unreadable'
            rows.append([build, base, '-', '(无内核载荷)' if pstat == 'absent' else '(内核段不可读)',
                         kbin, '', flag, '', '', '', 'skip' if pstat == 'absent' else flag])
            continue
        dup[kbin].append(build)
        mf = manifest(manifest_for(img))
        m = re.match(r'^vk(\d+)', build)
        num = int(m.group(1)) if m else None
        regr = 'vk%d' % num if num is not None and num in reg else '-'
        s = re.search(r'g([0-9a-f]{7,})(-dirty)?', uts)
        src = s.group(1) if s else ''
        dirty = bool(s and s.group(2))
        if not src:
            ref, full = 'no-sha', ''          # LOCALVERSION 里根本没有 git 串（sd-* 等）
        else:
            ref, full = resolve(src)
        tg = ','.join(sorted(tags.get(full, []))) if full else ''
        onref = ','.join(points.get(full, [])) if full else ''
        if ref == 'missing' and not dirty and not any(build in names for names in tags.values()):
            cached = cached_source(img, build, src, uts, kbin, mf)
            if cached:
                ref, full = cached, mf['kernel_git_head']
                tg = onref = build
        tree_head = mf.get('kernel_git_head', '')[:12]
        tree_state = mf.get('kernel_git_state', '')

        flags = []
        if build == '(unversioned)':
            flags.append('unversioned')       # 无版本号的当前拷贝，无法溯源
        if not mf:
            flags.append('no_manifest')
        if ref in ('no-sha', 'missing', 'unreachable'):
            flags.append('src_' + ref)
        t = re.search(r'g([0-9a-f]{7,})(-dirty)?', mf.get('kernel_release', '')) if mf else None
        if t and src and t.group(1) != src:
            flags.append('tree_drift')        # 打包内核 ≠ 构建时那棵树的内核（vk52 类事故）
        elif t and src and bool(t.group(2)) != dirty:
            flags.append('dirty_drift')       # 同 sha但 dirty 位不同
        if mf and src:
            if tree_head in ('', '(none)'):
                flags.append('tree_head_missing')
            elif not (tree_head == src or src.startswith(tree_head) or
                      tree_head.startswith(src)):
                flags.append('tree_head_diff')
        mp = mf.get('kernel_payload_sha256', '')
        if re.fullmatch(r'[0-9a-f]{16,}', mp or '') and mp[:12] != kbin:
            flags.append('payload_mismatch')   # manifest 自记的内核载荷≠镜像里的（伪造/错文件）
        # 号↔源 对齐：该源提交上的 ref（分支名 + tag 名）里**任何一个** vkNN 与本构建号相同即算对齐。
        # 不能只看第一个：主线分支叫 elden/vk53-hw，它携带了 vk40→vk64 所有构建，
        # 只比第一个会把 vk42/vk64 这种本来对齐的误判成错（早期版本就这么误判过）。
        nums = {int(x) for x in re.findall(r'vk(\d+)', onref)}
        if num is not None and onref and num not in nums:
            flags.append('num_ne_tag(%s)' % onref)   # 该源提交无同名号 ⇒ 复用了别的号的内核
        # uname 会说谎：镜像内 LOCALVERSION 写着 -vkNN-，但该源提交的 vk tag 里没有 NN。
        # num_ne_tag 看的是「构建号 ↔ 源」，抓不到这个——它错在**镜像自带的字符串**上，
        # 设备上一句 uname -r 就能把人导向错误的号（vk58/vk59 系列即如此）。无 tag 时不判。
        lv = re.search(r'-(vk\d+[a-z]?)-g', uts)
        if lv and tg and lv.group(1) not in set(tg.split(',')):
            flags.append('uts_lvs(%s≠%s)' % (lv.group(1), tg))
        rows.append([build, base, regr, uts, kbin, src + ('-dirty' if dirty else ''),
                     ref, tg, tree_head, tree_state or '-',
                     'ok' if not flags else '|'.join(flags)])

    utsbins = collections.defaultdict(set)
    for r in rows:
        utsbins[r[3]].add(r[4])
    for r in rows:
        extra = []
        if len(dup[r[4]]) > 1:                  # 同一内核二进制被几个镜像复用
            extra.append('kbin_shared%d' % len(dup[r[4]]))
        if len(utsbins[r[3]]) > 1:              # 同一 UTS 串背后多个二进制（串不唯一）
            extra.append('uts_dup%d' % len(utsbins[r[3]]))
        if extra:
            r[10] += '|' + '|'.join(extra)

    # ---- 槽位转储入账（不参与构建号规则，也不计入 kbin_shared/uts_dup 口径）----
    for img in out_images():
        base = os.path.basename(img)
        if base.startswith('boot-elden'):
            continue
        uts, kbin, pstat = payload(img)
        if not uts:
            rows.append(['(no-payload)', base, '-', '(无内核载荷)', kbin, '', '', '', '', '-',
                         'skip'])
            continue
        s = re.search(r'g([0-9a-f]{7,})(-dirty)?', uts)
        src = s.group(1) if s else ''
        ref, full = (resolve(src) if src else ('no-sha', ''))
        tg = ','.join(sorted(tags.get(full, []))) if full else ''
        onref = ','.join(points.get(full, [])) if full else ''
        flags = ['slot_dump']
        mnum = re.search(r'vk(\d+)', base)
        if mnum and onref:
            if int(mnum.group(1)) not in {int(x) for x in re.findall(r'vk(\d+)', onref)}:
                # 文件名里的号与该内核源提交上的 ref 无一对得上（boot_b-vk49 即如此：
                # 内核实为 vk48 提交）。前缀 slot_ ⇒ 永不落进 HARD，只作事实登记。
                flags.append('slot_num_ne_tag(%s)' % onref)
        rows.append(['(slot-dump)', base, '-', uts, kbin, src + ('-dirty' if s and s.group(2) else ''),
                     ref, tg, '', '-', '|'.join(flags)])

    # 2026-12-12 r86（T130）：同一个镜像 basename 可能同时出现在多个归档目录里（如 dtbo-dummy.img），
    # 扫描会产出**重复行**；行的身份是镜像名 ⇒ 重复行不是新事实，但 fresh_compare 的集合差看不见它，
    # 只会让 sorted(a) != sorted(b) 永远成立 ⇒ 身份表恒「过期」且「表独有 0 / 扫描独有 0」（假红）。
    # 口径：按 image（第 2 列）去重，保留首次出现。
    _seen_img, _uniq = set(), []
    for r in rows:
        img = str(r[1])
        if img in _seen_img:
            continue
        _seen_img.add(img)
        _uniq.append(r)
    rows = _uniq

    body = '\n'.join('\t'.join(str(c) for c in r) for r in rows)
    text = '\t'.join(COLS) + '\n' + body + '\n'
    if '--gate' in args:
        for st, msg in gate_lines(rows, skip_names):
            print('%s\t%s' % (st, msg))
        return 0
    if allmode:
        # 三段共用本次全量扫描，一次调用把 §5 结论 / §5d 门禁 / §5d 新鲜度交给 check-doctor。
        for st, msg in ledger_lines():
            print('L\t%s\t%s' % (st, msg))
        for st, msg in gate_lines(rows, skip_names):
            print('G\t%s\t%s' % (st, msg))
        # 新鲜度三档：0=全列一致；2=源树不在盘下的降级一致（只比离线列，且登记表覆盖完整）；
        # 1=真过期。不许把 2 说成 0：doctor 对 2 报 WARN 并点名不可核的列。
        if fresh(text, skip_names):
            cst = 0
        elif (not src_tree_present() or src_tree_partial()) and src_archive_complete(rows) \
                and fresh(text, skip_names, degraded=True):
            cst = 2
        else:
            cst = 1
        print('C\t%d' % cst)
        return 0
    if '--update' in args:
        a, u, k = update_table(text)
        print('vk-kernel-identity.tsv 已增量更新：新增 %d / 更新 %d / 保留（扫描面外，含云盘归档与退役）%d'
              % (a, u, k))
        return 0
    if check:
        ok, only_tsv, only_scan = fresh_compare(text, skip_names)
        if ok:
            return 0
        if (not src_tree_present() or src_tree_partial()) and src_archive_complete(rows) \
                and fresh(text, skip_names, degraded=True):
            print('vk-kernel-identity.tsv 降级一致：只在离线列上比过（源树在盘但历史不全 ⇒ '
                  'src_ref/src_tag 等树派生列不可核；补洞需网络）——恢复/补齐命令见 '
                  'kernel/build/versions/kernel-src-archive.tsv',
                  file=sys.stderr)
            return 0
        print('vk-kernel-identity.tsv 过期（行集合不一致）：表独有 %d 行 / 扫描独有 %d 行'
              % (len(only_tsv), len(only_scan)), file=sys.stderr)
        for l in only_scan[:3]:
            print('  扫描有、表里没有: ' + l.split('\t')[0] + '\t' + l.split('\t')[1], file=sys.stderr)
        for l in only_tsv[:3]:
            print('  表里有、扫描面没有: ' + l.split('\t')[0] + '\t' + l.split('\t')[1], file=sys.stderr)
        print('  处置：kernel/build/scripts/vk-identity.py --update（增量合并，保留扫描面外的行）；'
              '**不要**用 `> kernel/build/versions/vk-kernel-identity.tsv` 整表重写 —— 那会丢掉云盘归档/退役件',
              file=sys.stderr)
        return 1
    sys.stdout.write(text)
    return 0
    sys.stdout.write(text)
    return 0


if __name__ == '__main__':
    sys.exit(main())
