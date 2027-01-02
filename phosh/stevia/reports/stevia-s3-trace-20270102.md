# Stevia S3：撤屏时 Phoc 的逐层事务账（2027-01-02）

**6 个文件正反套补丁一致；12/12 个合成流分类符合预期，58/58 个缺损或矛盾流被拒。插桩 Phoc 实跑 0 轮（newim 0、mapped 0）。** [S2 的 3 次余一](stevia-pending-20270101.md#三个连续窗与七个对照)是否属于第二代仍未证实。这里验证的是观测点的补丁基线和分析器的区分能力，不是 Phoc 行为或修复；未上机、未部署。[原卡 t-20270102-f125bd](../../../device/reports/experiments-review-20261224.md#其他实物与现场条件9-张)仍需隔离复现与实体热插拔。

[Phoc 跟踪补丁](../patches/stevia-s3-trace-20270102/phoc-v0.59.0.patch) · [账本分析器](../scripts/stevia-353/check-s3.py) · [独立合成流及反例](../scripts/stevia-353/test-s3.py) · [S1 触发器](../scripts/stevia-353/replug.py) · [原始时序与限制](stevia-replug-20270101.md)

## 版本和本轮实测边界

- 本地只读 Git 对象 `v0.59.0^{commit}` = `caebbe49fc18ae34af73e8517ced4313000ab65c`，`src` 树 `57d0994a3a31c8c29e4fa703e7e74167e72ac408`。不是 !838；与 `51808950` 比较时 `server.c` 已有差异，不外推适用性。补丁 SHA256 `201faff4400b1c7fa2dbe748d52475a3e776e240ac0aba2d636f9d24198dcb04`。在全新导出件做 `git apply --check`、正套与编辑副本逐文件比对、反套与初始导出逐文件比对均为 0；正套后再套被拒。
- 首个实跑缺口：缓存包元数据 `phoc 0.59.0-1 arm64`，夹具的 `root/usr/bin/phoc` 与 [S1 SHA256](artifacts/stevia-replug-20270101/inputs.txt#L13) 完全相同，但它以及基线缓存的两份 Phoc 均无 `S3TRACE`。发行件不能提供逐层账。按[构建约束](../../../AGENTS.md)重建 Phoc 需要特权入口，本轮仅限无特权离线，未调用构建、未启动夹具、未复算稀疏摘录。未核 Debian 源包差异，C 编译、链接、回调顺序与插桩对竞态的影响均未证实。
- 排查首个路径负结果为 `kernel/cache/*phoc*` 无匹配，改查 `kernel/cache/build` 和 S2 指向的本地 Git 对象。首次拼接生成补丁的工具脚本因转义报 `SyntaxError`，未写文件；改用直接函数后重新生成并核对。一次查 API 的正则丢转义报 `unclosed group`，改按函数名字面重查。首次文档校验也因转义取到元组而报 `AttributeError`；改用原始字符串后 18 个相对链接文件均存在，行锚范围及正文、脚本行尾检查通过。两段复跑命令逐段核过：第一段末条按预期返回 1，第二段返回 0。

## 观测与判读

每个进程一份完整 `S3TRACE 序号 单调微秒 事件 数字…`。只分析内层，不能把外层或多轮拼在一起。新增日志不写输入文本、指针、进程号或任意 namespace；原夹具的其他日志勿外传。

1. [连接与层实例](../patches/stevia-s3-trace-20270102/phoc-v0.59.0.patch#L17-L102)：`wl_client` 的销毁监听器持有连接序号 C；`im/im-end` 对应同连接的请求和销毁，G 是该连接第几次请求，不是事务号。`role` 记录请求时的角色 ID 和是否 `osk`，`new` 将它绑定到新 L、主面 ID 与 PhocOutput 序号 O。每个 OSK 代要求唯一角色；其余层 G0 也入账。销毁释放在线 ID 映射，但不从等待集合中删除 L。O0 表示已置空，不是 WL-1/2 编号。裸 ID 跨连接或跨代复用不能合并。
2. [每层回调](../patches/stevia-s3-trace-20270102/phoc-v0.59.0.patch#L103-L180)：`send` 给出 mapped、旧 pending、current、新 serial，已有 pending 时换号不增账。`ack` 只看协议请求，`wire` 是同连接主面提交，`commit` 在 Phoc 回调入口、无输出早退之前；`match` 在可能重排后，才有 `notify` 和 `clear`。`detach` 位于 output 置空后，另记 map/unmap/destroy。销毁取内部回调，不拿协议 destroy 代替。
3. [全局事务](../patches/stevia-s3-trace-20270102/phoc-v0.59.0.patch#L221-L312)：把 L 显式传入原来仅有的两处加减调用。0→1 分配 T；记录 T、L、前后计数和 GLib timer ID。`arm`、`cancel`、`timeout`、`abort` 分开；`arm_us` 是安排至超时的时间差，不是末 configure 至告警。超时前冻结等待集合，abort 只清总数，不替面清 serial。`final=aborted` 不是退账。
4. [分析器](../scripts/stevia-353/check-s3.py#L44)按每次变更核对集合大小、序号、计时器与当前层；只接受同层有效 current 的通知。跨事务迟到、拒绝通知、缺行、计数错误、未闭合、无法匹配代次等返回非零，不硬分余项。多个 G2 要用 `--connection N`。限单进程短样本、同连接串行 IM、无 serial 回绕；不能从无尾标的日志排除末尾整段被截，另核采集窗与 stop。退出 0 只表示输入账本自洽，**不等于未超时**。

## 合成对照（不是协议实录）

[样本定义](../scripts/stevia-353/test-s3.py#L82)只构造计数所需事件，G1 是简化前置。时间、ID 和 serial 均为测试值。`#` 指合成序号。

|样本|G2 add/notify|关键观测与判别|
|---|---:|---|
|newim|1/0|#17 L2 带 29 销毁，未 map；G3 复用 62/60，#30 L3 自己 2→1；#32 仅 L2:29:dead，`owner=G2`|
|mapped|2/1|29 已清；32 发送时 mapped=1，#28–30 detach、unmap、destroy 时 O0，#32 仍余 L2:32|
|other|1/1|另一连接 C2 同时使用 62/60。#26 L2 2→1，#30 余 C2/G0/L3:31:live，`owner=other`；同为余一，反驳 G2 残留|
|paid / mapped-paid|1/1、2/2|末 ack 后一次 wire，命中 current，撤屏前清账、取消计时器，无超时|
|no-current / during-commit|1/0|有提交却未达到 current，或回调内 29 被 33 取代，分别为 `wire-not-paid`、`unmatched`，都不是有效退账对照|
|replace / newer / neither / both / live|—|覆盖替换不增账、旧 ack 不能认新号、从未入账、余二、超时在销毁前|

另有 [58 个拒绝例](../scripts/stevia-353/test-s3.py#L121)，包括连续序号下错连接提交、借代 ack、漏有效 match、错 timer、跨事务迟到，以及逐行删去 newim 的非末行。额外从 mapped 管道删 #30，得到 `S3 inconclusive: sequence/time gap`。

## 离线复跑

仓根 Bash，Python 标准库。第一段不需要 Phoc；末条故意非零。

```bash
s=phosh/stevia/scripts/stevia-353
python3 -B "$s/test-s3.py"  # synthetic=12 rejected=58
for m in newim mapped other paid mapped-paid no-current during-commit; do
  python3 -B "$s/test-s3.py" --emit "$m" | python3 -B "$s/check-s3.py" -
done
python3 -B "$s/test-s3.py" --emit mapped | awk 'NR!=30' | python3 -B "$s/check-s3.py" -
```

第二段把 `PHOC_SRC` 指向含该 tag 的本地只读对象库所在源码目录；只改独占导出副本。

```bash
(
  set -euo pipefail
  p=$PWD/phosh/stevia/patches/stevia-s3-trace-20270102/phoc-v0.59.0.patch
  rev=$(git -C "${PHOC_SRC:?}" rev-parse 'v0.59.0^{commit}')
  test "$rev" = caebbe49fc18ae34af73e8517ced4313000ab65c
  d=$(mktemp -d "$PWD/device/out/stevia-s3.XXXXXXXX")
  trap 'rm -rf -- "$d"' EXIT
  git -C "$PHOC_SRC" archive "$rev" src | tar -x -C "$d"
  cd "$d"; export GIT_CEILING_DIRECTORIES="$(dirname "$PWD")"
  cp -a src before
  git apply --no-index --check --whitespace=error-all "$p"
  git apply --no-index --whitespace=error-all "$p"
  git apply --no-index -R --check "$p"
  git apply --no-index -R "$p"
  diff -qr before src
)
```

## 下一次怎样否证

有经批准、核对过包源码的插桩件后，在[私有夹具](../scripts/stevia-353/run.py#L126-L152)副本仅替换 inner 的 Phoc，保持 outer、Stevia A 加[同一候选](../patches/stevia-input-surface-20270101/input-surface.patch)和刺激不变。先按 [S1 窗口](../scripts/stevia-353/check-replug.py)独立核 newim 失名与 mapped 第二次撤屏，再将每轮完整内层文件交给 `python3 -B "$s/check-s3.py" "$run/phoc.log"`。须同时看到末号相同、ack 后无主面提交、内部 destroy 先于 timeout、同 T 唯一等待项为 G2，才支持该次残留。若已退账或别层余一则否证。

配对轮只在末 ack 后、销毁前补一次 state-only 提交（mapped 在撤屏前），另从客户端确认没有新 buffer；要求同号 current、有效减账、无更新 configure。`one-commit-paid` 只证服务器侧一次提交和退账，不能证明 state-only 或刺激命中。若输出先消失、未命中 current 或重发换号，不能算反例。此配对与实际焦点、输入恢复、实体重插均未证实。

## 派前核对 Debian 源包

**目标二进制 1/1，匹配源包 0 份，未编译。** `t-20270102-980a20` 的首个检查点要求同版包源码。只读核对本地 `kernel/cache/build/stevia-353-20261229`：

- `deb/phoc_0.59.0-1_arm64.deb` 与[原包摘要](artifacts/stevia-353-host-20261229/debs.sha256#L5)相符。直接从 deb 取出的 ELF 与夹具逐字相等，均为 [0f2b6bd8…c882](artifacts/stevia-replug-20270101/inputs.txt#L13)，无 `S3TRACE`。
- 包内 `changelog.Debian.gz` 首行是 `0.59.0-1 unstable`，上游标签的 `debian/changelog` 是 `0.59.0 experimental`。本地构建缓存的两份 .dsc 是 `0.58.0-1` 和 `0.59~rc1-1`；arm64 sid 构建根的 `build-phoc-src0591/debian/changelog` 也是后者，不能按目录名认版。未见可核的目标 .dsc、原始包与 Debian 差异包；不能从变更日志推断 src 相同或不同。
- 构建根有 Meson 1.12.1-2、Ninja 1.13.2-1+b1、libwlroots-0.20-dev 0.20.2-1 和 libgmobile-dev 0.7.5-1；封装存在不证明权限和依赖已满足。按卡在同源门停止，未请求特权、未下载、未调用构建或夹具。备齐可验证的同版输入后先核打包补丁、构建选项及六文件差异，再审[构建入口](../../../AGENTS.md)；不换发行件。`t-20270102-f125bd` 插桩 newim、mapped 各 0/1，实体 0 窗。
