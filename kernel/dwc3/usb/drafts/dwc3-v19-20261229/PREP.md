# dwc3 v19 备料：干净 usb-testing 工作树与基线核对（2026-12-29，只读审计）

> **历史快照（已过时）**：本文件是备料阶段（基座核对/工具链探测）的只读记录，当时 v19 patch
> 尚未生成。当前状态、三枚 patch 内容、门禁读数与未决项以 `README.md` 为准（SCHEMA-CONTRACT /
> 0002-0003-work / dts-work 为各 lane 明细）。

- 状态（写于备料时，已过时）：~~未解（备料完成；v19 patch 未生成、未发信）~~ → 见 `README.md`
- 约束：仓库代码零改动；本文件只记录基座核对，不含 patch 内容。

## 1. 拉取 gregkh/usb usb-testing

```sh
git ls-remote https://git.kernel.org/pub/scm/linux/kernel/git/gregkh/usb.git refs/heads/usb-testing
# 190437dbf86ed6ae20b8d57d45f9c559c49abfe9	refs/heads/usb-testing   （与任务给出的 2026-12-29 实测一致）

git clone --depth 1 -b usb-testing https://git.kernel.org/pub/scm/linux/kernel/git/gregkh/usb.git /tmp/dwc3-v19-usb-testing
```

原始读数：

- HEAD = `190437dbf86ed6ae20b8d57d45f9c559c49abfe9`
- `git log -1 --format='%H %ci %s'` ⇒ `190437dbf86ed6ae20b8d57d45f9c559c49abfe9 2026-12-17 16:05:50 +0100 usb: misc: onboard_usb_dev: Add Xiaomi Elish keyboard MCU support`
- `Makefile` 顶部：`VERSION = 7 / PATCHLEVEL = 4 / SUBLEVEL = 0 / EXTRAVERSION = -rc7 / NAME = Baby Opossum Posse`
- 树大小 `du -sh /tmp/dwc3-v19-usb-testing` = 2.2G（shallow depth=1；`ed33571be` 不在本树内，无法做 `git rebase ed33571be`）
- 旧 v18 基线 sha 实取亦为：`ed33571be246833f63e637e6333cceede7be2ab3`（BASELINE.tsv 注释）

## 2. 四文件 blob 对比 v18 BASELINE.tsv

```sh
for f in MAINTAINERS drivers/usb/roles/Kconfig drivers/usb/roles/Makefile drivers/usb/roles/class.c; do
  echo "$f $(git -C /tmp/dwc3-v19-usb-testing rev-parse HEAD:$f)"; done
```

| 文件 | v18 BASELINE.tsv (ed33571be) | 新 HEAD 190437dbf | 是否一致 |
|---|---|---|---|
| MAINTAINERS | 3839407e89f7cdb4f5163ab7f342cda144ea4239 | 3839407e89f7cdb4f5163ab7f342cda144ea4239 | 一致 |
| drivers/usb/roles/Kconfig | f8b31aa67526b4bfc7a1ee220227f7f23b5ff859 | f8b31aa67526b4bfc7a1ee220227f7f23b5ff859 | 一致 |
| drivers/usb/roles/Makefile | 757a7d2797eb6a416d27a5d51ee481ddf37c9619 | 757a7d2797eb6a416d27a5d51ee481ddf37c9619 | 一致 |
| drivers/usb/roles/class.c | 31b30539eefbc9dd2c4d41dac15670d4bba49089 | 31b30539eefbc9dd2c4d41dac15670d4bba49089 | 一致 |

结论：从 ed33571be 到 190437dbf，四文件 blob 逐个完全未变（interval 内容等价于空 diff；因 shallow 克隆未取到 ed33571be 历史，用 blob sha 相等判定）。新 HEAD 的 `Documentation/devicetree/bindings/usb/` 中**不存在** `usb-dwc3.yaml`（dwc3 相关现存：`snps,dwc3.yaml`、`snps,dwc3-common.yaml`、`qcom,dwc3.yaml` 等，共 30 个 `*dwc3*` 文件）。

## 3. v18 三枚 patch apply --check（不 commit、不改树）

