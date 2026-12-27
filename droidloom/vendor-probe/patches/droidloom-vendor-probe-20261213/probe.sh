#!/usr/bin/env bash
# probe.sh — droidloom vendor.raw.img 离线重打包演练（T131 Step 0 / P1 可行性）
#
# 目的：证明「解开现役 vendor.raw.img → 加 1 个探针文件 → 重打包 → 其余文件树 sha/元数据全等 → 可回滚」
# 全部在本机离线完成：**零 ssh / adb / fastboot / device-ctl，零 root，零 loop mount，零设备写**。
# 手段：e2fsprogs 的 debugfs（直接对 ext4 镜像文件读写，不需要挂载）。
#
# 用法：
#   patches-userland/droidloom-vendor-probe-20261213/probe.sh                  # 用默认源镜像
#   SRC=/path/to/vendor.raw.img probe.sh                                      # 换源镜像（如 64 代）
#   OUT=out/droidloom-r91-64 probe.sh                                         # 换输出目录
#   KEEP_IMAGES=0 probe.sh                                                    # 只留 tree/manifest，删掉 2×1GiB 镜像副本
#
# 产物（默认 OUT=out/droidloom-r91/）：
#   00-source.txt        源镜像 path/size/sha256/file 判定/磁盘占用
#   01-fs-before.txt     dumpe2fs -h + fdisk -l + 节选目录（/bin/hw、/etc/vintf/manifest）
#   02-copy.txt          两份副本的 cp/sha 对账（base=原始，probe=要改的那份）
#   03-inject.txt        debugfs -w write + sif 的原始输出
#   04-fsck.txt          e2fsck -fn 结果（必须 clean）
#   05-fs-after.txt      改后超级块（UUID/块数/文件数/空闲块）
#   06-tree-base.tsv     原始镜像全树元数据（scripts/android-img-lswalk.py）
#   06-tree-probe.tsv    改后镜像全树元数据
#   07-content-base.tsv  原始镜像全树内容 sha（debugfs cat，逐件）
#   07-content-probe.tsv 改后镜像全树内容 sha
#   08-diff.tsv          差异清单（added/removed/changed）
#   09-extract-crosscheck.txt  提取树 vs 镜像内 sha 的交叉校验（rdump 保真度）
#   10-rollback.txt      回滚命令（本地 / 将来上机）
#   11-summary.json      机器可读结论
#
# 退出码：0=演练通过（1 added / 0 removed / 0 changed + fsck clean）；2=前置条件不满足；3=演练断言失败
set -uo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(cd "$HERE/../../../.." && pwd)"
PAYLOAD="${PAYLOAD:-$HERE/payload/droidloom-probe}"
TARGET_PATH="/bin/hw/droidloom-probe"
SRC="${SRC:-$HOME/.cache/pi-tmp/dl61/pkg/image/usr/lib/droidloom/images/images/vendor.raw.img}"
OUT="${OUT:-$REPO/out/droidloom-r91}"
KEEP_IMAGES="${KEEP_IMAGES:-1}"
LINK_TARGET=/bin/hw
CMD_TIMEOUT="${CMD_TIMEOUT:-600}"   # 每个外部命令的外层 timeout 秒数

BASE_IMG="$OUT/vendor-r91-base.img"
PROBE_IMG="$OUT/vendor-r91-probe.img"

log()  { printf '[probe] %s\n' "$*"; }
die()  { printf '[probe][FATAL] %s\n' "$*" >&2; exit 2; }
# 外部命令统一套 timeout -k（仓规）；输出原样返回
t()    { timeout -k 5 "$CMD_TIMEOUT" "$@"; }

# ---------------------------------------------------------------- S0 前置
log "S0 前置检查"
[ -f "$SRC" ]       || die "源镜像不存在: $SRC"
[ -f "$PAYLOAD" ]   || die "payload 不存在: $PAYLOAD"
for tool in debugfs e2fsck dumpe2fs file fdisk sha256sum stat df du cp awk python3; do
  command -v "$tool" >/dev/null || die "缺工具: $tool"
done
mkdir -p "$OUT"

SRC_SZ=$(stat -c %s "$SRC")
SRC_DU=$(du -B1 "$SRC" | awk '{print $1}')
AVAIL=$(df -B1 --output=avail "$OUT" | tail -1 | tr -d ' ')
# 需要：2 份镜像副本（若 KEEP_IMAGES=1）+ 两棵树提取（源树实测 ~70 MiB）+ 余量
NEED=$(( SRC_SZ * 2 + 300*1024*1024 ))
[ "$AVAIL" -ge "$NEED" ] || die "磁盘不足：avail=$AVAIL need=$NEED（可 KEEP_IMAGES=0 或换 OUT）"
log "源镜像 $SRC_SZ B（du $SRC_DU B）；输出 $OUT；可用 $AVAIL B；需要 $NEED B"

