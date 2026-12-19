#!/usr/bin/env bash
# 第十一轮 gate：--lane k | --lane g | 无参 = 两条都跑
# 退出码：0 = PASS；1 = FAIL；2 = 用法错
set -uo pipefail
REPO=/home/xuqianhui/y700-elden
cd "$REPO" || exit 2
SELF=$(basename "$0")
fail() { echo "  FAIL: $*"; RC=1; }
ok()   { echo "  ok:   $*"; }
skip() { echo "  SKIP: $*"; }

RC=0
DO_K=0; DO_G=0
case "${1:---all}" in
  --lane) case "${2:-}" in k) DO_K=1;; g) DO_G=1;; *) echo "usage: $SELF --lane k|g"; exit 2;; esac;;
  --all|"") DO_K=1; DO_G=1;;
  *) echo "usage: $SELF [--lane k|g]"; exit 2;;
esac

# ---------------- lane K ----------------
lane_k() {
  echo "== lane K: vk200 preserve-mask 落账 =="
  local img=out/boot-elden-vk200.img
  local src=out/boot-elden-t82-preserve-mask-20261204.img
  if [ ! -e "$img" ]; then fail "缺 $img"; return; fi
  ok "存在 $img"
  # K1 生产件与 lane I 试机件必须同字节（不重建 ⇒ 同 sha）
  local h200 hsrc
  h200=$(sha256sum "$img" | cut -d' ' -f1)
  hsrc=$(sha256sum "$src" | cut -d' ' -f1)
  [ "$h200" = "$hsrc" ] && ok "sha256 == lane I 试机件（$h200）" || fail "sha 不同：$h200 vs $hsrc"
  # K2 registry 有 vk200 行，且行内 sha256 前缀与件一致
  if ! grep -q '^vk200	' versions/vk-registry.tsv; then fail "versions/vk-registry.tsv 无 vk200 行"; else
    ok "registry 有 vk200 行"
    grep '^vk200	' versions/vk-registry.tsv | grep -q "${h200:0:8}" \
      && ok "registry 行含件 sha 前 8 位 ${h200:0:8}" || fail "registry 行不含件 sha 前 8 位"
  fi
  # K3 manifest 存在且四段哈希自洽
  local mf=out/boot-elden-vk200.manifest
  if [ ! -f "$mf" ]; then fail "缺 $mf"; else
    ok "存在 $mf"
    for k in image_sha256 kernel_sha256 dtb_sha256 ramdisk_sha256; do
      grep -q "^$k=" "$mf" && ok "manifest 有 $k" || fail "manifest 缺 $k"
    done
    grep -q "^image_sha256=$h200$" "$mf" && ok "manifest image_sha256 == 件" || fail "manifest image_sha256 不匹配"
    grep -q '^dtb_sha256=8d1468a4' "$mf" && ok "DTB == 生产 DTB 8d1468a4" || fail "DTB 不是生产 DTB"
    grep -q '^ramdisk_sha256=3282ae6c' "$mf" && ok "ramdisk == out/ramdisk-vk189-extracted.cpio.gz" || fail "ramdisk 非全量件"
  fi
  # K4 UTS 必须与在机 /lib/modules 目录同名（零模块部署的前提）
  local rel
  rel=$(grep '^kernel_release=' out/boot-elden-vk200.manifest 2>/dev/null | cut -d= -f2-)
  if [ -n "$rel" ] && [ -d "build/modules/$rel" -o -d "/nonexistent" ]; then :; fi
  case "$rel" in
    *-ga6726a2def8f) ok "UTS 与生产一致（$rel）⇒ 零模块部署" ;;
    *) fail "UTS 与生产 /lib/modules 不一致：'$rel'" ;;
  esac
  # K5 补丁证据（2026-12-04 父代理裁定 B：原判据「树内 arm-smmu.c 含新函数」与「K 不改内核树工作区」冲突，
  #   且实测该树从未打过补丁 ⇒ 换成等强的件内证据：补丁文件 sha + 件内命中 + 树自产件不命中）
  local tree=build/replay-20261129/pristine-7.3.6
  local patch=patches-userland/arm-smmu-preserve-mask-20261204/0001-iommu-arm-smmu-measure-smr-mask-width.patch
  local psha; psha=$(sha256sum "$patch" 2>/dev/null | cut -d' ' -f1)
  [ "$psha" = bfb99f3b700bcae09e2d15ed54fd61e7a37cd63600f0682cb89ff30bec2b64f7 ] \
    && ok "补丁文件 sha256 = bfb99f3b…b64f7" || fail "补丁文件缺失或 sha 不符（'$psha'）"
  local tmpd hits=-1 thits
  tmpd=$(mktemp -d)
  if timeout -k 5 120 python3 scripts/mkbootimg.py --unpack "$img" --unpack-dir "$tmpd/u" >/dev/null 2>&1; then
    hits=$(zcat -f "$tmpd/u/kernel" | strings | grep -c 'preserved SMR mask width')
  fi
  rm -rf "$tmpd"
  [ "$hits" = 1 ] && ok "件内 kernel 段命中补丁串 1 次" || fail "件内 kernel 段命中补丁串 $hits 次（期望 1）"
  if [ -f "$tree/arch/arm64/boot/Image.gz" ]; then
    thits=$(zcat -f "$tree/arch/arm64/boot/Image.gz" | strings | grep -c 'preserved SMR mask width')
    [ "$thits" = 0 ] && ok "树自产 Image.gz 命中 0 次（补丁只在件里）" || fail "树自产 Image.gz 也命中 $thits 次"
  else
    skip "树自产 Image.gz 不存在 ⇒ 第三条判据 SKIP"
  fi
  # K6 报告存在
  [ -s archive/20261219-reports-old/vk200-preserve-mask-20261204.md ] && ok "有 archive/20261219-reports-old/vk200-preserve-mask-20261204.md" || fail "缺 vk200 报告"
  # K7 不越界：版本表现存 vk 行数不减少（2026-12-04 裁定 A：行数 ≠ 最高号 200，本表历史有断号/退役行记在别的表，
  #   故用「首尾锚点 + 开工基线行数 149」判历史未被截断）
  local n; n=$(grep -c '^vk[0-9]' versions/vk-registry.tsv)
  if grep -q '^vk50	' versions/vk-registry.tsv && grep -q '^vk199	' versions/vk-registry.tsv \
     && [ "$n" -ge 149 ]; then
    ok "registry 首尾锚点 vk50/vk199 在位，行数 $n ≥ 149（基线）"
  else
    fail "registry 历史被改动：行数 $n（期望 ≥149）或 vk50/vk199 锚点缺失"
  fi
}

