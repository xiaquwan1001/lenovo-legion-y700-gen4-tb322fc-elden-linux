## #813 binding/驱动 claim 只许对 pristine 上游树取证；本地 payload 的 binding + 本地驱动 = 循环自证

**现象（2026-12-01，两封 maintainer 拒信为代价证据）**：T82 三枚 binding 补丁（`patches/upstream/board-dts-conformance-20261201/`，2026-12-02 投）里两枚被拒：

- **0002 `spmi-flash-led`（Luca Weiss 拒，`<DN9ES9WQ5M0A.14IHQ8U8RREL9@fairphone.com>`）**：
  原话 = "All of these three claims are completely bogus. Either your LLM is very badly hallucinating or you run this on a completely different source tree."
  现查 pristine `v7.3.6`：`drivers/leds/flash/leds-qcom-flash.c` 对 `power-supplies|battery-current|battery-voltage` **零命中**；
  三个属性全部来自**我们自己的本地 payload**（`patches/replay-20261229/0001-elden-payload-v2-*.patch`：binding +421/436/440 行，驱动 +11696 起 `qcom_flash_get_battery()`）。
  commit message 里的驱动行号（248/256）也是本地树的 ⇒ 补丁正文三条事实性论断全错，已 withdraw（回信 MID `<20261201130828.3644649-1-xiaqinghuan@mail.ustc.edu.cn>`）。
- **0001 `pcie vdda-supply`（Konrad Dybcio 拒，`<b03f2c03-821e-428c-9ea7-8556c62dc9e5@oss.qualcomm.com>`）**：
  原话 = "Sorry, this is slop. If you want this to be ultra-correct, you can restrict the requested regulator lists per platform in the driver, but that brings no practical benefit"。
  这条claim本身为真（上游 `pcie-qcom.c:618` 确实 `devm_regulator_get(dev, "vdda")`），被拒的是**做法**（往 binding 补一条上游无人使用的属性）；已认收（回信 MID `<20261201130829.3644770-1-xiaqinghuan@mail.ustc.edu.cn>`）。
- 对照：0003 `sm8250 widgets` **未被拒且 claim 成立**（pristine `sound/soc/qcom/common.c:198` 确实读 `"widgets"`），暂无回复、不动。

**成因**：写上游 commit message / 回 review 时，论断是在**日常线树**（upstream tip + payload 重放）里 grep 出来的——本地 payload 自己加的 binding 和自己改的驱动互相引用，看起来"驱动确实读这个属性"，实为**循环自证**。

**判据（下次照做）**

- 任何「驱动读什么 / binding 有无 / 上游有无板子用」的论断，**必须**对 pristine 上游树取证：
  `git -C /tmp/upv grep -n <关键词> <路径>`（worktree = `git -C ~/elden-cache/src/geekidos-linux worktree add --detach /tmp/upv v7.3.6`）；
  日常线树里的 grep 结果**只能**用来描述本地行为，**不得**写成上游事实。
- 「driver reads X」的行号引用也要对 pristine 核对；本地树行号写进上游补丁 = 直接被抓。
- 投 binding 补丁前自问三问：① pristine 驱动真的读该属性吗（逐字 grep）？② pristine binding 真的没有吗？③ 上游 in-tree DTS 真的有人用吗？三问全真才投。
- 边界：0001 那类「驱动确实读但 binding 没写」的缺口，**先看上游是否有人在做**；没有人用（无 in-tree 消费者）就默认不动 binding——维护者口径 = "brings no practical benefit"。

**同族**：#724（查缺口必须查维护者树）、T82 台账 `archive/20261219-reports-old/t82-dt-conformance-ledger-20261201.md`、拒信处置 `archive/20261219-reports-old/reject-handling-20261201.md`。