{
  echo "# 00 源镜像"
  echo "path=$SRC"
  echo "size_bytes=$SRC_SZ"
  echo "du_bytes=$SRC_DU"
  echo "sparse=$([ "$SRC_DU" -lt "$SRC_SZ" ] && echo yes || echo no)   # du>=size ⇒ 实际占用满，非稀疏"
  echo "file=$(t file -b "$SRC")"
  echo "sha256=$(t sha256sum "$SRC" | cut -d' ' -f1)"
  echo "payload=$PAYLOAD  sha256=$(t sha256sum "$PAYLOAD" | cut -d' ' -f1)  size=$(stat -c %s "$PAYLOAD")"
} > "$OUT/00-source.txt" || die "写 00-source.txt 失败"
SRC_SHA=$(grep '^sha256=' "$OUT/00-source.txt" | cut -d= -f2)

# ---------------------------------------------------------------- S1 文件系统判定
log "S1 文件系统判定（dumpe2fs / fdisk）"
{
  echo "# 01a dumpe2fs -h"
  t dumpe2fs -h "$SRC" 2>&1 | sed -n '1,40p'
  echo
  echo "# 01b fdisk -l（绕过整盘探测，直接读分区表头；该镜像是裸 ext4，预期无 MBR/GPT）"
  t fdisk -l "$SRC" 2>&1 | sed -n '1,12p'
  echo
  echo "# 01c 关键目录节选（改前）"
  for d in / /bin /bin/hw /etc/init /etc/vintf/manifest; do
    echo "--- ls -l $d"
    t debugfs -R "ls -l $d" "$SRC" 2>&1 | grep -v '^debugfs '
  done
} > "$OUT/01-fs-before.txt"
FS_TYPE=$(t dumpe2fs -h "$SRC" 2>&1 | awk -F': *' '/Filesystem magic number/{print $2}')
[ "$FS_TYPE" = "0xEF53" ] || die "不是 ext2/3/4（magic=$FS_TYPE），本脚本的 debugfs 路线不适用"

# ---------------------------------------------------------------- S2 复制镜像
log "S2 复制镜像 → base/probe 两份"
rm -f "$BASE_IMG" "$PROBE_IMG"
{
  echo "# 02 复制与对账"
  echo "\$ cp --reflink=auto $SRC $BASE_IMG"
  t cp --reflink=auto "$SRC" "$BASE_IMG" || die "cp base 失败"
  echo "\$ cp --reflink=auto $BASE_IMG $PROBE_IMG"
  t cp --reflink=auto "$BASE_IMG" "$PROBE_IMG" || die "cp probe 失败"
  echo "base  size=$(stat -c %s "$BASE_IMG")  sha256=$(t sha256sum "$BASE_IMG" | cut -d' ' -f1)"
  echo "probe size=$(stat -c %s "$PROBE_IMG")  sha256=$(t sha256sum "$PROBE_IMG" | cut -d' ' -f1)"
  if [ "$(t sha256sum "$BASE_IMG" | cut -d' ' -f1)" = "$SRC_SHA" ]; then
    echo "copy_integrity=OK   # 副本与源逐字节相同"
  else
    echo "copy_integrity=FAIL"
  fi
} > "$OUT/02-copy.txt"
grep -q 'copy_integrity=OK' "$OUT/02-copy.txt" || die "副本 sha 与源不一致"

# ---------------------------------------------------------------- S3 注入探针
log "S3 注入 $TARGET_PATH（debugfs -w）"
{
  echo "# 03 注入（debugfs write + sif）"
  echo "\$ debugfs -w -R 'write $PAYLOAD $TARGET_PATH' vendor-r91-probe.img"
  t debugfs -w -R "write $PAYLOAD $TARGET_PATH" "$PROBE_IMG" 2>&1
  # 权限对齐 Android 惯例：0755 root:shell(2000)，与 /bin/hw 其它件同形
  for spec in "mode 0100755" "uid 0" "gid 2000" "mtime 20261213000000"; do
    echo "\$ debugfs -w -R 'sif $TARGET_PATH $spec' vendor-r91-probe.img"
    t debugfs -w -R "sif $TARGET_PATH $spec" "$PROBE_IMG" 2>&1
  done
  echo "--- 改后 ls -l $LINK_TARGET"
  t debugfs -R "ls -l $LINK_TARGET" "$PROBE_IMG" 2>&1 | grep -v '^debugfs '
  echo "--- 改后 cat $TARGET_PATH"
  t debugfs -R "cat $TARGET_PATH" "$PROBE_IMG" 2>&1 | grep -v '^debugfs '
} > "$OUT/03-inject.txt"