```sh
P=kernel/dwc3/usb/drafts/dwc3-v18-20261216
git -C /tmp/dwc3-v19-usb-testing apply --check $P/v18-0001-*.patch   # rc=0
git -C /tmp/dwc3-v19-usb-testing apply --check $P/v18-0002-*.patch   # rc=0
git -C /tmp/dwc3-v19-usb-testing apply --check $P/v18-0003-*.patch   # rc=1（仅 MAINTAINERS hunk）
# 串接整列（不改树、临时 index）：
GIT_INDEX_FILE=/tmp/v19.idx git -C /tmp/dwc3-v19-usb-testing read-tree HEAD
for n in 1 2 3; do GIT_INDEX_FILE=/tmp/v19.idx git -C /tmp/dwc3-v19-usb-testing apply --cached $P/v18-000$n-*.patch; done
# → 0001/0002/0003 全部 staged-ok；diff --cached --stat：6 files changed, 509 insertions(+)
```

- `v18-0003` 单独 `--check` 失败在 `MAINTAINERS:29157`：其 hunk 的 pre-image 是 0001 追加的 `USB HIGH SPEED CONNECTOR MULTIPLEXER` 条目（`index 5f6195165..20375df24`，`+F: drivers/usb/roles/usb-hs-mux.c`），属系列内依赖，非基线漂移。
- 顺序应用（0001→0002→0003，仅临时 index）全部干净；文件级：
  - 0001：`Documentation/devicetree/bindings/usb/usb-hs-mux.yaml`（新建 120 行）+ MAINTAINERS +6
  - 0002：`drivers/usb/roles/class.c` +45
  - 0003：MAINTAINERS +1、`drivers/usb/roles/Kconfig` +9、`drivers/usb/roles/Makefile` +1、`drivers/usb/roles/usb-hs-mux.c`（新建 327 行）
- `git apply --check` 对串接 0001..0003 整列（`cat` 合并为单文件）rc=0。
- 另证：`git apply --check` 单独 0001、0002 在干净 HEAD 上 rc=0。

## 4. 工具链与门禁可用性

| 项 | 探测命令 | 原始读数 |
|---|---|---|
| aarch64 gcc | `which aarch64-linux-gnu-gcc` / `--version` | `/usr/bin/aarch64-linux-gnu-gcc`，`Ubuntu 15.2.0-16ubuntu1 15.2.0` |
| dt-doc-validate | `which dt-doc-validate` / `--version` | `/home/xuqianhui/.local/bin/dt-doc-validate`（PATH 内，wrapper 调 `python3` + `dtschema.doc_validate`），`2026.9` |
| dt-validate | `which dt-validate` | `/home/xuqianhui/.local/bin/dt-validate`（wrapper 调 `dtschema.dtb_validate`） |
| dtschema | `python3 -c "import dtschema; ..."` | `2026.9`，`/home/xuqianhui/.local/lib/python3.14/site-packages/dtschema/__init__.py`（python3 = `/usr/bin/python3`，Python 3.14.4） |
| ~/venv-dtschema | `ls -ld ~/venv-dtschema` | **不存在**（dtschema 装在 `~/.local`，无需 venv） |
| dtc | `which dtc; dtc --version` | `/usr/bin/dtc`，`DTC 1.7.2`；内核树内 `scripts/dtc` 可现编 |
| yamllint/jsonschema | `python3 -c ...` | yaml 6.0.3、jsonschema 4.19.2；`yamllint`、`dt-check-style` 在 PATH |

### dt_binding_check 实跑

1) 任务给定命令（`DT_SCHEMA_FILES=usb/usb-dwc3.yaml`，该 yaml 在新树不存在）：

```sh
cd /tmp/dwc3-v19-usb-testing && make ARCH=arm64 dt_binding_check DT_SCHEMA_FILES=usb/usb-dwc3.yaml
```

- 耗时 34.2s；`make rc=0`；`SCHEMA Documentation/devicetree/bindings/processed-schema.json` 生成（29MB），`HOSTLD scripts/dtc/dtc` 编译通过，`CHKDT` 通过。
- 注：`DT_SCHEMA_FILES` 指向不存在文件时 `scripts/Makefile.dtbs:74` 用 `-l usb/usb-dwc3.yaml` 传给 dt checker，`LINT`（yamllint）报 `one of the arguments FILE_OR_DIR - is required`、`STYLE`（dt-check-style）报 `no input files`，但 make 仍 rc=0 ⇒ **不能凭 rc=0 判定绑定校验有效**。

