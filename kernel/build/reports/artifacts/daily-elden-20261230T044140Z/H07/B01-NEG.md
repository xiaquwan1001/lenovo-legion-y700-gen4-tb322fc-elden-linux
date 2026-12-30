# B01：只给 Q01 的无 guard 对照

以下是 **准备指令，本卡未执行**。从 B01 已集成 H08 的干净内核提交另租树，不能直接拿 `8e6c3adc…` 编译（会丢整套适配）。在仓根、B01 环境中执行；`T` 是已验候选树，`REPO` 是 H00 记录的相对路径，`HEAD_SHA` 是 B01 已核的候选提交。临时树不触及候选，不为 NEG 分配 vk、打包、部署或上机。任何不等即停。

```bash
set -euo pipefail
: "${RUN:?}" "${TASK:?}" "${T:?}" "${HEAD_SHA:?}" "${REPO:?}"
test "$TASK" = B01
O="$PWD/device/out/daily-$RUN"
BASE=38d060ca77529cafec597c5858bb937b4a774b27
PARENT=8e6c3adc3a617e5bc13163945af4cbece30ee0f3
V3="$PWD/kernel/general/drafts/pstore-ram-initrd-overlap-v3-20261230/0001-local-hardening-v3.patch"
printf '%s  %s\n' 22b182c1191aa832d9721d24c35ed76ae5ed97debdd51d597c4508adb97b02a9 "$V3" | sha256sum -c -
test "$(git -C "$T" rev-parse HEAD)" = "$HEAD_SHA"
test -z "$(git -C "$T" status --porcelain)"
git -C "$T" merge-base --is-ancestor "$BASE" "$HEAD_SHA"
files=(fs/pstore/ram.c include/linux/initrd.h init/initramfs.c)
git -C "$T" diff --exit-code "$BASE" "$HEAD_SHA" -- "${files[@]}"
tag="daily-$RUN-B01-neg"
N="$PWD/kernel/cache/trees/active/$tag"
test ! -e "$N" && test ! -L "$N" || exit 2
kernel/build/scripts/tree-lease.sh take "elden:$RUN-B01" "$tag" --base "$REPO" --sha "$HEAD_SHA"
test "$(git -C "$N" rev-parse HEAD)" = "$HEAD_SHA"
test -z "$(git -C "$N" status --porcelain)"
git -C "$N" apply --check -R "$V3"
git -C "$N" apply -R "$V3"
git -C "$N" diff --exit-code "$PARENT" -- "${files[@]}"
git -C "$N" diff --name-only "$HEAD_SHA" | cmp - <(printf '%s\n' "${files[@]}")
git -C "$N" diff --cached --exit-code "$HEAD_SHA"
git -C "$N" apply --check "$V3"
```

**停点**：由 B01 按其内核树授权把这唯一的反向增量固化为干净子提交（非项目仓、不代签、留提交和增量摘要）；无授权先交父会话，不绕身份门。不把反向增量并进 H08 或候选。保持上段环境，再核实际提交、配置、构建锁和输出；例用本批严格锁 1，如 B01 有另行指定的同批锁由父会话统一安排。

```bash
NHEAD=$(git -C "$N" rev-parse HEAD)
test "$(git -C "$N" rev-parse HEAD^)" = "$HEAD_SHA"
test -z "$(git -C "$N" status --porcelain)"
git -C "$N" diff --name-only "$NHEAD" "$HEAD_SHA" | cmp - <(printf '%s\n' "${files[@]}")
# 在私有 index 中正向恢复 v3，要求整棵树与候选完全相同，不依赖 diff 前缀或短 SHA。
(
    idx=$(mktemp -d "$O/B01/neg-index.XXXXXXXX")
    trap 'rm -f "$idx/index"; rmdir "$idx"' EXIT
    export GIT_INDEX_FILE="$idx/index"
    git -C "$N" read-tree "$NHEAD"
    git -C "$N" apply --cached "$V3"
    test "$(git -C "$N" write-tree)" = "$(git -C "$T" rev-parse "$HEAD_SHA^{tree}")"
)
git -C "$N" diff --exit-code "$PARENT" "$NHEAD" -- "${files[@]}"
cp "$T/.config" "$N/.config"
export PATH="$HOME/agent-utility/local-scripts/host-budget:$PATH" ELDEN_SLOT_STRICT=1 JOBS=5
command -v build-slot || exit 1
KDIR="$N" BUILD_SLOT_OWNER="elden:$RUN-B01" flock -w 900 "$O/compile-1.lock" kernel/build/scripts/build-kernel.sh olddefconfig
cmp "$T/.config" "$N/.config"
kernel/build/scripts/check-abi-config.sh "$N/.config"
KDIR="$N" BUILD_SLOT_OWNER="elden:$RUN-B01" flock -w 900 "$O/compile-1.lock" kernel/build/scripts/build-kernel.sh Image
cmp "$T/.config" "$N/.config"
test -z "$(git -C "$N" status --porcelain)"
NEG="$N/arch/arm64/boot/Image"; test -s "$NEG"
printf 'NEG_HEAD=%s NEG_UTS=%s\n' "$NHEAD" "$(<"$N/include/config/kernel.release")"
sha256sum "$N/.config" "$NEG"
```

在 B01 身份单中保留 `NEG` 的相对仓根路径与 SHA、日志及配置读回。Q01 用同一 SLIM、相同 root 重叠布局检查 `Initramfs unpacking failed`，不能因为脚本 `expect-fail` 接受一般 panic/Oops 就判绿。对照仅用于隔离 v3 的整体三文件变化，不可拆掉单个 API 或另外关闭 BTI、ramoops、BOOT_CONFIG。