# ---------------------------------------------------------------- S3b supervisor 两闸自检
# droidloom-supervisor 在 cell 启动前对 vendor 镜像做两道只读闸（[实测-源码] development.rs:173-185）：
#   ① 不是 Android-sparse（前 4 字节 != ed 26 ff 3a，否则要求先 simg2img）
#   ② 偏移 1024+56=1080 处是 ext4 magic 53 ef（EXT4_MAGIC_OFFSET/EXT4_MAGIC，:32-33）
# 这两条在本机就能对着镜像文件核（等价于 supervisor 的 verify_magic），不用等上机。
log "S3b supervisor 两闸自检（sparse / ext4 magic）"
gate_check() { # $1=img  $2=label  → 打印两行判读，返回 0=两道闸都过
  local m0 m1080 ok=0
  m0=$(od -An -tx1 -N4 "$1" 2>/dev/null | tr -d ' \n')
  m1080=$(od -An -tx1 -j1080 -N2 "$1" 2>/dev/null | tr -d ' \n')
  if [ "$m0" = "ed26ff3a" ]; then echo "$2 sparse_magic=$m0 => FAIL(Android-sparse，supervisor 会拒 boot)"; ok=1
  else echo "$2 sparse_magic=$m0 => OK(raw，非 sparse)"; fi
  if [ "$m1080" = "53ef" ]; then echo "$2 ext4_magic@1080=$m1080 => OK"
  else echo "$2 ext4_magic@1080=$m1080 => FAIL(不是 raw ext4)"; ok=1; fi
  return $ok
}
{
  echo "# 03b supervisor 启动前两闸自检（read-only，等价 development.rs:173-185 的 verify_magic）"
  gate_check "$BASE_IMG"  base  || GATE_BASE=FAIL
  gate_check "$PROBE_IMG" probe || GATE_PROBE=FAIL
} > "$OUT/03b-supervisor-gates.txt"
GATE_BASE=${GATE_BASE:-OK}; GATE_PROBE=${GATE_PROBE:-OK}
cat "$OUT/03b-supervisor-gates.txt" | sed 's/^/[probe] /'

# ---------------------------------------------------------------- S4 fsck（只读检查）
log "S4 e2fsck -fn（只读，不改镜像）"
{
  echo "# 04 e2fsck -fn vendor-r91-probe.img"
  t e2fsck -fn "$PROBE_IMG" 2>&1
  echo "e2fsck_rc=$?"
} > "$OUT/04-fsck.txt"
FSCK_RC=$(grep '^e2fsck_rc=' "$OUT/04-fsck.txt" | cut -d= -f2)
log "e2fsck rc=$FSCK_RC"

# ---------------------------------------------------------------- S5 改后超级块
log "S5 改后超级块"
{
  echo "# 05 dumpe2fs -h（改后）"
  t dumpe2fs -h "$PROBE_IMG" 2>&1 | sed -n '1,32p'
} > "$OUT/05-fs-after.txt"

# ---------------------------------------------------------------- S6 全树元数据
log "S6 全树元数据（android-img-lswalk.py，只读）"
t python3 "$REPO/Android/scripts/android-img-lswalk.py" --img "$BASE_IMG"  --root / --out "$OUT/06-tree-base.tsv"  --max-depth 12 --jobs 8 2>&1 | sed 's/^/[base] /'
t python3 "$REPO/Android/scripts/android-img-lswalk.py" --img "$PROBE_IMG" --root / --out "$OUT/06-tree-probe.tsv" --max-depth 12 --jobs 8 2>&1 | sed 's/^/[probe] /'

# ---------------------------------------------------------------- S7 全树内容 sha（逐件）
content_manifest() { # $1=img $2=meta.tsv $3=out.tsv
  : > "$3"
  awk -F'\t' '$1=="F"{print $6}' "$2" | LC_ALL=C sort | while IFS= read -r p; do
    h=$(t debugfs -R "cat $p" "$1" 2>/dev/null | sha256sum | cut -d' ' -f1)
    printf 'F\t%s\t%s\n' "$p" "$h" >> "$3"
  done
  # 符号链接：本镜像实测 0 条；有则按 stat 的 Fast link dest 记账（避免静默漏项）
  awk -F'\t' '$1=="L"{print $6}' "$2" | LC_ALL=C sort | while IFS= read -r p; do
    d=$(t debugfs -R "stat $p" "$1" 2>/dev/null | awk -F'Fast link dest: ' '/Fast link dest/{print $2}')
    printf 'L\t%s\t%s\n' "$p" "$d" >> "$3"
  done
}
log "S7 全树内容 sha（逐件 debugfs cat）"
content_manifest "$BASE_IMG"  "$OUT/06-tree-base.tsv"  "$OUT/07-content-base.tsv"
content_manifest "$PROBE_IMG" "$OUT/06-tree-probe.tsv" "$OUT/07-content-probe.tsv"