# ---------------- lane G ----------------
lane_g() {
  echo "== lane G: 设备部署门 =="
  local probe=scripts/check-device-deployed.py doc=scripts/doctor/46-device-deployed.py
  for f in "$probe" "$doc"; do
    [ -s "$f" ] && ok "有 $f" || fail "缺 $f"
  done
  [ -s "$probe" ] && python3 -c "import ast,sys;ast.parse(open('$probe').read())" \
    && ok "$probe 语法 OK" || fail "$probe 语法错"
  # G1 门已接线到 ALL（门写了没人跑 = 没门）
  grep -q '46-device-deployed.py' scripts/check-doctor.sh && ok "check-doctor ALL 含 46" || fail "check-doctor ALL 未含 46"
  # G2 不进 FAST（需要 ssh）
  local fast; fast=$(sed -n 's/^FAST="\(.*\)"$/\1/p' scripts/check-doctor.sh)
  case "$fast" in *46-device-deployed*) fail "46 不许进 FAST 档（需 ssh）";; *) ok "46 不在 FAST 档";; esac
  # G3 反作弊自测
  local out rc
  out=$(timeout -k 5 120 python3 "$doc" --selftest 2>&1); rc=$?
  echo "$out" | tail -8 | sed 's/^/    /'
  [ $rc -eq 0 ] && ok "46 --selftest rc=0" || fail "46 --selftest rc=$rc"
  # G4 探针离线必须诚实 SKIP（rc=0 + 明确 SKIP 行），用不可达目标注入
  out=$(timeout -k 5 60 python3 "$probe" --host 127.0.0.1 --ssh-port 1 --json 2>&1); rc=$?
  echo "$out" | tail -4 | sed 's/^/    /'
  if [ $rc -eq 0 ] && echo "$out" | grep -qi 'skip'; then ok "离线 ⇒ SKIP（rc=0）"; else fail "离线未走诚实 SKIP（rc=$rc）"; fi
  # G5 报告 + 指针
  [ -s archive/20261219-reports-old/device-deployed-gate-20261204.md ] && ok "有报告" || fail "缺 archive/20261219-reports-old/device-deployed-gate-20261204.md"
  grep -q 'device-deployed' TASKS/NEXT.md 2>/dev/null && ok "TASKS/NEXT.md 有指针" || fail "TASKS/NEXT.md 无指针"
}

[ $DO_K -eq 1 ] && lane_k
[ $DO_G -eq 1 ] && lane_g
echo "== gate rc=$RC =="
exit $RC