2) 改用现存 usb yaml（`usb/snps,dwc3.yaml`）：

```sh
cd /tmp/dwc3-v19-usb-testing && make ARCH=arm64 dt_binding_check DT_SCHEMA_FILES=usb/snps,dwc3.yaml
#   CHKDT / LINT / STYLE 全部通过；DTEX usb/snps,dwc3.example.dts；DTC [C] usb/snps,dwc3.example.dtb
#   real 1.0s，make rc=0
```

3) 单文件快速验证：`~/.local/bin/dt-doc-validate Documentation/devicetree/bindings/usb/snps,dwc3.yaml` ⇒ rc=0，无输出（秒级）。

## 5. 旧残留树 /tmp/dwc3-v18-base-20261227

- 存在，1.9G；`.git` 为 104B gitdir 文件，指向 `/home/xuqianhui/y700-elden/device/wt/dwc3-v18-usb-testing/.git/worktrees/dwc3-v18-base-20261227`，该 worktree 已删（`git -C ... status` ⇒ `fatal: 不是 Git 仓库`）。`device/wt/` 下仅剩 `t84-rotation-suggest`。
- 作为无 git 源树可读（`-rw-rw-r--`，无写权限限制，可读全部源码）：`drivers/usb/dwc3/core.c` 等均在。
- 内容核对：四文件 blob 与 v18 BASELINE（= 新 HEAD）逐个一致（`git hash-object` 实测 MAINTAINERS `3839407e8`、Kconfig `f8b31aa67`、Makefile `757a7d279`、class.c `31b30539e`）；但 `drivers/usb/roles/usb-hs-mux.c`（8315B，untracked 残留）存在 ⇒ 是 ed33571be 基线 + 一个未跟踪的 v18 驱动文件，**不宜当干净基线做 preflight**（会污染 `--tree` 判定），仅可作只读参考/源码树。新树已替代其作为干净基线。

## 6. 给后续 lane 的建议

1. **可直接在新 HEAD 上 rebase/重打**：四文件 blob 与 v18 基线逐个相同（MAINTAINERS、roles/Kconfig、roles/Makefile、roles/class.c），v18 系列顺序应用干净（临时 index 验证 `6 files changed, 509 insertions(+)`，0003 的 MAINTAINERS 失败仅因依赖 0001 与 missing usb-dwc3.yaml 的误用无关）。
2. **不要用 `git rebase ed33571be` 路径**：shallow depth=1 树不含 ed33571be，建议 `git clone --depth 1 --branch usb-testing` 结果上直接基于 HEAD `190437dbf`/`fix-base`: 以 `190437dbf` 为 base-commit 生成 v19 系列（或另取完整历史树再 rebase）。基线可写作 `gregkh/usb usb-testing = 190437dbf`（四文件 blob 与 v18 的 ed33571be 完全一致，v18 的 pre-image 前缀可直接复用）。
3. **v19 绑定改动后必须重跑**：`make ARCH=arm64 dt_binding_check DT_SCHEMA_FILES=usb/usb-hs-mux.yaml`（v19 会新增 `usb-hs-mux.yaml`，校验时用该文件名，而非不存在的 `usb-dwc3.yaml`），并加 `dt-doc-validate` 单文件门禁；`make dt_binding_check` 的 `DT_SCHEMA_FILES` 指向不存在文件不会非零退出，需人工看 `LINT/STYLE` 输出或显式断言文件存在。
4. 工作树 `/tmp/dwc3-v19-usb-testing` 已因 `dt_binding_check` 产生未跟踪构建物（`processed-schema.json`、`scripts/dtc/` 等）；后续 lane 只做 `git apply --check`/生成 patch 不受影响；如要当 `--tree` 干净基线，应新 clone 或用 `git clean -fdx`（不在本次只读范围）。
5. v19 内容面（Rob 5 条 + sashiko 8 条）见 `kernel/dwc3/usb/drafts/dwc3-v18-review-robh-20261228/README.md`，本 PREP 仅覆盖基座干净性与工具链。