# ---------------------------------------------------------------- S8 差异清单
log "S8 差异清单"
python3 - "$OUT" <<'PY' > "$OUT/08-diff.tsv"
import sys, os
out = sys.argv[1]
def meta(fn):
    m = {}
    for ln in open(os.path.join(out, fn), encoding='utf-8', errors='surrogateescape'):
        t, mode, uid, gid, size, path = ln.rstrip('\n').split('\t')
        m[path] = (t, mode, uid, gid, size)
    return m
def cont(fn):
    m = {}
    for ln in open(os.path.join(out, fn), encoding='utf-8', errors='surrogateescape'):
        t, path, h = ln.rstrip('\n').split('\t')
        m[path] = h
    return m
mb, mp = meta('06-tree-base.tsv'), meta('06-tree-probe.tsv')
cb, cp = cont('07-content-base.tsv'), cont('07-content-probe.tsv')
print("kind\tpath\tdetail")
for p in sorted(set(mp) - set(mb)):
    print("ADDED\t%s\ttype=%s mode=%s uid=%s gid=%s size=%s sha=%s" % ((p,)+mp[p]+(cp.get(p,''),)))
for p in sorted(set(mb) - set(mp)):
    print("REMOVED\t%s\ttype=%s mode=%s uid=%s gid=%s size=%s sha=%s" % ((p,)+mb[p]+(cb.get(p,''),)))
for p in sorted(set(mb) & set(mp)):
    d = []
    if mb[p] != mp[p]:
        for k, a, b in zip(("type","mode","uid","gid","size"), mb[p], mp[p]):
            if a != b: d.append("%s:%s->%s" % (k, a, b))
    if cb.get(p) != cp.get(p):
        d.append("sha:%s->%s" % (cb.get(p), cp.get(p)))
    if d:
        print("CHANGED\t%s\t%s" % (p, " ".join(d)))
PY
N_ADD=$(grep -c '^ADDED'   "$OUT/08-diff.tsv" || true)
N_REM=$(grep -c '^REMOVED' "$OUT/08-diff.tsv" || true)
N_CHG=$(grep -c '^CHANGED' "$OUT/08-diff.tsv" || true)
log "差异：added=$N_ADD removed=$N_REM changed=$N_CHG"

# ---------------------------------------------------------------- S9 提取树交叉校验
log "S9 提取树 × 镜像内容 sha 交叉校验（rdump 保真度）"
X="$OUT/_extract"
rm -rf "$X"; mkdir -p "$X/base" "$X/probe"
t debugfs -R "rdump / $X/base"  "$BASE_IMG"  2>&1 | grep -v 'changing ownership' | sed 's/^/[base] /'
t debugfs -R "rdump / $X/probe" "$PROBE_IMG" 2>&1 | grep -v 'changing ownership' | sed 's/^/[probe] /'
{
  echo "# 09 交叉校验：rdump 提取出来的文件内容 sha 是否与 debugfs cat 一致"
  for w in base probe; do
    bad=0; n=0
    while IFS=$'\t' read -r t p h; do
      [ "$t" = "F" ] || continue
      n=$((n+1))
      g=$(sha256sum "$X/$w$p" 2>/dev/null | cut -d' ' -f1)
      [ "$g" = "$h" ] || { bad=$((bad+1)); echo "MISMATCH $w $p extract=$g image=$h"; }
    done < <(cat "$OUT/07-content-$w.tsv")
    echo "$w files=$n mismatch=$bad"
  done
} > "$OUT/09-extract-crosscheck.txt"
grep -q 'mismatch=0' "$OUT/09-extract-crosscheck.txt" || log "警告：提取树与镜像 sha 有出入（见 09）"

