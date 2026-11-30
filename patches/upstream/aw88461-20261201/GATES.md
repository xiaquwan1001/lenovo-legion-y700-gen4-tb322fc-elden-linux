# aw88461 上游化门禁账（2026-12-01）——**备料完成，未投递**

> 基线 = `build/elden-tree` 的 `v7.4-rc3`（`aebb72744764`）临时 worktree。
> 本系列只动 3 个上游文件，三者在 **rc3 / rc5 / mainline-master（7.4-rc5）逐字节相同**（blob hash 现查）：
>
> ```
> sound/soc/codecs/Kconfig                                  ba59dabeeccde59e3ed257db5f8f14c395b32b5c
> sound/soc/codecs/Makefile                                 3826f9e4fce8a219ac06ae2496fed83d5cd273ec
> Documentation/devicetree/bindings/sound/awinic,aw88395.yaml  b9abb10942badc81629e8446c3d932b27b30d747
> ```
>
> ⇒ 「在 rc3 上 2/2 干净」等价于「在 7.4-rc5 上 2/2 干净」（hunk 上下文不跨这几轮漂移）。

## 0. 数字结论

| 门 | 命令形状 | 结果 |
|---|---|---|
| G1 落树 | `git apply --check -v` + `git apply --index` ×2（顺序，v7.4-rc3 worktree） | **2/2 rc=0**（`logs/G1-apply.log`） |
| G1b 与本地树等价 | `git -C build/daily apply --check -R <patch>` ×2（**只 check，不动 build/daily 工作树**） | **2/2 rc=0** ⇒ 补丁内容与 `build/daily` 现有件逐字节一致（`aw88461.c` sha256 `ba583b08…3d05` 双向相同） |
| G2 checkpatch | `scripts/checkpatch.pl --strict --no-tree --no-signoff <patch>` | 0001 **1 ERROR / 1 WARNING**、0002 **1 ERROR / 2 WARNING**；**唯一 ERROR = `BAD_SIGN_OFF: Unrecognized email address: 'LLM'`**（AI 披露 trailer 的已知假阳性，见 §2） |
| G2b checkpatch 去假阳性 | 同上 + `--ignore BAD_SIGN_OFF` | **0 ERROR**（0001 `0 errors, 0 warnings`；0002 `0 errors, 1 warnings`，该 W = MAINTAINERS 提示，§3） |
| G3 单文件编译 | `make O=… -j8 W=1 M=sound/soc/codecs aw88461.o`（arm64 + `aarch64-linux-gnu-`） | **rc=0，0 warning**（`logs/G3b-single-object.log`） |
| G3b 整模块链路 | `make O=… -j8 W=1 KBUILD_MODPOST_WARN=1 M=sound/soc/codecs modules` | **rc=0，0 条 `warning:`**；产出 `snd-soc-aw88461.ko`，`modinfo` 段含 `alias=of:N*T*Cawinic,aw88461`（`logs/G3-build-W1.log`；modpost 的 `Module.symvers is missing` 是「只 `modules_prepare` 未编 vmlinux」的固有限制，与补丁无关） |
| G4 binding 自检 | `make O=… DT_SCHEMA_FILES=…/awinic,aw88395.yaml dt_binding_check` | **rc=0**（CHKDT/LINT/STYLE/DTEX/DTC 全过；dtschema 2026.9）（`logs/G4-dt-binding-check.log`） |
| G4b 消费者形状 | `dt-validate` 三份手写 DTS（`logs/consumer-*.dts`） | 真消费者形状（2 个 `amplifier@34/@37` + reset-gpios + firmware-name + audio-channel + sound-name-prefix）**0 诊断**；删 `firmware-name` → `'firmware-name' is a required property`；加 `awinic,sync-flag` → `False schema does not allow True`（`logs/G4b-dt-validate-consumer.log`）⇒ binding 新增约束**真生效** |
| G5 dtbs_check | — | **N/A**：本系列 **0 个 DTS 改动**。消费者在 `sm8750-lenovo-elden.dts`（M3-DTS 线，尚未进上游）⇒ 该 DTS 不应进本系列（见 README §5） |
| G6 邮件可解析 | `git mailinfo` ×2 | **2/2 rc=0**，Subject 原样（`logs/G6-mailinfo.log`） |

## 1. 编译细节（为什么是这个形状）

`build` 槽位：`build-slot take y700-elden:aw88461 --jobs 8`（id `214450-3454964-y700-elden_aw88461`），收工已 `drop`。

```sh
git -C build/elden-tree worktree add --detach /tmp/aw88461-prep/tree v7.4-rc3
cd /tmp/aw88461-prep/tree && git apply --index .../0001-*.patch .../0002-*.patch
export ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu-
make O=/tmp/aw88461-prep/build defconfig
./scripts/config --file /tmp/aw88461-prep/build/.config -d STACKPROTECTOR -d STACKPROTECTOR_PER_TASK \
                 -e STACKPROTECTOR_NONE -m SND_SOC_AW88461
make O=/tmp/aw88461-prep/build olddefconfig
make O=/tmp/aw88461-prep/build -j8 modules_prepare      # 必须先做，否则 arch/arm64/Makefile 的
                                                       # -mstack-protector-guard-offset= 展开为空（已知坑）
make O=/tmp/aw88461-prep/build -j8 W=1 M=sound/soc/codecs aw88461.o
make O=/tmp/aw88461-prep/build -j8 W=1 KBUILD_MODPOST_WARN=1 M=sound/soc/codecs modules
```

