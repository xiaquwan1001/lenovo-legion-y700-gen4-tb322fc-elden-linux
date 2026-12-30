说明：本目录 run-summary.txt 的 `candidate_unpack_or_panic=yes` 是旧版摘要正则的假阳性：
它把 `pstore_zone: registered pstore_blk as backend for kmsg(Oops)` 里的 `Oops` 当成了内核 Oops。
原始 `candidate-dmesg.txt` 中无 `Initramfs unpacking failed` / `broken padding` / `no cpio magic` /
`Kernel panic` / `Oops:`；且有 `Unpacking initramfs...`（0.076534）与 `Run /init as init process`（0.677808）。
device-test.sh 随后已把匹配收紧为 `Oops:`，后续 overlap/nonoverlap 两发输出 `candidate_unpack_or_panic=no`。
这里保留原始摘要文件不改写，以保留执行时真实输出。