# ---------------------------------------------------------------- S10 回滚命令
log "S10 回滚命令"
{
  echo "# 10 回滚（本轮零设备：以下命令**均未执行**，仅供将来上机轮使用）"
  echo
  echo "## 10a 本地（把演练副本丢掉即可，源镜像自始未改）"
  echo "rm -f $BASE_IMG $PROBE_IMG"
  echo "sha256sum $SRC   # 期望仍为 $SRC_SHA"
  echo
  echo "## 10b 上机前：现役镜像记账（需要设备，本轮未做）"
  echo "# 注意 cell.json 的 vendor_image = /var/lib/droidloom/images/current/images/vendor.raw.img，"
  echo "# 而 current 是符号链接（install-runtime:157）⇒ 必须 readlink -f 拿真身再记账。"
  echo "ssh root@192.168.7.1 'V=\$(readlink -f /var/lib/droidloom/images/current)/images/vendor.raw.img; \\"
  echo "  ls -l \$V; sha256sum \$V; stat -c%s \$V'"
  echo
  echo "## 10c 上机：装演练镜像（需要设备写 + 用户放行；本轮未做）"
  echo "scp $PROBE_IMG root@192.168.7.1:/root/vendor-r91-probe.img"
  echo "ssh root@192.168.7.1 'set -e; \\"
  echo "  V=\$(readlink -f /var/lib/droidloom/images/current)/images/vendor.raw.img; \\"
  echo "  cp -p \$V \$V.bak.\$(date +%Y%m%d-%H%M%S); cp /root/vendor-r91-probe.img \$V; sha256sum \$V'"
  echo "droidloomctl restart    # 冷启 cell"
  echo "adb -s 10.177.0.2:5555 shell ls -l /vendor/bin/hw/droidloom-probe"
  echo
  echo "## 10d 回滚（判据红即执行）"
  echo "ssh root@192.168.7.1 'set -e; \\"
  echo "  V=\$(readlink -f /var/lib/droidloom/images/current)/images/vendor.raw.img; \\"
  echo "  cp -p \$V.bak.<STAMP> \$V; sha256sum \$V'"
  echo "droidloomctl restart"
  echo "sha256sum $BASE_IMG   # 本机留档：$BASE_IMG = 源镜像逐字节拷贝"
} > "$OUT/10-rollback.txt"
BASE_SHA=$(t sha256sum "$BASE_IMG" | cut -d' ' -f1)
PROBE_SHA=$(t sha256sum "$PROBE_IMG" | cut -d' ' -f1)

# ---------------------------------------------------------------- S11 判定
VERDICT=FAIL; RC=3
if [ "$FSCK_RC" = "0" ] && [ "$N_ADD" = "1" ] && [ "$N_REM" = "0" ] && [ "$N_CHG" = "0" ] \
   && [ "$(grep -c "^ADDED	$TARGET_PATH	" "$OUT/08-diff.tsv" || true)" = "1" ] \
   && [ "$BASE_SHA" = "$SRC_SHA" ] && [ "$GATE_PROBE" = "OK" ]; then
  VERDICT=PASS; RC=0
fi

{
  echo "{"
  echo "  \"verdict\": \"$VERDICT\","
  echo "  \"src\": \"$SRC\","
  echo "  \"src_size\": $SRC_SZ,"
  echo "  \"src_sha256\": \"$SRC_SHA\","
  echo "  \"fs_magic\": \"$FS_TYPE\","
  echo "  \"base_sha256\": \"$BASE_SHA\","
  echo "  \"probe_sha256\": \"$PROBE_SHA\","
  echo "  \"target_path\": \"$TARGET_PATH\","
  echo "  \"payload_sha256\": \"$(t sha256sum "$PAYLOAD" | cut -d' ' -f1)\","
  echo "  \"e2fsck_rc\": ${FSCK_RC:-null},"
  echo "  \"supervisor_gate_base\": \"$GATE_BASE\","
  echo "  \"supervisor_gate_probe\": \"$GATE_PROBE\","
  echo "  \"diff_added\": $N_ADD,"
  echo "  \"diff_removed\": $N_REM,"
  echo "  \"diff_changed\": $N_CHG,"
  echo "  \"tree_files\": $(awk -F'\t' '$1=="F"' "$OUT/06-tree-base.tsv" | wc -l),"
  echo "  \"device_touched\": false,"
  echo "  \"root_used\": false,"
  echo "  \"loop_mount_used\": false"
  echo "}"
} > "$OUT/11-summary.json"

if [ "$KEEP_IMAGES" != "1" ]; then
  log "KEEP_IMAGES=$KEEP_IMAGES ⇒ 删除镜像副本（tree/manifest 保留）"
  rm -f "$BASE_IMG" "$PROBE_IMG"
fi
rm -rf "$X"

log "结论 $VERDICT  (added=$N_ADD removed=$N_REM changed=$N_CHG fsck_rc=$FSCK_RC)"
log "产物目录 $OUT"
printf 'screen_teardown=N/A\nscreen_teardown_reason=host-only offline image repack drill（零设备访问/无 Linux 面板）\n'
exit $RC
