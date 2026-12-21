#!/bin/bash
# camera-frame-gate.sh — 相机出图判据门（第七十六轮 lane C，2026-12-11）
#
# 把「相机只到 probe、不出图」变成可复跑判据：
#   --check     在设备上配 media 链路（sensor→csiphy→csid→vfe_rdi→videoN），
#               v4l2-ctl --stream-mmap 取 1 帧 → 判帧（字节数/非零占比/均值/方差）。
#   --judge F   离线判一个已落盘的帧文件（--check 与 --selftest 共用同一判据）。
#   --selftest  离线自检：阴性对照（全 0 帧/截短帧/空文件）必须 FAIL，
#               正样本（合成帧）必须 PASS；不碰设备。
#
# 退出码（三态）：0 = PASS；1 = FAIL（取不到帧或帧判据不过）；2 = 用法/环境错。
#
# 用法：
#   kernel/camera/scripts/camera-frame-gate.sh --check [--sensor s5kjns|gc08a8] [--host root@192.168.7.1]
#                        [--video /dev/video0] [--width 4080 --height 3072 --fourcc pgAA]
#                        [--out /tmp] [--count 1]
#   kernel/camera/scripts/camera-frame-gate.sh --judge /tmp/frame.raw
#   kernel/camera/scripts/camera-frame-gate.sh --selftest
#
# 设备要求：root@<host> 可达，有 media-ctl/v4l2-ctl/python3；设备侧只写 /tmp。
# 设备访问一律经 device/scripts/device-lock.sh 串行（.pi/CONCURRENCY.md §1.3）。
# 链路依据：/tmp/media0-topology.txt（r76 实测，qcom-camss 7.4.0，/dev/media0 49 entity）。
set -uo pipefail

REPO=$(cd "$(dirname "$0")/../../.." && pwd)
TAB=${TAB:-root@192.168.7.1}
OUT=${OUT:-/tmp}
PASS=0; FAIL=0

die2() { echo "usage/env error: $*" >&2; exit 2; }
ok()   { printf '  PASS  %s\n' "$*"; PASS=$((PASS+1)); }
bad()  { printf '  FAIL  %s\n' "$*"; FAIL=$((FAIL+1)); }

# ---- 内置链路 profile：sensor => (sensor_fmt, csiphy, csid, rdi, video, w, h, fourcc, i2c_addr)
sensor_profile() {
	case "$1" in
	s5kjns) # 后置主摄 v4l-subdev28 → csiphy3(v4l-subdev3) → csid0(v4l-subdev6) → vfe0_rdi0(v4l-subdev11) → video0
		echo "SGRBG10_1X10/4080x3072 msm_csiphy3 msm_csid0 msm_vfe0_rdi0 /dev/video0 4080 3072 pgAA 11-0056" ;;
	gc08a8) # 前摄 v4l-subdev31 → csiphy4(v4l-subdev4) → csid1(v4l-subdev7) → vfe1_rdi0(v4l-subdev14) → video3
		echo "SRGGB10_1X10/3264x2448 msm_csiphy4 msm_csid1 msm_vfe1_rdi0 /dev/video3 3264 2448 pRAA 12-0031" ;;
	*) die2 "未知 sensor profile：$1（s5kjns|gc08a8）" ;;
	esac
}

dev() { "$REPO/device/scripts/device-lock.sh" -w 120 ssh "$TAB" "$@"; }

# ---- 判帧：exit 0=好帧 1=坏帧/取不到；输出原始读数
# 判据：字节数 > MIN_BYTES；非零字节占比 > MIN_NONZERO_RATIO；stddev > MIN_STDDEV（防恒值帧）。
MIN_BYTES=${MIN_BYTES:-1000000}
MIN_NONZERO_RATIO=${MIN_NONZERO_RATIO:-0.01}
MIN_STDDEV=${MIN_STDDEV:-1.0}

