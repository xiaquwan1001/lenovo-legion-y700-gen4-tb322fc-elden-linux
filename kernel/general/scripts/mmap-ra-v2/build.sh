#!/usr/bin/env bash
# Replay upstream diffs in disposable trees. The two bases are intentionally different.
set -euo pipefail
root=$(cd "$(dirname "$0")/../../../.." && pwd)
d=$(realpath "${1:?usage: build.sh empty-workdir [thread.mbox.gz]}")
[[ -d $d && -z $(ls -A "$d") ]] || { echo 'need empty workdir' >&2; exit 2; }
cover=20261109-bug-mm-mmap-readahead-descending-v2-0-abac52890a9c@linux.dev
if [[ $# == 1 ]]; then
    curl -fsSL --max-time 60 "https://lore.kernel.org/linux-fsdevel/$cover/t.mbox.gz" -o "$d/thread.gz"
else
    cp "$2" "$d/thread.gz"
fi
gzip -dc "$d/thread.gz" > "$d/thread.mbox"
python3 - "$d" "$cover" <<'PY'
import email, email.policy, mailbox, pathlib, sys

d = pathlib.Path(sys.argv[1])
mid = sys.argv[2]
letters = {m['Message-ID'].strip('<>'): m for m in mailbox.mbox(
    d/'thread.mbox', create=False,
    factory=lambda f: email.message_from_binary_file(f, policy=email.policy.default))}
for i in range(1, 4):
    text = letters[mid.replace('-0-', f'-{i}-')].get_body().get_content()
    (d/f'{i}.patch').write_text(text[text.index('diff --git '):].split('\n-- \n')[0])
text = letters['20261229153410.abb34894482769f02d9bcef5@linux-foundation.org'].get_body().get_content()
(d/'short.patch').write_text(text[text.index('--- a/include/linux/mm.h~'):].rsplit('\n_', 1)[0]+'\n')
PY
cd "$root"
(cd "$d" && sha256sum -c - <<'SUM'
e01d9cb97eeeb9a7d90516c350c5591c31bab6572858ecd146f29e0516a17294  1.patch
0d31c105c781d60c73866cc29225fc5c0727acc58781d35b7230bcf4f34a3e32  2.patch
7963879bb257ae71c87c2d306c2aab634109fbb748cdf0d4be821eb5275e3999  3.patch
7bc7132b1f7d34b46b91ccd466954f6c2c6677d8006ae45c316775d62d2c37ce  short.patch
SUM
)
export JOBS=${JOBS:-14} BUILD_SLOT_OWNER=y700-elden:mm-ra-review
build() {
    bash kernel/build/scripts/build-kernel.sh Image
    cp "$KDIR/arch/arm64/boot/Image" "$d/Image.$1"
}
pair() {
    local src=$1 rev=$2 name=$3 before=$4 after=$5 patch
    shift 5
    export KDIR=$d/$name
    git -C "$src" worktree add --quiet --detach "$KDIR" "$rev"
    cp kernel/build/patches/config-capbatch-20261127 "$KDIR/.config"
    "$KDIR/scripts/config" --file "$KDIR/.config" --set-str LOCALVERSION '-mmap-ra' -d LOCALVERSION_AUTO
    bash kernel/build/scripts/build-kernel.sh olddefconfig
    build "$before"
    cp "$KDIR/.config" "$d/config.$before"
    while (($#)); do
        patch=$d/$1.patch
        git -C "$KDIR" apply --check "$patch"
        git -C "$KDIR" apply "$patch"
        [[ $(git -C "$KDIR" hash-object mm/filemap.c) == "$2" ]]
        shift 2
    done
    if [[ $after == short ]]; then
        [[ $(git -C "$KDIR" hash-object include/linux/mm.h) == 3d8a329e056b8a40e24bd9d7b1d6a8ff560f0ef4 ]]
        [[ $(git -C "$KDIR" diff --name-only) == $'include/linux/mm.h\nmm/filemap.c' ]]
    else
        [[ $(git -C "$KDIR" diff --name-only) == mm/filemap.c ]]
    fi
    git -C "$KDIR" diff --check
    build "$after"
    cmp "$d/config.$before" "$KDIR/.config"
    if [[ $after == v2 ]]; then cp "$KDIR/scripts/gen_init_cpio" "$d/"; fi
    git -C "$KDIR" restore --worktree -- mm/filemap.c include/linux/mm.h
    git -C "$src" worktree remove "$KDIR"
}
pair "${RC2_TREE:-kernel/cache/build/elden-tree}" 7475ea8b58616b33c04afb976cf0fbaad9dd63fb kernel base v2 \
    1 c38f0e4cf61233b7c69b2ee7a2f21cc1e874f379 2 e445279cc561f3ae193c94d00defc972c962e975 \
    3 be587f8d0e8e6f7477a6bb0edef54e1216d8e8c5
pair "${DEC_TREE:-kernel/cache/src/mail-schedule-linux}" 8e6c3adc3a617e5bc13163945af4cbece30ee0f3 current current short \
    short 042e64a10be81aede82c7b22387f578198f5b1c4
(cd "$d" && sha256sum config.* Image.*)
