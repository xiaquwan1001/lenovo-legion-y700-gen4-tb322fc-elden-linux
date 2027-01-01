# 生产根 Phosh 包与在役 OSK 只读复核（2027-01-01）

**41 项中 29 项在机，9 项未装但有候选，3 项本地索引无条目。P1 在机 11/14，P2 九项在机 3/9。两套 OSK 都装了，但两次采样均只有 1 个 Stevia、0 个 Squeekboard。** 运行件与 `/usr/bin` 同一文件，却与包清单不符；Stevia 的 divert、hold 均为 0，升级覆盖风险**未解**。本次安装、卸载、升级、部署、调屏、重启均为 0。

[逐包 dpkg 与 apt 对照（41 项 + 9 项栈和参照）](artifacts/phosh-packages-device-20270101/policy.tsv) · [真机窗口、摘要和候选元数据摘录](artifacts/phosh-packages-device-20270101/window.tsv) · [原路线 §1.2–1.3](route-plan-20261220-phosh-mobian.md#L43-L93)

## 只读窗口

- 父会话 13:04:32–45 UTC 用 [B01 身份表](../../../kernel/build/reports/artifacts/daily-elden-20261231T090126Z/B01/identity.tsv) 的 IMAGE、SLIM 核摘要并跑 [QEMU 全链对照](../../../device/scripts/qemu-full-chain-smoke.sh)，J1–J4 为 4/4。它不证明与生产同核，不能判用户态、外设，需上机。
- 13:16:27–32 UTC，单次 `dev-lease run elden:p10-c82e54 -s y700 --mode exclusive --ttl 10m --wait 6 -- …`，前台持锁，返回 0。`y700`、`elden`、SSH 目标别名和租约目标相同；核对独占记录、`DEVICE_LOCK_HELD=1`、fd 9 与仓库 `device_lock_path` 同文件。首个设备操作 [device-ctl](../../../device/scripts/device-ctl) `who` 返回 0：设备别名 `elden`，Linux，host `elden`，active `_b`。其后仅用 `device-ctl ssh` 固定只读查询，未传脚本。
- [前读](artifacts/phosh-packages-device-20270101/window.tsv#L2-L18) / [后读及释放](artifacts/phosh-packages-device-20270101/window.tsv#L99-L107)：13:16:29 / 13:16:32 UTC，DT `lenovo,elden` + `qcom,sm8750`，根块设备保持同一（名称省略），UTS `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`，两端 boot ID 相同（SHA-256 前 16 位 `e59172e4d695baaf`），DSI-1 `dpms=Off`、背光 `bl_power=4`。根和 UTS 与 [D00](../../../kernel/build/reports/artifacts/daily-elden-20261231T090126Z/D00/window-baseline.tsv) 相同，**不是 D00 当次 boot**。退出后 21:16:32 +08:00 `dev-lease status -s y700 --json`：`leased=0 free=1 leases=[] queue=[]`。

## 哪些包值得补

设备为 Debian GNU/Linux forky/sid **arm64**；本地 InRelease 日期为 sid 12-22、forky 12-17 和 12-07，均为 2026 年。宿主 13:14:41–42 UTC 只读对照为 Ubuntu 26.04.1 LTS resolute **amd64**，路线 41 项在宿主装 9 项、有候选 33 项。两边独立查本机架构，不拿宿主版本补设备空白。例如 `phosh-session-services` 宿主无条目、设备有，`slurp` 两边版本也不同。

两端同一组 50 个确切包名，`LC_ALL=C`，分别用 `dpkg-query -W -f='${Package}\t${Architecture}\t${db:Status-Abbrev}\t${Version}\n'` 和 `apt-cache -o Dir::Cache::pkgcache= -o Dir::Cache::srcpkgcache= policy`，设备另以相同禁缓存选项 `--no-all-versions show` 摘取部分候选字段。没有 update、下载、改源或试装。TSV 的 `ii` 为在机，`un` 为有记录但未装，dpkg `NA` 为查无包名；`-` 为无值。候选列 `NA` 为 policy 未返回该包段，`(none)` 为明确无候选。`index_pin` 记候选所在本机架构索引的发行套件/组件和优先级，非安装来源证明；`arch` 记实装包架构（含 `all`）。有候选不等于当前可下载、依赖可闭合；无条目不能断言上游不存在。

**首个非零返回**：[设备 dpkg-query](artifacts/phosh-packages-device-20270101/window.tsv#L23-L37) 首条 `no packages found matching phosh-session-services`，批量 rc=1；37 个 `ii`、3 个 `un`、10 个缺名凑齐 50。宿主同类 rc=1（9、4、37）。两端 policy 均 rc=0，设备 47 项有版本，宿主 40 项有版本。没有租约、身份、权限或超时错误。仅在宿主整理时有一次输出脚本引号错误，未调用设备，直接从留存文本重新取表。

| 路线分组 | 在机 / 有候选 / 总数 | 取舍 |
|---|---:|---|
| [P1](artifacts/phosh-packages-device-20270101/policy.tsv#L2-L15) | 11 / 13 / 14 | 缺 `slurp`、`phosh-session-services`、`phosh-first-boot`，见下。其余含主题、插件、引导、字体、GTK3 事件音、托盘、协议 XML 和第二套 OSK 都不重装。 |
| [P2 九项](artifacts/phosh-packages-device-20270101/policy.tsv#L16-L24) | 3 / 8 / 9 | `fonts-noto-cjk-extra`、`gstreamer1.0-plugins-bad`、`inxi` 在机。音量高级控制 `pavucontrol`、密钥管理界面 `seahorse`、录屏 `wf-recorder` 按明确用途单选，不随桌面补齐。 |
| [可选应用及组件](artifacts/phosh-packages-device-20270101/policy.tsv#L25-L35) | 10 / 10 / 11 | 唯缺 `libproxy1-plugin-networkmanager`，无条目。`phosh-full 57.1` 的 Depends 写的是 `libproxy1v5`，不按旧插件名称追装，也不据此断言代理功能可用。`livi` 的描述是移动视频播放器，不是通话组件。 |
| [视频驱动](artifacts/phosh-packages-device-20270101/policy.tsv#L36-L37) | 0 / 2 / 2 | `mesa-va-drivers`、`mesa-vdpau-drivers` 都有 `26.3.2-2`，未验证实际解码后端和使用者；有 ARM 包不代表硬件加速生效，不补。 |
| [Mobian 四项和 common](artifacts/phosh-packages-device-20270101/policy.tsv#L38-L42) | 5 / 5 / 5 | 与旧路线预设不同，`mobian-base`、`mobian-phosh-base`、两种 `mobian-tweaks-*` 及 Debian `mobile-tweaks-common` 均在机。不要以旧清单为由再引入或反向删除。 |

1. **只把 `slurp` 列作有明确用途时的首选**：设备候选 `1.6.0really1.5.0-1`，仅需交互框选时再评估。`phosh-session-services 0.3.0-2` 会引入会话服务且推荐 `syncthing`，未核与现有启动链重叠前不加。`phosh-first-boot` 无条目，已有 `phosh-tour`，不为首登另开源。
2. P2 另缺 `zram-tools`、`rsyslog`、`mlocate`。前两项先分别核压缩交换管理权、日志保留及写入预算；`mobile-tweaks-common` 仅**推荐** `systemd-zram-generator`，未据此判断它在运行。`mlocate` 无条目，另查 `plocate 1.1.25-4` 有候选、未装；无文件索引需求，不引入定时扫描。
3. [栈和参照](artifacts/phosh-packages-device-20270101/policy.tsv#L43-L51) 中 `phosh-core`、`phosh-full` 均为 `57.1`，`mobian-phosh` 为 `0.5.6`，都是 `ii`。这是生产根现状，不是对旧方案的追认；不推断何时、由谁引入。[候选 Depends 摘录](artifacts/phosh-packages-device-20270101/window.tsv#L108-L126) 显示 core 依赖 Stevia 和 `phosh-mobile-tweaks`，后者仅直接依赖 GSettings 后端，不直接依赖 `mobile-tweaks-common`。后者冲突条件是 `mobian-tweaks-common (<< 0.6.1)`，不含现装 `0.6.1`；默认值是否重叠未证实。
4. 在机与候选仅两处版本不同：`gstreamer1.0-plugins-bad 1.28.10-3 → 1.28.10-3+b1`、`cups-pk-helper 0.2.6-2.1+b1 → 0.2.7-1`。这是版本差，不是缺包，不顺带升级。

## OSK：选择、运行、文件和包分判

- **选择**：[Phosh-OSK](artifacts/phosh-packages-device-20270101/window.tsv#L38-L56) 为 `auto`，**2** 个候选而非预期唯一。`Best=Value=/usr/share/phosh-osk-stevia/mobi.phosh.Stevia.desktop`（30），另有 `/usr/share/applications/sm.puri.Squeekboard.desktop`（25）。主 Link 登记为 `/usr/share/applications/sm.puri.OSK0.desktop`，不是缺失的 `Phosh-OSK.desktop`；`/etc/alternatives/Phosh-OSK` 指向 Stevia。`/usr/lib/systemd/user/mobi.phosh.OSK.service` 经 `/etc/alternatives/Phosh-OSK.service` 指向 `/usr/share/phosh-osk-stevia/mobi.phosh.Stevia.service`。
- **运行**：[两次进程计数、单元和总线](artifacts/phosh-packages-device-20270101/window.tsv#L57-L98) 用 `ps -eo comm | grep -cx` 精确匹配 15 字符的 `phosh-osk-stevi`，两次都为 1；`phosh-osk-stub=0`、`squeekboard=0`、`phoc=1`、`phosh=1`。指定 comm 对应 PID 2404，与用户单元 `active`、`MainPID=2404`、`NRestarts=0` 和 `sm.puri.OSK0` 所有者 PID 相符；禁自动激活读 `Visible` 得 `b false`。系统 failed 两次 0，OSK 所属用户管理器 failed 0。`squeekboard 1.43.1-3` 在机不等于双启动；不据一次短窗推断其他会话，也不删备用件。
- **文件和包**：[完整 SHA-256、大小、inode 和包校验](artifacts/phosh-packages-device-20270101/window.tsv#L64-L85)。`/proc/2404/exe` 指向 `/usr/bin/phosh-osk-stevia`，同设备号和 inode `66305:6439674`，同为 992640 B、`13b74d18…c909`。`phosh-osk-stevia` 和 `-common` 都是 `0.59.0-1`。前者 `dpkg-query -L` 登记此路径，`--control-show … md5sums` 期望 `907f47ba52659bdc0c964c5e5610aa55`；本地留件 `/usr/local/src/phosh-osk-stevia.orig-0.59.0`（659552 B、`23b83b5b…2e73`）匹配，运行文件为 `2697b28807cc1c7eb2d6bad4b76818b3`，不匹配。未下载 deb 重新验源。
- **覆盖风险**：`dpkg -V phosh phoc phosh-mobile-settings phosh-osk-stevia phosh-osk-stevia-common squeekboard` 虽 rc=0，唯一输出是 `??5??????   /usr/bin/phosh-osk-stevia`，**不满足**原路线的空输出要求。`dpkg-divert --list` 和 `dpkg --get-selections` 按 phoc、phosh 系、squeekboard 过滤均无相应保护；全机 hold 共 3，`.dpkg-dist` 缺失。生产件若要长期保留，后续变更窗口应先明确包管理归属与回退，再做替换保护和读回；本次未部署。

相较 [12-28 试验及回滚](../../stevia/reports/stevia-osk-ack-commit-device-20261228.md)，在役文件、进程、留件和 `/usr/bin/phoc` 摘要与[当时收尾](../../stevia/reports/artifacts/stevia-osk-ack-commit-device-20261228/logs/final-state.txt#L7-L32)一致，非[当时试验件](../../stevia/reports/artifacts/stevia-osk-ack-commit-device-20261228/logs/post-deploy.txt#L8-L10) `1c22a505…a1bb`。也符合 [12-30](../../stevia/reports/stevia-353-device-20261230.md#L110) 和 [12-31](../../stevia/reports/stevia-353-maskcap-20261231.md#L98-L103) 的恢复记录。[1-1 撤屏分析](../../stevia/reports/stevia-pending-20270101.md)是宿主证据。这里不复现旋转、撤屏或输入，不凭包版本判断 PMS 面板、旧故障或真人体验，不作日用候选签收。