judge() { # $1=frame path
	local f=$1
	[ -s "$f" ] || { echo "  JUDGE  $f：不存在/空 ⇒ FAIL"; return 1; }
	python3 - "$f" "$MIN_BYTES" "$MIN_NONZERO_RATIO" "$MIN_STDDEV" <<'EOF'
import sys, array, math
f, minb, minnz, minsd = sys.argv[1], int(sys.argv[2]), float(sys.argv[3]), float(sys.argv[4])
d = open(f, "rb").read()
n = len(d)
zeros = d.count(0)
nzr = (n - zeros) / n if n else 0.0
sample = array.array("B", d[: 8 << 20])
mean = sum(sample) / len(sample) if sample else 0.0
var = sum((x - mean) ** 2 for x in sample) / len(sample) if sample else 0.0
sd = math.sqrt(var)
print(f"  JUDGE  {f}: bytes={n} nonzero_ratio={nzr:.4f} mean={mean:.3f} stddev={sd:.3f} "
      f"min={min(sample) if sample else 0} max={max(sample) if sample else 0}")
bad = []
if n <= minb: bad.append(f"bytes={n}<={minb}")
if nzr <= minnz: bad.append(f"nonzero_ratio={nzr:.4f}<={minnz}")
if sd <= minsd: bad.append(f"stddev={sd:.3f}<={minsd}")
print("  JUDGE  verdict=" + ("FAIL (" + "; ".join(bad) + ")" if bad else "PASS"))
sys.exit(1 if bad else 0)
EOF
}