- **`M=` 的产物落在源码树目录**（`/tmp/aw88461-prep/tree/sound/soc/codecs/`），不在 `O=` 下 ——
  上一轮 `ls /tmp/.../build/sound/soc/codecs/*.ko` 找不到是路径错觉，不是编译失败；worktree 已随收工删除。
- `KBUILD_MODPOST_WARN=1` 只为跳过「无 vmlinux `Module.symvers`」的未解析符号报错；`CC [M] aw88461.o` 与
  final link 都在该 run 内 rc=0，`nm snd-soc-aw88461.ko` 有 `aw88461_probe/_event/_hw_params/_fade/_reset/_shutdown`。

## 2. checkpatch 的唯一 ERROR 是怎么来的（如实）

```
ERROR: Unrecognized email address: 'LLM'
#13: Assisted-by: LLM
WARNING: Non-standard signature: Assisted-by:
```

`Assisted-by: LLM` 是本项目对内核邮件列表的 AI 披露口径（`AGENTS.md` 2026-10-31 条 + 本任务指令），
而 stock checkpatch 把任何无邮箱的 `*-by:` 行判成 `BAD_SIGN_OFF`。**上游已合入件同样如此**：
`be5e7367bceb`（`power: supply: qcom_battmgr: Allow setting the USB input current limit`，Joonhoe Kim，
收进 `sre/linux-power-supply.git`）在 `Signed-off-by` 前就有一行裸 `Assisted-by: LLM`
（本仓留档：`../charger-icl-20261125/upstream-be5e7367bceb.patch:24`）。

⇒ **口径**：G2 记「0 真 ERROR / 1 条已知假阳性」，与既有先例（`aw86927` v4 的 `Unknown commit id` 两条）同处理。
若 user/维护者不接受这行裸 trailer，改法只有一个（不动代码）：把披露换成我们已投系列用的块状形式
（`coresight-moduletable-20261127/v2-*.patch` 里的 `*** AI-assistance disclosure ***` 段），
那样 stock checkpatch 就是 0/0；两个方案的取舍写在 README §4。

## 3. MAINTAINERS（WARNING 的来源）

```
$ ./scripts/get_maintainer.pl --no-git --no-roles -f sound/soc/codecs/aw88461.c
Liam Girdwood <lgirdwood@gmail.com>, Mark Brown <broonie@kernel.org>,
Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>,
linux-sound@vger.kernel.org, linux-kernel@vger.kernel.org

$ ./scripts/get_maintainer.pl --no-git --no-roles -f Documentation/devicetree/bindings/sound/awinic,aw88395.yaml
… 同上 + Rob Herring <robh@kernel.org>、Krzysztof Kozlowski <krzk+dt@kernel.org>、
Conor Dooley <conor+dt@kernel.org>、Weidong Wang <wangweidong.a@awinic.com> (in file)
```

**没有 AW88395/AW88461 家族的独立 MAINTAINERS 条目**（现有唯一 awinic 条目 = `AWINIC AW88399 HDA SIDE CODEC DRIVER`，
与本文件无关）⇒ checkpatch 的 `does MAINTAINERS need updating?` 是提示性 WARNING，**不改 MAINTAINERS**
（新增驱动不要求自建条目；要不要另立 Awinic Smart PA 条目由 Mark Brown 决定）。

## 4. 复跑命令（一条链）

```sh
cd /home/xuqianhui/y700-elden
P=patches/upstream/aw88461-20261201
git -C build/daily apply --check -R $PWD/$P/0001-*.patch   # 与本地树等价（不写 build/daily）
git -C build/daily apply --check -R $PWD/$P/0002-*.patch
git -C build/elden-tree worktree add --detach /tmp/aw88461-apply v7.4-rc3
cd /tmp/aw88461-apply && git apply --check -v /home/xuqianhui/y700-elden/$P/000[12]-*.patch
for f in /home/xuqianhui/y700-elden/$P/000[12]-*.patch; do
	./scripts/checkpatch.pl --strict --no-tree --no-signoff "$f"; done
make O=/tmp/aw88461-b ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- \
     DT_SCHEMA_FILES=Documentation/devicetree/bindings/sound/awinic,aw88395.yaml dt_binding_check
cd /home/xuqianhui/y700-elden && git -C build/elden-tree worktree remove --force /tmp/aw88461-apply
```

## 5. 本轮临时件（已清理）

| 路径 | 用途 | 状态 |
|---|---|---|
| `/tmp/aw88461-prep/tree` | v7.4-rc3 worktree（apply/compile/binding 门） | `git worktree remove --force` 已删 |
| `/tmp/aw88461-prep/build` | `O=` 构建目录 | 已 `rm -rf` |
| `/tmp/aw88461-prep/repo` | 生成 `format-patch` 的临时 git 仓（base = 7.4-rc5 三文件） | 已 `rm -rf` |
| build 槽位 `214450-3454964-y700-elden_aw88461` | -j8 | 已 `drop` |
| `build/daily` | **未写**：只用 `git apply --check -R` | 工作树状态不变 |
