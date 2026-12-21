# v4 门禁日志（2026-12-02 13:0x CST）——怎么复跑

构建树 = `/tmp/nvt-v4`（`git -C ~/elden-cache/src/geekidos-linux worktree add --detach /tmp/nvt-v4 fe6ff8d5d675c`，
`git am` 原 7 枚 → 改 0005 两处 → `format-patch --no-signature --subject-prefix="PATCH v4"`；用后 `worktree remove --force`）。
`O=` 构建目录 = `/tmp/v4gate`（不污染 worktree）。

| 文件 | 复跑命令 |
|---|---|
| `v4gate-prep.log` / `v4gate-prepare.log` | `make O=/tmp/v4gate ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- defconfig` + `scripts/config --module TOUCHSCREEN_NOVATEK_NVT_TS{,_SPI}` + `olddefconfig` + `make … modules_prepare` |
| `v4gate-modules.log` | `make O=/tmp/v4gate ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- -j8 W=1 KBUILD_MODPOST_WARN=1 M=drivers/input/touchscreen`（rc=0，0 warning） |
| `v4gate-dtbcheck.log` | `make O=/tmp/v4gate ARCH=arm64 … dt_binding_check DT_SCHEMA_FILES=Documentation/devicetree/bindings/input/touchscreen/novatek,nvt-ts.yaml`（rc=0） |
| `v4-preflight.log` | `bash scripts/send-preflight.sh --name nt36536-ts-20261201 --series patches/upstream/nt36536-ts-20261201`（**必须用相对路径**：脚本内部拼 `$REPO/$p`，绝对路径会假红 G1） |
| `v4-send-dryrun.log` | `bash patches/upstream/nt36536-ts-20261201/SEND.sh`（门 0 绿；门 1 按设计拒发 = v3 批准已 stale） |
| `brc-full.log` | `python3 scripts/bot-review-check.py --series-dir patches/upstream --done-ledger versions/bot-review-handled.tsv`（rc=3：未处理 High 0 / Medium 0） |
