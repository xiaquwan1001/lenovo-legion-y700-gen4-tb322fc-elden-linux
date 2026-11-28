#!/bin/bash
# 05f-abi.sh — §5f ABI 敏感项一致性（内核 ↔ 模块树）。
#
# 2026-10-23 实受：build/m1-73/.config 遗留 CONFIG_SUSPEND=y（vk128/vk129 失败实验未还原），
# 它把 struct device.of_node 从 624 推到 680；而 /lib/modules/<UTS> 当时指向 -abi-suspend
# 模块树（UTS 与内核逐字相同）⇒ vermagic 拦不住 ⇒ fastrpc 读 of_node=NULL → rpmsg 死循环、
# /dev/fastrpc-* 全缺、SSC 传感器全废；用该 config 编出的内核上机「背光亮一下即掉电」。
# 本节查两件事：(a) 构建树 .config 与 SSOT 的 ABI 敏感项；(b) vmlinux 里 of_node 偏移可读。
. "$(dirname "$0")/_lib.sh"

section '5f. ABI 敏感项一致性（内核 ↔ 模块树）'
_abi_trees=""
# 2026-11-05 清理后改为**动态发现**：任何 build/*/.config 或 linux/.config 都参与核对
# （原写死 build/m1-73 等，树被归档后会静默跳过 ⇒ 门禁失效）。
for _c in build/*/.config linux/.config; do
  [ -f "$_c" ] && _abi_trees="$_abi_trees ${_c%/.config}"
done
if [ -z "$_abi_trees" ]; then
  # 2026-11-19 起 /warn 的措词要点名「不可核 ≠ 核过没问题」与恢复入口：用户的清理把 build/ 删了，
  # 后续 agent 看到这行 WARN 不能当成「已检查过」或「环境噪声」而忽略。
  warnf "未找到任何内核树的 .config（build/*/ 或 linux/）→ 本轮 ABI 核对跳过（不可核，不是核过没问题）；重建入口见 versions/layout.tsv 注释，影响记录 reports/disk-cleanup-20261119-validation-impact.md"
else
  for _t in $_abi_trees; do
    _abi_out=$(bash "$HELPERS/check-abi-config.sh" "$_t/.config" 2>&1)
    if [ $? -eq 0 ]; then
      ok "$_t/.config ABI 敏感项与 SSOT 一致"
    else
      _d=$(printf '%s\n' "$_abi_out" | grep -E '\[FAIL\]' | sed -E 's/^ +\[FAIL\] +//' | tr '\n' ';' | cut -c1-200)
      bad "$_t/.config ABI 敏感项漂移（与机内模块树不兼容）: $_d"
    fi
  done
fi

_of_tree=$(for _t in $_abi_trees; do [ -f "$_t/vmlinux" ] && { echo "$_t"; break; }; done)
if [ -n "${_of_tree:-}" ] && command -v pahole >/dev/null 2>&1; then
  _off=$(pahole -C device "$_of_tree/vmlinux" 2>/dev/null | awk '/struct device_node \* +of_node/{gsub(/\*/,"",$(NF-2)); print $(NF-2)}' | tr -d ';')
  if [ -n "$_off" ]; then
    ok "$_of_tree vmlinux: struct device.of_node @ $_off（部署的模块必须读同一偏移）"
  elif ! readelf -S "$_of_tree/vmlinux" 2>/dev/null | grep -q '\.BTF'; then
    # 没有 .BTF 段 ⇒ pahole 本来就读不了（2026-11-29 实测 build/daily/vmlinux：
    #   `libbpf: failed to find '.BTF' ELF section`）。这不是「偏移核对失败」，
    #   而是「该树的调试信息形态不支持」，结论仍然是【未核】——措辞必须让人看得出区别。
    warnf "$_of_tree/vmlinux 无 .BTF 段（该树未开 CONFIG_DEBUG_INFO_BTF）⇒ struct device.of_node 偏移**未核**，不是核过没问题；要核就换开 BTF 的树或 nm/objdump 走 dwarf"
  else
    warnf "$_of_tree/vmlinux 有 .BTF 但取不到 of_node 成员（pahole 版本/成员改名？）⇒ **未核**"
  fi
else
  [ -n "${_of_tree:-}" ] && warnf "缺 pahole 或 $_of_tree/vmlinux → 跳过 of_node 偏移核对"
fi