# ---- 离线合成正样本（统计上必过判据的帧）
make_positive_sample() { # $1=out  $2=w  $3=h
	python3 - "$1" "$2" "$3" <<'EOF'
import sys
f, w, h = sys.argv[1], int(sys.argv[2]), int(sys.argv[3])
buf = bytearray(w * h * 2)
for i in range(0, len(buf), 2):
	buf[i] = (i // 2) % 256
	buf[i + 1] = ((i // 2) * 7) % 256
open(f, "wb").write(buf)
EOF
}

# ===================================================================
# --judge
# ===================================================================
do_judge() {
	[ -n "${JF:-}" ] || die2 "--judge 需要文件参数"
	echo "== judge $JF  阈值 MIN_BYTES=$MIN_BYTES MIN_NONZERO_RATIO=$MIN_NONZERO_RATIO MIN_STDDEV=$MIN_STDDEV"
	judge "$JF"; local rc=$?
	[ $rc -eq 0 ] && echo "RESULT: PASS (rc=0)" || echo "RESULT: FAIL (rc=$rc)"
	exit $rc
}

# ===================================================================
# --check（设备侧）
# ===================================================================
do_check() {
	[ -n "$SENSOR" ] || die2 "--check 需要 --sensor（或用默认 s5kjns）"
	read -r SFMT CSIPHY CSID RDI VIDEO W H FOURCC SEN_ENT <<< "$(sensor_profile "$SENSOR")"
	# 显式参数覆盖 profile
	W=${WIDTH:-$W}; H=${HEIGHT:-$H}; FOURCC=${FOURCC:-$FOURCC}; VIDEO=${VIDEO_NODE:-$VIDEO}
	FRAME_OUT="$OUT/frame-$SENSOR-r76.raw"

	echo "== camera-frame-gate --check sensor=$SENSOR host=$TAB chain=$CSIPHY→$CSID→$RDI→$VIDEO fmt=$SFMT node_fmt=${W}x${H} $FOURCC"

	echo "== [1/4] media-ctl 配链路（enable links + 全链 set-v4l2）"
	# 设备侧脚本整体生成 → scp → 执行（避免多层引号拼坏）
	cat > /tmp/cam-frame-setup.sh <<EOF
#!/bin/bash
set -e
m() { media-ctl -d /dev/media0 "\$@"; }
m -l '"$CSIPHY":1->"$CSID":0[1]'
m -l '"$CSID":1->"$RDI":0[1]'
m --set-v4l2 '"$SENSOR $SEN_ENT":0[fmt:$SFMT]'
m --set-v4l2 '"$CSIPHY":0[fmt:$SFMT]'
m --set-v4l2 '"$CSIPHY":1[fmt:$SFMT]'
m --set-v4l2 '"$CSID":0[fmt:$SFMT]'
m --set-v4l2 '"$CSID":1[fmt:$SFMT]'
m --set-v4l2 '"$RDI":0[fmt:$SFMT]'
m --set-v4l2 '"$RDI":1[fmt:$SFMT]'
echo LINK_FMT_RC=0
EOF
	timeout -k 5 30 scp -q /tmp/cam-frame-setup.sh "$TAB:/tmp/cam-frame-setup.sh" \
		&& dev "bash /tmp/cam-frame-setup.sh" \
		|| { echo "RESULT: FAIL (media-ctl 配链路失败)"; exit 1; }

	echo "== [2/4] v4l2-ctl 配视频节点格式（$VIDEO ${W}x${H} $FOURCC）"
	dev "v4l2-ctl -d $VIDEO --set-fmt-video=width=$W,height=$H,pixelformat=$FOURCC && v4l2-ctl -d $VIDEO --get-fmt-video" \
		|| { echo "RESULT: FAIL (set-fmt 失败)"; exit 1; }

	echo "== [3/4] 取帧 --stream-mmap --stream-count=${COUNT} → $FRAME_OUT"
	dev "rm -f $FRAME_OUT; timeout 30 v4l2-ctl -d $VIDEO --stream-mmap --stream-count=$COUNT --stream-to=$FRAME_OUT; echo STREAM_RC=\$?; ls -l $FRAME_OUT" \
		> /tmp/cam-frame-check-capture.log 2>&1
	CAP_RC=$(grep -o 'STREAM_RC=[0-9]*' /tmp/cam-frame-check-capture.log | tail -1 | cut -d= -f2)
	cat /tmp/cam-frame-check-capture.log
	[ "$CAP_RC" = "0" ] || { echo "RESULT: FAIL (v4l2-ctl 流式取帧 rc=${CAP_RC:-timeout}，见 /tmp/cam-frame-check-capture.log)"; exit 1; }

	echo "== [4/4] 判帧（设备侧）+ sha256（判帧脚本推到设备 /tmp 执行）"
	cat > /tmp/cam-frame-judge.py <<'EOF'
import sys, array, math
f, minb, minnz, minsd = sys.argv[1], int(sys.argv[2]), float(sys.argv[3]), float(sys.argv[4])
d = open(f, "rb").read()
n = len(d)
zeros = d.count(0)
nzr = (n - zeros) / n if n else 0.0
sample = array.array("B", d[: 8 << 20])
mean = sum(sample) / len(sample) if sample else 0.0
var = sum((x - mean) ** 2 for x in sample) / len(sample) if sample else 0.0
sd = math.sqrt(var)
print(f"JUDGE {f}: bytes={n} nonzero_ratio={nzr:.4f} mean={mean:.3f} stddev={sd:.3f} "
      f"min={min(sample) if sample else 0} max={max(sample) if sample else 0}")
bad = []
if n <= minb: bad.append(f"bytes={n}<={minb}")
if nzr <= minnz: bad.append(f"nonzero_ratio={nzr:.4f}<={minnz}")
if sd <= minsd: bad.append(f"stddev={sd:.3f}<={minsd}")
print("verdict=" + ("FAIL (" + "; ".join(bad) + ")" if bad else "PASS"))
sys.exit(1 if bad else 0)
EOF
	: > /tmp/cam-frame-check-judge.log
	dev "sha256sum $FRAME_OUT" >>/tmp/cam-frame-check-judge.log 2>&1
	timeout -k 5 30 scp -q /tmp/cam-frame-judge.py "$TAB:/tmp/cam-frame-judge.py" \
		&& dev "python3 /tmp/cam-frame-judge.py $FRAME_OUT $MIN_BYTES $MIN_NONZERO_RATIO $MIN_STDDEV" \
			>>/tmp/cam-frame-check-judge.log 2>&1
	cat /tmp/cam-frame-check-judge.log
	if grep -q 'verdict=PASS' /tmp/cam-frame-check-judge.log; then
		echo "RESULT: PASS — 真帧在设备 $FRAME_OUT（主机可 scp 回同路径）"
		exit 0
	else
		echo "RESULT: FAIL — 帧判据不过（排查：dev 'dmesg | grep -iE \"camss|csid|csiphy\" | tail'）"
		exit 1
	fi
}

# ===================================================================
# --selftest（离线，不碰设备）
# ===================================================================
do_selftest() {
	local T=/tmp/cam-gate-selftest.$$
	mkdir -p "$T"
	trap 'rm -rf "$T"' EXIT

	# 阴性 1：全 0 帧 ⇒ FAIL
	head -c 15679488 /dev/zero > "$T/neg-zero.raw"
	judge "$T/neg-zero.raw" >/dev/null 2>&1; [ $? -eq 1 ] \
		&& ok "阴性1 全0帧 ⇒ FAIL (rc=1)" || bad "阴性1 全0帧未 FAIL"

	# 阴性 2：截短帧（1KB，远小于 MIN_BYTES）⇒ FAIL
	head -c 1024 /dev/urandom > "$T/neg-trunc.raw"
	judge "$T/neg-trunc.raw" >/dev/null 2>&1; [ $? -eq 1 ] \
		&& ok "阴性2 截短帧(1KB) ⇒ FAIL (rc=1)" || bad "阴性2 截短帧未 FAIL"

	# 阴性 3：op 拿不到帧（空文件）⇒ 退出码 ≠ 0
	: > "$T/neg-empty.raw"
	judge "$T/neg-empty.raw" >/dev/null 2>&1; RC=$?
	[ "$RC" -ne 0 ] && ok "阴性3 拿不到帧(空文件) ⇒ rc=$RC ≠ 0" || bad "阴性3 空文件 rc=0（判据失效）"

	# 正样本：合成帧（4080x3072 10bit packed 尺寸）⇒ PASS
	make_positive_sample "$T/pos-synth.raw" 4080 3072
	judge "$T/pos-synth.raw" >/dev/null 2>&1; [ $? -eq 0 ] \
		&& ok "正样本 合成帧(4080x3072) ⇒ PASS (rc=0)" || bad "正样本未 PASS"

	# 正样本统计打印一次（供报告引用）
	echo "-- 正样本判据读数："; judge "$T/pos-synth.raw" || true

	printf 'PASS=%d FAIL=%d\n' "$PASS" "$FAIL"
	[ "$FAIL" -eq 0 ] || exit 1
	exit 0
}

# ===================================================================
# 参数解析
# ===================================================================
MODE=; SENSOR=s5kjns; WIDTH=; HEIGHT=; FOURCC=; VIDEO_NODE=; COUNT=1; JF=
while [ $# -gt 0 ]; do
	case "$1" in
	--check) MODE=check ;;
	--selftest) MODE=selftest ;;
	--judge) MODE=judge; JF=${2:-}; shift ;;
	--sensor) SENSOR=$2; shift ;;
	--host) TAB=$2; shift ;;
	--video) VIDEO_NODE=$2; shift ;;
	--width) WIDTH=$2; shift ;;
	--height) HEIGHT=$2; shift ;;
	--fourcc) FOURCC=$2; shift ;;
	--out) OUT=$2; shift ;;
	--count) COUNT=$2; shift ;;
	-h|--help) sed -n '2,25p' "$0"; exit 0 ;;
	*) die2 "未知参数 $1" ;;
	esac
	shift
done
[ -n "$MODE" ] || die2 "需要 --check | --judge F | --selftest"
case $MODE in
	check) do_check ;;
	judge) do_judge ;;
	selftest) do_selftest ;;
esac
