# Stevia：撤屏期间失名与连续撤屏（隔离宿主，2027-01-01）

**10/10 命中目标时序。候选 7/7 退出 0、断言 0，撤屏并失名后重新得名的 4/4 次点击均转发 `v`；但 3/7 出现 Phoc 布局事务超时，不能判全过。** 原版 3 轮中健康对照退出 0，另 2 轮分别在失名和 stop 断言。关至零输出的 3 轮均未能重新插入，真正热插拔未证实。未上机、未部署。

[逐样本 TSV](artifacts/stevia-replug-20270101/runs.tsv) · [带原行号的协议及控制摘录](artifacts/stevia-replug-20270101/events.txt) · [工具链和 SHA256](artifacts/stevia-replug-20270101/inputs.txt) · [复跑入口](../scripts/stevia-353/run-replug.sh) · [私有夹具差异与刺激](../scripts/stevia-353/replug.py) · [检查器](../scripts/stevia-353/check-replug.py)

## 首个不可测点：被关闭的 head 不能用 `--on` 找回

[原夹具](../scripts/stevia-353/run.py)在启动内层 Phoc 时设 `WLR_WL_OUTPUTS=2`；关闭的是外层的 wlroots 窗口，不是对现存 head 做 `--off`。先跑 `fix-burst-1`：客户端 registry #27 把 global 54/55 绑定到 #42/#44（WL-1/2），O1308、O1329 先后收到 `global_remove(54/55)`。内层 `wlr-randr` 列表为空；`wlr-randr --output WL-2 --on` 返回 **1，`unknown output WL-2`**，再等 2 s 列表仍空，没有新的 `wl_output` global。`base-burst-1`、`fix-mapped-1` 相同。该入口只能配置仍存在的 head；未重启合成器、未用预留或禁用的屏假代重插。以下输入均发生在**未被撤走的 WL-2**，不验证零输出后 `notify::outputs` 恢复。

## 相对旧 8 轮的增量

沿用[前次候选与夹具](stevia-input-surface-20270101.md)，仅 A（0.59.0 `cd4d168b`，无 queue_draw），两份源码分别为原版和仅应用[候选](../patches/stevia-input-surface-20270101/input-surface.patch)，`pos-app.c` SHA256 前缀 `e4719e0b` / `e23f6d34`。旧附测是撤第一屏后等 4 s 才失名且保持至退出，或零输出才失名再得名。本次先让 helper 连接私有总线、等待文件信号再 `RequestName`；按**客户端事件**触发，不把 helper 获名时刻当作 OSK 处理失名时刻。双撤不启 helper。每次从 WL-1 已 enter、稳定 4 s 开始。`rc` 为运行器/OSK；未发点击的样本不算输入成功。

|样本|实际交错（IM 按请求顺序）|rc|`v` 转发|Phoc 超时|
|---|---|---|---:|---:|
|base-healthy-1|不撤屏，失名释放 47，得名重取 46 并激活，仍在 WL-1|0/0|—|0|
|fix-healthy-1|同上|0/0|—|0|
|base-burst-1|首个 closed 后、weak 前发第二次关闭；两次移除间隔 62.028 ms，仅 47，stop 断言|1/−6|—|0|
|fix-burst-1|同一触发，58.071 ms，仅 47，两个 global 移除但仅一个角色 closed|0/0|—|0|
|fix-mapped-1|47→59，第二面进入 WL-2 后约 9 ms 收第二个 closed，两次移除间隔 670.684 ms，两次 weak、destroy|0/0|—|1|
|base-closed-1|closed 后、weak 前请求抢名；47.destroy 后处理失名即断言，无 stop|1/−6|—|0|
|fix-closed-1|同一触发，47.destroy→失名→跳过创建→重新得名→46 激活|0/0|1|0|
|fix-closed-2|同上|0/0|1|0|
|fix-newim-1|47→58 后请求抢名，第二代失名销毁，得名后 57 激活|0/0|1|1|
|fix-newim-2|47→53 后请求抢名，第二代失名销毁，得名后 55 激活|0/0|1|1|

