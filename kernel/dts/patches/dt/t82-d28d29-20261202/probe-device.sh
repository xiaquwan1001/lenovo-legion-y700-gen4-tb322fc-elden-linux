#!/bin/sh
# probe-device.sh — T82 D28/D29 上机判据（设备侧执行；只读，不改设备任何文件）
#
# 判据来源 = archive/20261219-reports-old/t82-d28d29-prep-20261202.md（诊断/改法/机判边界/回滚指纹）。
# 被测改动 = patches/dt/t82-d28d29-20261202/0001-*.patch（mdss 收回 iommus、DPU 不再挂）。
#
# 用法（设备上，root）:
#   scp patches/dt/t82-d28d29-20261202/probe-device.sh root@<设备>:/tmp/
#   ssh root@<设备> 'sh /tmp/probe-device.sh'
#
# 前提 = **冷起**（power off → 上电）后这一轮 boot。warm 复位 / kexec 会粘 Q28 坏态
# （PITFALLS #166/#224），那种 boot 的 dmesg 不作判据；脚本不检查这一点，靠人保证。
#
# 三态出口: PASS=0 / FAIL=1 / SKIP=2
#   机判（脚本）：DT 里 iommus 挂在哪、DRM 是否注册、dmesg 有无 SMMU 故障。
#   人判（必须人看，脚本判不了）：屏上真的有字（fbcon/桌面）、背光正常、DP 口出图。
#
# 回滚（任一 FAIL 就做，回滚后重烧 DTB 再冷起一轮）:
#   在板文件里把这两处还原（等价于 `git apply -R 0001-*.patch`）:
#       &mdss {
#               memory-region = <&splash_mem>;
#               /delete-property/ iommus;      <-- 还原这一行
#               status = "okay";
#       };
#
#       &mdss_mdp {
#               iommus = <&apps_smmu 0x800 0x2>;   <-- 还原这段覆盖
#       };
#   本脚本不改设备，无需「撤销脚本副作用」。

set -u

MDSS_NODE=/proc/device-tree/soc@0/display-subsystem@ae00000
DPU_NODE=/proc/device-tree/soc@0/display-controller@ae01000
TMP=$(mktemp /tmp/t82-d28d29.XXXXXX) || exit 2
trap 'rm -f "$TMP"' EXIT INT TERM

say() { printf '%s\n' "$*"; }

# ---------------------------------------------------------------- 1. 本次跑的是哪一态 DT
mdss_attach=0
dpu_attach=0
[ -e "$MDSS_NODE/iommus" ] && mdss_attach=1
[ -e "$DPU_NODE/iommus" ] && dpu_attach=1
say "DT: display-subsystem@ae00000 iommus=$mdss_attach  display-controller@ae01000 iommus=$dpu_attach"

# ---------------------------------------------------------------- 2. dmesg 取样
if ! timeout -k 2 60 dmesg >"$TMP" 2>/dev/null || [ ! -s "$TMP" ]; then
	say "SKIP: dmesg 读不到（非 root 或 dmesg_restrict=1）"
	exit 2
fi
say "dmesg: $(wc -l <"$TMP") 行（$(head -1 "$TMP" | cut -c1-40) … ）"

# ---------------------------------------------------------------- 3. 判据：SMMU 故障 / mdss 绑定失败
FAULTS=$(grep -Ei 'Unhandled context fault|arm-smmu[^:]*:.*(context|global) fault' "$TMP")
BINDERR=$(grep -Ei 'display-subsystem.*(probe|bind).*(fail|error)|msm-mdss.*(probe|bind).*(fail|error)|probe of [0-9a-f]+\.display-subsystem failed' "$TMP")

say "--- mdss/dpu/arm-smmu 相关 dmesg（最多 25 行）"
grep -Ei 'mdss|dpu|arm-smmu|display-subsystem' "$TMP" | head -25 | sed 's/^/    /'
[ -n "$FAULTS" ] && { say "--- SMMU fault 行"; printf '%s\n' "$FAULTS" | sed 's/^/    /'; }
[ -n "$BINDERR" ] && { say "--- 绑定失败行"; printf '%s\n' "$BINDERR" | sed 's/^/    /'; }

# ---------------------------------------------------------------- 4. 判据：DRM 注册 + 面板连接
drm_reg=0
[ -e /sys/class/drm/card0 ] && drm_reg=1
drm_log=0
grep -qE 'Initialized msm [0-9]|dpu hardware revision' "$TMP" && drm_log=1
say "DRM: /sys/class/drm/card0=$drm_reg  dmesg 首绑证据=$drm_log"
for f in /sys/class/drm/card0-*/status; do
	[ -e "$f" ] || continue
	say "    $f = $(cat "$f")"
done

# ---------------------------------------------------------------- 5. 三态判定
# 形状先判（复核 P2-1）：跑的若是改前 DT，任何 fault 都不归本补丁，不能当回滚信号。
if [ "$mdss_attach" = 0 ] && [ "$dpu_attach" = 1 ]; then
	say "SKIP: 当前 DT 仍是改前形状（mdss 无 iommus、DPU 挂 0x800）——这轮判不了补丁；先部署改后 DTB 再冷起"
	exit 2
fi
if [ "$mdss_attach" = 1 ] && [ "$dpu_attach" = 1 ]; then
	say "SKIP: 两个节点都带 iommus（不是本补丁的形状，也不是改前形状）——核对部署的 DTB"
	exit 2
fi
if [ "$mdss_attach" = 0 ] && [ "$dpu_attach" = 0 ]; then
	say "SKIP: 两个节点都没有 iommus —— 部署的 DTB 不是预期形状"
	exit 2
fi

if [ -n "$FAULTS" ]; then
	say "FAIL: dmesg 有 SMMU context/global fault —— 附件挂回 mdss 后故障域不对，回滚"
	# 复核 P2-2：正则覆盖所有 arm-smmu 实例，不一定是本补丁那条流；先把 mdss/0x800 的候选点出来。
	say "注意: 以上 fault 可能来自无关 SMMU 实例；先看有无 stream 0x800 / mdss 字样再定回滚"
	printf '%s\n' "$FAULTS" | grep -Ei '0x800|mdss|display' | head -5 | sed 's/^/    候选: /'
	exit 1
fi
if [ -n "$BINDERR" ]; then
	say "FAIL: mdss/display-subsystem 绑定失败 —— 显示链没起来，回滚"
	exit 1
fi

if [ "$drm_reg" = 0 ]; then
	say "FAIL: DT 是改后形状，但 /sys/class/drm/card0 不存在 —— DRM 没注册成功，回滚"
	exit 1
fi
if [ "$drm_log" = 0 ]; then
	say "SKIP: DT 改后 + card0 在，但 dmesg 里没有首绑行（日志可能被截断）；重跑或人看屏"
	exit 2
fi

say "PASS: DT 改后形状（mdss iommus 在、DPU 无）+ DRM 已注册 + 无 SMMU fault"
say "人判仍未做: 屏上是否真有字（fbcon/桌面）、背光、DP 口出图"
exit 0