- `closed`：例 `fix-closed-1` O1316 closed，O1322 后触发，O1323 weak，O1325 destroy，O1329 失名，O1330 `Don't have DBus name yet`，O1345 才复得名。原版 O1082 失名后在 `dispose_input_surface` 断言 `POS_IS_INPUT_SURFACE`；原版 burst 是 O1194 捕获 SIGTERM 后同一断言。每次断言打印两行，只算一次。
- `newim`：例第 1 轮 O1257 第 2 次 `get_input_method` 后、O1274 请求角色前发抢名请求。OSK 到 O1304 才处理失名，O1313 销毁 IM，**不是**在 `get` 之前失名。Phoc 发出第二代 `activate`（P1636），客户端未见该代 `activate` 或 enter。两轮均在重新得名后才请求第三代。原版不重建，不能以第 2 次 get 或 enter 为触发，未伪造对应负控。
- 重取前均在两端核对旧 IM destroy；按角色创建区间判 enter，不按可复用 ID 去重。4 次恢复先等末代 activate，再旋转 WL-2 到 90°，按 `input`/`input-done` 分端字节窗核对按钮按下/释放、末代 `commit_string("v")`、IM `commit` 和 Phoc 转发至 `zwp_text_input_v3` 各一次。例 `fix-newim-1` O1982–1983、P2648–2650。非终端实际落字或观感证明。

## 3 次计时失败：ack 后、同面 commit 前销毁

- `fix-newim-1/2`：第二代角色 #62 的 `configure(29)` 已有 raw ack，随后立即 destroy；P1652–1661 / P1481–1490 完整区间内对应 `wl_surface#60/#56` 的 `commit()` 为 **0**。第三代复用 ID，Phoc 报 `adding 2th pending configure`，serial 39、42 均有 `layer-surface ack'ed serial`，仍余 1 项；P2219 / P2229 报 `Timeout (3000ms) expired with 1 configures pending`。超时早于旋转的 `configure(44, 1216, 242)` 和成功点击。
- `fix-mapped-1`：第二代 serial 29 有 current 确认，32 只有 raw ack。P1704–1724 间撤 WL-2、closed 至 `wl_surface#53.destroy()`，同面 commit 为 **0**；P1876 超时，早于 stop。三次都未见对应末 serial 的 current 确认。参见[服务端判据](stevia-353-server-20261229.md)：协议 ack 不等于 commit 生效。记录的是事务级相关性，不能仅凭协议归因到某处计数器或证明候选引入新的 Phoc 缺陷。**销毁时未完成的布局事务仍未解。**
- 两层 Phoc 断言均 0；OSK 端 `unavailable` 0。候选 Phoc 在 stop 前 0，清理窗 5 次；原版健康对照清理窗 1 次，原版 closed 断言后无 stop 边界、服务端另见 1 次。最终退出时客户端记录发出 destroy 不保证服务端收到了最后一包，尤其原版 closed 的 #47。另有动画未按时完成警告原版 4 行、候选 12 行。辅助进程由夹具结束（Phoc/parent/helper −15，foot 230）。

## 复跑与判据

仓根、有原只读缓存和 `/opt/elden/arm64-sid` 的宿主运行：

```bash
bash phosh/stevia/scripts/stevia-353/run-replug.sh
```

入口按实跑顺序合并分批命令，打印散列、表及摘录。私有临时副本离线 Meson/Ninja 交叉编译，`run.py` 原件不改；每轮独立 HOME、XDG、会话总线，无效系统总线地址，嵌套 Phoc/headless + pixman、QEMU 用户态、force-show、foot、虚拟指针，禁 core，串行 10 轮，结束删除临时目录。未额外重跑第二批。检查器本次 **rc=1**：`exit` 2 行、`timeout` 3 行；不是 10 轮无异常。`hit=1` 仅表明时序命中，`timing` 行不得计入。双撤按同一 registry 的移除时差筛选（burst <250 ms、mapped <2 s）并检查触发边界；失名按请求标记和实际 `Has DBus name` 的先后筛选。竞态复跑可能错窗。

同一批原始日志回放两次，TSV 和摘录分别逐字节一致；另在 `fix-closed-1` 临时日志副本中分别去掉 `request` 标记、把服务端提交字符换成 `x`，各触发 `timing`（hit=0）、`input`，不计入采样。复跑脚本做 `bash -n` 和路径检查；本次实际分批执行其中的构建和采样命令，未为测试封装增加轮数。

摘录 `O/P/C` 是 OSK/内层 Phoc/控制日志原行号，`|` 后为该位置的动作标记；去掉进程号并替换临时路径。`order`：`+/-` 得名/失名，N 创建、G 请求 IM、R 请求层角色、A 客户端激活、C closed、W weak、D IM destroy、T 捕获退出信号、! 断言行。`ack_commits` 是超时样本第二代末 serial 与从 ack 至销毁的同面 commit 数。未验证其他合成器、自动显隐、真机或实体热插拔。
