# hexagonrpcd attach 硬崩面 #692 —— 2026-12-19 21:24 事故根因分析 + 安全复验方案

> 角色：reviewer（只读调查；**零设备写操作**、未 enable/start/unmask 任何 `hexagonrpcd*` / `elden-sensorspd`、未重启/挂起设备）。
> 设备：TB322FC/elden，`root@192.168.7.1`，内核 `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`（与 12-18 同）。
> 原始只读探测：`reports/artifacts/hexagonrpcd-692-investigation-20261219/device-readonly-probe.log`、`pstore-console-20261219-210002-tail.txt`。
> 关联（同日并行产物，untracked）：`reports/forensic-channel-serial-ramoops-20261219.md`（取证通道盘点 + 21:23 事故证据）；本报告在其证据之上补**根因层**。

---

## 0. 结论（数字先行）

1. **21:24 的整机复位不是「#692 又出了新故障」**，而是 **#692/#737 已知那条链原样复发**：
   首次 attach 触发 **ADSP 侧断言**（`PDM: service 'qsh_process' crash: 'EX:qsh_process:0x4:sns_registry_4:0x74:PC=0xb228cdf8:LR=0'`）
   → `qcom_q6v5_pas … fatal error received` → `remoteproc … crash detected in adsp: type fatal error` → `recovering adsp`
   → **板级复位**（串口 `serial closed 2026-12-19T21:24:37+08:00`）。**不是 APSS panic/oops**（串口/pstore 全段 0 命中）。
2. **直接原因 = 这次恢复没按 12-18 已验证的配方铺 `-R` 树**，两处硬伤：
   - **`/var/lib/hrpcd-root/sensors/sns_reg.conf` = 9 B 的假文件 `version=1`**（主机测试桩 `out/denial-sensors-20261218/hosttest/root-flat/sensors/sns_reg.conf`，sha `e4f056fd…`），
     而 12-18 工作态是 **271 B 真 vendor 文件**（sha `577bae86…`，含 `file=input=json.lst` / `file=output=/mnt/vendor/persist/sensors/registry/registry`）。
     **上游同类报告逐字同签名**：「config 缺输出路径使 ADSP fault（`EX:qsh_process:sns_registry_4`）并使设备重启」
     （`archive/20261219-reports-old/sensors-hexagonrpcd-20261126.md:102`，wompix/Retroid Pocket G2 条）。
   - **`sensors/registry/` 是嵌套布局**（`registry/registry/<342 文件>`）而不是 0.5.0 要求的扁平 `<R>/sensors/registry/<文件>`
     （PITFALLS #741；12-18 已证嵌套 ⇒ 传感器不出数，见 §1）。
3. **另一处非触发但会咬人的差异**：本次推的是**动态链接**版 `hexagonrpcd-patched.stripped`（sha `2a57a12f…`，`NEEDED libhexagonrpc.so.0.5`），
   12-18 工作态是**静态链入**的 `hexagonrpcd-patched.static`（sha `55ac86a0…`，`NEEDED` 只有 libc）。两者**同一份 PR#31 补丁源码**
   （`~/src/hexagonrpc-pr` 与 `out/.../build/src-static` 只差 `libhexagonrpc/meson.build` 的 `shared_library`→`library`）。
   该 lib 的落盘数据被复位冲掉：设备上现在是 **72360 B 全 0**（sha `c3025c7e…`，`nonzero=0`）⇒ 现在连 `--version` 都报
   `invalid ELF header`。这也是 21:24 重启后 `elden-sensorspd`（当时还是 enabled）**没有造成重启循环**的原因（ld.so 直接失败）。
4. **当前设备安全态**（只读实测）：`elden-sensorspd`=disabled / `elden-sensorproxy-sync`=disabled /
   `hexagonrpcd`、`hexagonrpcd-adsp-sensorspd`=masked / `iio-sensor-proxy`=static+inactive / `systemctl --failed`=0 /
   两 rproc running / qrtr 400 在 / udev 属性在 / `/dev/fastrpc-adsp` fastrpc:fastrpc 0660。
5. **取证通道已就绪**（不是「没有日志」）：宿主串口 logger active + 设备 `pstore/blk`（UFS `pstoreblk` 分区）跨复位 console 归档在役
   —— 21:24 的崩溃现场两份都采到了（`/var/log/pstore/20261219-210002-console-pstore_blk-0`，127818 B / 1395 行）。
   `ramoops` 按设计禁用（DT `status="disabled"`，物理区跨复位 34% 字节被改坏）；kdump 已装载但只覆盖 APSS panic。

---

## 1. #692 的既有事实边界（哪些已证实 / 已否证）

| 断言 | 状态 | 证据 |
|---|---|---|
| 2026-11-19 初次现场：修 `/dev/fastrpc-adsp` owner 后 `systemctl restart hexagonrpcd` ⇒ 10 s 内 SSH 断、整机复位、journal 截断、无 Oops、pstore 空 | ✅ 证实（现象） | PITFALLS #692 `PITFALLS/sessions/324-hexagonrpcd-attach导致整机硬崩.md` |
| 崩溃形态 = **DSP 侧断言 → 内核看到 ADSP fatal error 并进 SSR recovery → 整机死在 PAS 关停/重启段** | ✅ 证实（堵塞「零行串口⇒Linux 不参与」的旧推论） | PITFALLS #737 + 2026-11-27 修订 `PITFALLS/sessions/576-ADSP-stop硬复位整机-ADSP侧故障一律静默复位.md`；`archive/20261219-reports-old/sensors-692-attach-crash-serial-20261127.md` §0 |
| 触发点在**配置/registry 供给面**，不在内核 fastrpc：**真 vendor 配置** 一换，复位消失（trial6–9 共 4 发 0 复位） | ✅ 证实 | `archive/20261219-reports-old/sensors-692-real-configs-20261127.md` §0；`sensors-ssc-restored-20261127.md` §0 |
| `-R` 必须是 0.5.0 **扁平**布局（`<R>/sensors/{config,registry,sns_reg.conf}`、`<R>/dsp/<dsp>`） | ✅ 证实（源码 + 主机探针） | PITFALLS #741；`archive/.../sensors-692-file-root-20261127.md` §0 |
| `'w'` 不能 `O_TRUNC`（DSP 反复 reopen 同一 registry 文件续写） | ✅ 证实（A/B） | PITFALLS #744 |
| `hexagonrpcd-patched` 是常驻服务；老 unit `Type=oneshot + TimeoutStartSec` 每 190 s 杀一次 ⇒ 漏 PD ⇒ ENOSPC(28) 传感器死 33 h | ✅ 证实 | PITFALLS #772 |
| `systemctl unmask` 一个本来就 enabled 的 unit = 每次开机自启 ⇒ 5 连硬崩循环 | ✅ 证实 | PITFALLS #732 |
| 内核 `qcom,non-secure-domain` 缺 / `/dev/fastrpc-adsp` 缺 / owner 权限 / fastrpc 模块没载 | ❌ 已否证（D22 核实：DT 有、节点在、owner 正确、rproc running） | `TASKS/dim/D22.md`；本次只读复核：DT `fastrpc HAS_NONSEC`、`/dev/fastrpc-adsp` `crw-rw---- fastrpc fastrpc` |
| 「纯用户态 libssc 可绕开 #692」 | ❌ 已否证（registry/config 由 hexagonrpcd 以 served-files 供给 DSP） | D22 2026-11-26 条；`sensors-hexagonrpcd-20261126.md` §5 |
| `HasAccelerometer=false 但 ssccli 有数` = libssc 版本回归 | ❌ 已否证（缺 udev 属性 `ssc-accel`） | PITFALLS #451 |
| `echo stop > /sys/class/remoteproc/remoteproc0/state` 可当 DSP 开关 | ❌ 已否证（ADSP stop 也整机复位；CDSP 不会） | PITFALLS #737/#773 |
| 「pstore/ramoops 空 ⇒ 无取证可能」 | ⚠️ 已过时：**pstore/blk（UFS）** 已在役并抓到 21:24 现场 | `reports/forensic-channel-serial-ramoops-20261219.md` §3.2/§4 |
| 「attach 必崩」 | ❌ 已否证（正确配方下 11-27、12-18 均成功） | `archive/20261219-denial-line/denial-sensors-20261218.md` §0/§3 |

**归因层**：内核 fastrpc 驱动/DTB 不是本事故的因；用户态 `hexagonrpcd` 的 **HexagonFS 服务内容**（配置 + registry）是开关；
DSP 固件断言（`sns_registry_4`）是直接触发者；板级复位（PAS shutdown/restart 段）是终态。

### 12-18 为什么「稳」（可复现的工作态）

- 设备态（`out/denial-sensors-20261218/final-state.log`、`postboot-attach.log`）：
  - `elden-sensorspd active=active enabled=enabled`、`NRestarts=0`、`ExecMainStatus=0`、`SubState=running`；
  - `iio-sensor-proxy active=active enabled=static`；`hexagonrpcd*` 仍 **masked**；
  - 三属性 `HasAccelerometer/HasAmbientLight/HasProximity = b true`；`ssccli --sensor accelerometer` 连续出值（Z≈−9.49 m/s²）；
  - overlay 4 件：`cam_registry_dump.txt 18628` / `fstempfile 6851` / `sns_reg_version 9` / `registry/DIR 3`。
- `-R` 树（12-18 修好后的真值）：`sensors/config/` 139 个真 json（`json.lst` 3307 B）**+ `sensors/sns_reg.conf` 271 B（sha `577bae86…`）**
  **+ `sensors/registry/` 扁平 345 文件**（`out/denial-sensors-20261218/deploy-tree.log` 显示 sns_reg.conf 271 B；
  `fix-tree-flat.log`：`count_top_now=345 subdirs_left=0`、`DIR=3 B`、`sns_reg_version=version=1`）。
- 二进制：**静态** `hexagonrpcd-patched.static`，sha `55ac86a0…`（12-18 报告 §1 逐字节对上）。
- 时序：修树 → **计划内 reboot（一次）** → 新 boot 里 `systemctl start elden-sensorspd`（首次且唯一一次 attach）→ 10 s 内 active。
  ⇒ 12-18 的成功是**在正确树 + 静态二进制 + 真配置**下取得的。
- **「稳」的边界（当时就写了残余风险）**：`systemctl enable elden-sensorspd` 是**事后**做的、**没有再做一次冷启复测**
  （`denial-sensors-20261218.md` §6）。`out/denial-sensors-20261218/post-reboot-state.log` 显示在成功那个 boot 的早期
  `elden-sensorspd active=inactive enabled=disabled`（当时尚未 enable）。所以「重启循环」在 12-18 从未发生，是因为
  树是对的、attach 成功；**不是**因为 unit 有防循环。unit 只带 `StartLimitBurst=3/300s`——真坏了最多 3 次复位/300 s。

### 本次（12-19）与 12-18 的差异（只列能查证的）

| 项 | 12-18 成功态 | 12-19 21:24 事故态 | 证据 |
|---|---|---|---|
| 根 | Denial Mobile（trixie，denial 0.7.4） | **Debian forky/sid 最小根**（12-19 重建，959 包，`/dev/sda17` 189G/3.0G） | `reports/device-state-check-restore-20261219.md` §0 |
| 内核 / DTB / 固件 | vk189-suspend-rustbinder-g0c176e8fd5eb；non-secure-domain 在；96 个 sm8750 固件 | **同**（同 UTS、DT 有、96 文件 0 空） | 只读探测 |
| 二进制 | `hexagonrpcd-patched.static` sha `55ac86a0…`（NEEDED 只有 libc） | `hexagonrpcd-patched.stripped` sha `2a57a12f…`（NEEDED `libhexagonrpc.so.0.5`） | `readelf -d`；会话日志 |
| libhexagonrpc | 无（静态链入） | 推 `/usr/local/lib/libhexagonrpc.so.0.5`（put 校验 sha `5aa09d69…`）；**复位后全 0**（sha `c3025c7e…`，72360 B 全零） | 只读探测 |
| `sns_reg.conf` | **271 B 真 vendor**（sha `577bae86…`） | **9 B `version=1`**（假桩，主机 sha `e4f056fd…`） | `deploy-tree.log` vs 探测/会话 |
| `sensors/config` | 139 真 json | 139 真 json（`json.lst`/`sns_rotv.json` sha 与 manifest 一致） | 探测 + `stage/hrpcd-config.manifest` |
| `sensors/registry` | **扁平** 345 文件（顶部 `DIR`/`sns_reg_version`/`parsed_file_list.csv` + 342） | **嵌套** 345 文件（`registry/registry/…`；`NESTED_YES`） | `fix-tree-flat.log` vs 探测 |
| overlay `/var/lib/hexagonrpc` | attach 后 4 件（18628/6851/9/3） | 空（attach 未成功） | `final-state.log` vs 探测 |
| udev / owner / qrtr / rproc / persist | ok | ok（属性含 `ssc-accel`，`ACCEL_MOUNT_MATRIX=-1,0,0; 0,1,0; 0,0,-1`） | 探测 |
| 本 boot attach 次数 | 1（boot 后首次） | **1**（21:21:37–21:22:07 三次 217/USER、21:23:08–21:23:28 三次 `ld.so` 缺 lib，均未进 attach） | `journalctl -b -1` |
| unit | `Type=simple`、`RestartPreventExitStatus=4`、`StartLimitBurst=3/300s` | 同 | `packaging/elden-userland/files/etc/systemd/system/elden-sensorspd.service` |

---

## 2. 本次 21:24 重启的直接原因（时间线 + 假设 + 证据）

### 2.1 时间线（宿主时钟；设备时钟慢 ~25 s）

| 时刻 | 事件 | 证据 |
|---|---|---|
| 21:21:37–21:22:07 | `elden-sensorspd` 三次 `status=217/USER`（`user 'fastrpc': Unknown user`）→ `start-limit-hit` | `journalctl -b -1 -u elden-sensorspd` |
| 21:22:16 | `groupadd/useradd fastrpc`（uid 975 gid 994） | 同上（groupadd/useradd 行） |
| 21:22:41 | `device-ctl put` 动态 `hexagonrpcd-patched`（sha `2a57a12f…`，68648 B） | 会话日志（`.pi/sessions/2026-12-19T11-18-30-728Z…jsonl` 行 195） |
| 21:22:53–21:23:00 | `sh /tmp/build-hrpcd-root.sh` 两次都在 `mv /tmp/sns_reg_config` 静默中止（容器里那个文件不存在；tar 只有 `config/`） | 同上 行 197–207 |
| 21:23:03–21:23:28 | 三次启动均在 `ld.so` 失败：`libhexagonrpc.so.0.5: cannot open shared object file` → `start-limit-hit` | `journalctl -b -1` |
| 21:23:17–21:23:31 | `hrpcd-finish.sh`：**从 `hosttest/root-flat` 拷 9 B `sns_reg.conf`**；`debugfs rdump` 的 persist registry **原样（嵌套）** 拷进 `sensors/registry/`（345 文件）；`manifest_ok=0 of 140`（未被追查） | 会话日志 行 211–215 |
| 21:23:31 | `systemctl enable --now elden-sensorspd`（建 `multi-user.target.wants` 链接） | 同上 行 215 |
| 21:24:36–37 | `device-ctl put` 推 `libhexagonrpc.so.0.5`（`put: … sha=5aa09d69… size=72360`，**落位后远端 sha 复核通过**）→ `ldconfig` → `reset-failed` → `systemctl start elden-sensorspd` | 会话日志 行 221–223 |
| 21:24:37 | 串口：`PDM: service 'qsh_process' crash: 'EX:qsh_process:0x4:sns_registry_4:0x74:PC=0xb228cdf8:LR=0'` → `qcom_q6v5_pas … fatal error received` → `crash detected in adsp: type fatal error` → `recovering adsp` → `ucsi_glink … -5` → **`serial closed`** | `reports/artifacts/forensic-channel-20261219/incident-2123-serial-slice.log:482-487`；`pstore-console-20261219-210002-tail.txt`；`/var/log/pstore/20261219-210002-console-pstore_blk-0`（uptime `7071.367466`） |
| 21:25:18 | 串口 reopen + 内核启动头（新 boot，uptime 0） | 同上 |
| 新 boot | `elden-sensorspd` 仍 enabled，三次启动全在 `ld.so` 失败（`invalid ELF header`，因为 lib 被复位清零）→ **没造成循环**；21:00:26（device 时钟）被 `systemctl disable --now` | `journalctl -b 0 -u elden-sensorspd` |

判读：**确认真实触发了 attach 失败路径**——21:24 那次是该 boot 里第一次也是唯一一次真正进入 `hexagonrpcd` 的 `-s` attach；
DSP 在 attach 期断言（`sns_registry_4`），内核进 SSR recovery，整机复位。attach 未成功：overlay 0 文件、三属性未转 true。

### 2.2 假设清单（可检验；按可信度）

| # | 假设 | 可信度 | 支持证据 | 否证/排除证据 | 怎么验 |
|---|---|---|---|---|---|
| **H1** | **served `sns_reg.conf` = 9 B 假文件（无 `file=input/output=`）⇒ DSP 读 `/vendor/etc/sensors/sns_reg_config` 时无输出路径 ⇒ `EX:qsh_process:…sns_registry_4` 断言 ⇒ 整机复位** | **高** | ① 上游同签名：「config 缺输出路径使 ADSP fault（`EX:qsh_process:sns_registry_4`）并使设备重启」（`sensors-hexagonrpcd-20261126.md:102`）；② 11-27 换真配置后复位整条消失（`sensors-692-real-configs-20261127.md` §0）；③ 12-18 工作态对比该文件 271 B vs 9 B；④ 本次故障 token 与 H1 描述逐字同族 | 无直接反证；仅「9 B 非 0 B」与 11-27 的 0 B 占位略有差别 | §3 复验（修成真文件后一次 start，期望无复位+出数） |
| **H2** | 嵌套 registry 布局（`registry/registry/…`）也参与触发 | 低 | 12-18 该布局下 DSP 报 `Could not open …/registry/registry/DIR for writing: ENOENT`、overlay 0 | **12-18 的「仅嵌套」试验（真 sns_reg.conf）没有复位**（`start-sensorspd.log`：服务 active、10 s 后仍在；only 无传感器） | 一并修成扁平即可，无需单独验 |
| **H3** | 动态版二进制（`libhexagonrpc.so.0.5`）与静态版行为不同导致断言 | 很低 | 唯一未控变量；lib 在 start 时确实可加载（put 远端 sha 复核通过） | 两者同源（只差 `meson.build` `library()` vs `shared_library`）；用户态差异不产生 DSP 断言 | 复验改用静态 sha `55ac86a0…`（12-18 已验证件）即可消变量 |
| **H4** | 启动时 lib 已是全 0 ⇒ 加载失败 ⇒ 根本没 attach | ❌ 排除 | 无 | `device-ctl put` 落位后**远端 sha 复核 = `5aa09d69…`**，与本地一致；全 0 是**复位后**丢写回的结果（PITFALLS #740 同族：硬复位前未落盘） | — |
| **H5** | 同一 boot 二次 attach / listener 被占 | ❌ 排除 | 无 | 之前 6 次启动均在 exec 前失败（217/USER、ld.so）；该 boot 无其它成功 attach | — |
| **H6** | 内核/DTB/固件/权限/udev 不对 | ❌ 排除 | 无 | 同内核同 UTS；DT `qcom,non-secure-domain` 在；96 固件文件 0 空；`/dev/fastrpc-adsp` fastrpc:fastrpc 0660；qrtr 400 在；两 rproc running | — |
| **H7** | APSS panic/oops | ❌ 排除 | 无 | 串口+pstore 全段 `Kernel panic`/`Oops`/`Unable to handle` = 0；止于 `recovering adsp` 之后的 PAS 段；`/var/crash` 无新 dump | — |
| **H8** | 新 sid 根缺什么（如 `sensors_registry` 0 字节、`socinfo/uevent` 0 字节）导致 | 很低 | registry 的 `sensors_registry` 0 B（`/var/lib/hrpcd-root/sensors/registry/registry/sensors_registry`） | 12-18 同文件也是 0 B 骨架的一部分；`socinfo/uevent` 非必需 | 复验同判 |

> H1 的根本成因（流程层，已可查证）：`out/denial-sensors-20261218/stage/hrpcd-config.tar` **不含 `sns_reg_config`**（140 条目只有 `config/`），
> `stage/build-hrpcd-root.sh` 却 `mv /tmp/sns_reg_config …`（依赖调用者另推，`set -e` 一失败就静默中止，只剩 `config/`）；
> 恢复时补推的是 `hosttest/root-flat/sensors/sns_reg.conf`（**9 B 主机测试桩**，不是部署源）；而真正的真文件在
> `out/vendor-extract-20261127/etc-sensors/sensors/sns_reg_config` 与**设备自带** `/usr/share/qcom/sm8750/LENOVO/TB322FC/sensors/sns_reg.conf`
> （两者 sha 都是 `577bae86…`）。`manifest_ok=0 of 140` 本该立刻判红（跑完整 manifest 是 139 OK + 1 FAIL = `sns_reg.conf`）。

---

## 3. 安全复现 / 复验方案（前置取证就绪后；最小化、可停手、可回滚）

> 目标不是「再崩一次」，而是**在正确配方下做一次单变量确认**：期望结果 = **不复位** + overlay 4 件 + 三属性 true。
> 若仍复位，则 H1 被否证，立即停手（一轮只允许一次，不盲目重试）。

### 3.0 必须用户在场 / 用户裁决的事项

1. **重开 D22（用户裁决）**：D22 现为「挂起（2026-12-08；重开 = 用户放行）」（`TASKS/dim/D22.md` 顶）。
2. **预期失败的代价是整机硬复位**（~40 s 自回 Linux，与 21:24 同；SSH/USB gadget 会断一下）⇒ **需用户在场**，且要能物理 POR 兜底。
3. **严禁** `systemctl enable elden-sensorspd`（会令下次启动自动 attach；若配方仍有错=最多 3 次复位/300 s 的 #732 式循环）；
   **严禁** `unmask hexagonrpcd*`；**严禁** `echo stop > /sys/class/remoteproc/remoteproc0/state`（#773）。
4. kdump 的「真 panic 落盘」验证（`echo c > /proc/sysrq-trigger`）= 重启级动作，需单独用户批准（本轮不做）。

### 3.1 前置取证通道（只读门，先做；期望 `VERDICT: PASS`）

```bash
scripts/forensic-channel.sh --check
# 期望读数：serial logger active + 日志新鲜 + serial-fanout 在；
#           pstore: mounted / backend=/dev/disk/by-partlabel/pstoreblk / attached>=1；
#           kdump: kexec_crash_loaded=1 / crash_size=805306368；ramoops: DT status=disabled（按设计）
```
依据：`reports/forensic-channel-serial-ramoops-20261219.md` §3（本轮已实测 PASS，`reports/artifacts/forensic-channel-20261219/check.log`）。
- 通道能力边界：串口 + `pstore/blk` console **能**抓到内核侧 `PDM … crash` / `fatal error received` / `crash detected`（21:24 已实证）；
  **抓不到** APSS panic 的 dump（那是 kdump 的面）；`hexagonrpcd` 的**用户态 stderr** 默认只看 journal（硬复位时可能来不及落盘）——
  如需要用户态行，可改用「手工 attach 且 `>/dev/ttyGS0 2>&1`」（见 §3.4 备选）。

### 3.2 先把配方修正到位（设备写；在 device-lock 内；每步后 `sync` + 复核 sha）

> 以下只是**方案**，本报告未执行。前 5 条是「只读/修正」，第 6 条才是风险动作。

1. **配置文件**（选一，都是 `577bae86…`）：
   - `cp /usr/share/qcom/sm8750/LENOVO/TB322FC/sensors/sns_reg.conf /var/lib/hrpcd-root/sensors/sns_reg.conf`（设备自带，最省），或
   - `device-ctl put out/vendor-extract-20261127/etc-sensors/sensors/sns_reg_config /var/lib/hrpcd-root/sensors/sns_reg.conf`。
   判据：`wc -c` = **271**；`sha256sum` = `577bae86c5cc0521c41514459c0a6b81655c911f1225fdf32165ad145d96f2ee`。
2. **拍平 registry**（先备份）：
   ```sh
   cp -a /var/lib/hrpcd-root/sensors/registry /tmp/hrpcd-registry.bak
   mv /var/lib/hrpcd-root/sensors/registry/registry/* /var/lib/hrpcd-root/sensors/registry/
   rmdir /var/lib/hrpcd-root/sensors/registry/registry
   ```
   判据：`test ! -d …/registry/registry`（无子目录）；`find …/sensors/registry -maxdepth 1 -type f | wc -l` = **345**；
   `…/registry/DIR` 在（3 B）；`sns_reg_version` = `version=1`（9 B）；`parsed_file_list.csv` 15719 B。
3. **manifest 全绿**（把 manifest 推回 `/tmp/hrpcd-config.manifest` 后）：
   ```sh
   cd /var/lib/hrpcd-root/sensors && sha256sum -c /tmp/hrpcd-config.manifest >/tmp/m.out 2>&1; grep -c ': OK$' /tmp/m.out
   ```
   判据：**140 / 140 OK**（这次 `sns_reg.conf` 必须 OK；12-19 那次是 139 OK 1 FAILED 被忽略）。
4. **二进制与依赖**（二选一，**建议选 A**）：
   - **A（推荐，消变量）静态件**：`device-ctl put out/denial-sensors-20261218/build/hexagonrpcd-patched.static /usr/local/bin/hexagonrpcd-patched --mode 755`
     → 判据设备 sha = `55ac86a038f7fe326049deb7846cc9769536b3df22c1f95cf245d81c7a9c76f2`；`readelf -d` NEEDED 只有 libc。
     同时 `rm -f /usr/local/lib/libhexagonrpc.so.0.5 && ldconfig`（清掉全 0 僵尸，避免 ldconfig 缓存指向坏文件）。
   - **B（与 12-19 同形）动态件**：重推 `out/denial-sensors-20261218/build/hrpcd/libhexagonrpc/libhexagonrpc.so.0.5`
     → 判据设备 sha = `5aa09d69…`、size 72360；`ldconfig -p | grep libhexagonrpc` 命中；
     **必须跑一次 `/usr/local/bin/hexagonrpcd-patched --version`**（今天会报 `invalid ELF header`）确认能加载。
   **每步 `sync` 后重新读盘 sha**（PITFALLS #740：硬复位前没落盘的 72 KB 文件会变成同尺寸全 0）。
5. **前置门（只读）**：
   - `systemctl is-enabled elden-sensorspd` = **disabled**；`ls /etc/systemd/system/multi-user.target.wants/elden-sensorspd.service` **不存在**；
   - `systemctl is-enabled hexagonrpcd hexagonrpcd-adsp-sensorspd` = **masked**；
   - `journalctl -b -u elden-sensorspd --no-pager` 里**没有**成功的 attach（本 boot 首 attach 约束，PITFALLS #741）；
   - overlay 目录空且 `fastrpc:fastrpc` 可写：`ls -la /var/lib/hexagonrpc`；`su -s /bin/sh fastrpc -c 'test -w /var/lib/hexagonrpc'`；
   - `test -r /var/lib/hrpcd-root/sensors/sns_reg.conf` 以 fastrpc 身份可读；
   - udev：`udevadm info -q property /dev/fastrpc-adsp | grep -E 'IIO_SENSOR_PROXY_TYPE|ACCEL_MOUNT_MATRIX'` 含 `ssc-accel`；
   - `/dev/fastrpc-adsp` = `crw-rw---- fastrpc fastrpc`；`qrtr-lookup | grep -E '^ *400 '` 命中；`cat /sys/class/remoteproc/remoteproc0/state` = running；
   - 备份：`cp -a /var/lib/hrpcd-root /var/lib/hrpcd-root.bak-20261219`。

### 3.3 单变量复验（用户在场；一次）

```bash
# 1) 起窗口（只读+写一行 /dev/kmsg 标记，端到端串口 token 确认；不碰任何服务）
scripts/forensic-channel.sh --arm sensorspd-r1

# 2) 只做这一件事（保持 disabled、不 unmask hexagonrpcd*；不要 enable）
scripts/device-lock.sh timeout -k 5 40 ssh -o BatchMode=yes root@192.168.7.1 \
  'systemctl reset-failed elden-sensorspd 2>/dev/null; systemctl start elden-sensorspd'

# 3) 10 s 后读判据（若复位，等 ~40 s 自己回来再读）
sleep 10
scripts/device-lock.sh timeout -k 5 20 ssh -o BatchMode=yes root@192.168.7.1 \
  'systemctl show -p ActiveState,SubState,Result,NRestarts,ExecMainStatus elden-sensorspd;
   journalctl -b -u elden-sensorspd --no-pager | tail -25;
   find /var/lib/hexagonrpc -type f -printf "%s %p\n" | sort -k2;
   cat /sys/class/remoteproc/remoteproc0/state; systemctl --failed --no-legend | wc -l'
```

**成功判据（数字/特征串，全部成立才算过）**：
- 无 `serial closed`；`journalctl -b -u elden-sensorspd` 有 `Started elden-sensorspd.service` 且没有 `libhexagonrpc`/`invalid ELF header`/`status=127`；
- `ActiveState=active`、`SubState=running`、`NRestarts=0`、`Result=success`；进程 `ps -o etime -C hexagonrpcd-pat` **> 180 s** 存活（#772 判据）；
- 日志无 `Could not open /mnt/vendor/persist/sensors/registry/registry/DIR for writing`（拍平判据）与无 `sns_registry_4` 类拒读；
- overlay 4 件且字节数：`cam_registry_dump.txt` **18628**、`fstempfile` **6851**、`sns_reg_version` **9**、`registry/DIR` **3**
  （PITFALLS #744：看字节数，不看「ssccli 有数」）；
- 再起代理（`iio-sensor-proxy` 现在 inactive）：`systemctl start iio-sensor-proxy`（或 `systemctl start elden-sensorproxy-sync` 让 D16 竞态自检），
  等 ≤10 s：`busctl get-property net.hadess.SensorProxy /net/hadess/SensorProxy net.hadess.SensorProxy HasAccelerometer HasAmbientLight HasProximity`
  = **b true ×3**；`ssccli --sensor accelerometer` 连续出值（Z ≈ ±9.5 m/s²，`samples≥1`）；`systemctl --failed` = **0**。

**失败判据（复位再发生）**：
- 串口切片出现 `PDM: service 'qsh_process' crash` / `qcom_q6v5_pas … fatal error received` / `remoteproc … crash detected in adsp: type fatal error`
  → 再 `recovering adsp` → `serial closed`；`grep -c 'Kernel panic'` = 0；
- 细分特征串：
  - `sns_registry_4:0x74` + `EX:qsh_process` ⇒ 仍是 config/registry 供给面（H1 没修对，回头查 §3.2 的 §1–§3 门）；
  - `EF:qsh_process:…sns_registry_sensor.c:309` ⇒ 11-27 的「空/坏配置解析断言」族；
  - 若有 `Kernel panic` / `/var/crash/dmesg-kdump-*` 新增 ⇒ 升级为 APSS panic（查 kdump，不是本路）。

### 3.4 失败后的恢复路径

1. **首选**：等设备自回（21:24 实测：复位 → 串口 41 s 后开流 → SSH 回来；boot 仍 `_b`，内核不变）。
2. 回来后**立刻**确认 `elden-sensorspd` 仍 disabled（因为我们在 §3.3 没 enable，理论上不会自启；若之前误 enable 过要 `disable --now`）。
3. 若不自回：**用户物理 POR**（唯一无需宿主权限的路径）。
4. 若进不去（开机即崩循环，前提是误 enable）：
   - **零写盘救援**：`python3 scripts/boot-img-cmdline.py <daily.img> --append "systemd.mask=elden-sensorspd.service"` + `fastboot boot`
     （PITFALLS #732；⚠ 注意旧镜像 `elden_root=LABEL=linux17` 与现根 `LABEL=linux` 不符会落 initramfs，而该 initramfs 自带 SSH，
     进去 `mount -o rw /dev/sda17 /mnt/root` → 删 `multi-user.target.wants/elden-sensorspd.service` 或 `ln -sf /dev/null …` → `sync` → `umount` → `reboot -f`）。
   - 不要用 remoteproc stop 清 DSP（#773：整机复位）。
5. 事后取证：`scripts/forensic-channel.sh --collect sensorspd-r1`（串口切片 + `/var/log/pstore` 归档 + `/var/crash` 清单），
   然后 `bash scripts/denial-sensors-verify.sh` 判全栈（11 项）。

### 3.5 若想抓 `hexagonrpcd` 的用户态日志（可选，替代 systemd 一步）

11-27 的实测有效形式（**同一 boot 只能一次**，所以不要和 §3.3 混做）：

```sh
setsid /usr/local/bin/hexagonrpcd-patched -f /dev/fastrpc-adsp -d adsp -s \
  -R /var/lib/hrpcd-root/ -O /var/lib/hexagonrpc </dev/null >/dev/ttyGS0 2>&1 &
```
（必须 `setsid … >/dev/ttyGS0 2>&1`，**不要 `nohup`**——会被改写进 `nohup.out`，11-27 踩过。）
以 `fastrpc` 身份跑可用 `runuser -u fastrpc -- /bin/sh -c '…'`。判据同 §3.3（overlay 字节数 + 三属性 + ssccli）。

---

## 4. 建议的最小修正（给总管；本单不改 SSOT / 不 commit）

1. **建一道部署前置门**（P0 级防复发，纯只读判据）：任何 `hexagonrpcd -s` 之前必须全绿：
   `sns_reg.conf` sha=`577bae86…`（271 B）+ `sha256sum -c hrpcd-config.manifest`=**140/140 OK** + `test ! -d sensors/registry/registry` +
   `find sensors/registry -maxdepth 1 -type f | wc -l`=**345** + `--version` 能跑（二进制可加载）+ overlay 空且 fastrpc 可写。
   建议落成一个只读脚本（例如 `scripts/sensors-served-root-gate.sh`），并让 `scripts/denial-sensors-verify.sh` 在 `elden-sensorspd` 非 disabled 时先跑它。
2. **修恢复源**：`out/denial-sensors-20261218/stage/build-hrpcd-root.sh` 有两处坑——
   (a) 依赖外部 `/tmp/sns_reg_config` 且 `set -e` 静默中止（本次只留下 `config/`）；
   (b) 照抄 `rdump` 的 `registry/.` 得到**嵌套**布局（与它自己注释「flat -R tree」矛盾），要补 `mv …/registry/* … && rmdir registry`。
   （该文件在 `out/` 是产物；若当模板用，建议复制成 `scripts/` 下的正式脚本再改。）
3. **别把 `out/denial-sensors-20261218/hosttest/root-flat` 当部署源**：它是主机探针树，`sns_reg.conf` 是 9 B 桩。
   部署源只用 `out/vendor-extract-20261127/etc-sensors/sensors/`（或设备自带 `/usr/share/qcom/.../sensors/`）。
4. **版本口径**：`/usr/local/bin/hexagonrpcd-patched` 这次是动态件（需 lib），12-18 验证过的是静态件；
   若要沿用逻辑，`versions/` 台账应记账（属 SSOT，留给总管）。
5. **两处既有账要更新**（属 SSOT，留给总管）：
   - `reports/device-capability-restore-20261219.md` §3「当前无有效崩溃日志」的措辞（sibling `forensic-channel` 报告 §4 已指出——证据其实采到了）；
   - PITFALLS #692 / #737 可补一行「2026-12-19 事故复演：真因 = 恢复时 `sns_reg.conf` 用了 9 B 主机桩 + registry 未拍平；
     签名 `EX:qsh_process:0x4:sns_registry_4:0x74`」。

---

## 5. 证据指针（可复查）

| 项 | 路径 |
|---|---|
| 本次只读探测原始输出（uname/units/树/文件/DT/udev/rproc/pstore） | `reports/artifacts/hexagonrpcd-692-investigation-20261219/device-readonly-probe.log` |
| 事故 boot 的 pstore/blk console 尾（ADSP crash 段） | `reports/artifacts/hexagonrpcd-692-investigation-20261219/pstore-console-20261219-210002-tail.txt`（设备 `/var/log/pstore/20261219-210002-console-pstore_blk-0`，127818 B / 1395 行） |
| 事故串口切片（行 482–487 = crash 序列；`serial closed 21:24:37`） | `reports/artifacts/forensic-channel-20261219/incident-2123-serial-slice.log`（sibling 产物） |
| 取证通道盘点 + 21:23 事故证据 | `reports/forensic-channel-serial-ramoops-20261219.md`（sibling，untracked） |
| 12-18 工作态全套日志 | `out/denial-sensors-20261218/{deploy-tree.log,fix-tree-flat.log,verify-tree-flat.log,start-sensorspd.log,postboot-attach.log,post-reboot-state.log,final-state.log,pre-install-baseline-2.log}` |
| 12-18 复现/改动清单 | `archive/20261219-denial-line/denial-sensors-20261218.md` §2/§3/§6 |
| 真 vendor 配置（sha `577bae86…`，271 B） | `out/vendor-extract-20261127/etc-sensors/sensors/sns_reg_config`；设备 `/usr/share/qcom/sm8750/LENOVO/TB322FC/sensors/sns_reg.conf` |
| 假桩（本次误用） | `out/denial-sensors-20261218/hosttest/root-flat/sensors/sns_reg.conf`（9 B `version=1`，sha `e4f056fd…`） |
| manifest（140 行）与 tar（140 条目，无 sns_reg_config） | `out/denial-sensors-20261218/stage/{hrpcd-config.manifest,hrpcd-config.tar}`；本地复算 = 139 OK + `sns_reg.conf` FAILED |
| 二进制 | `out/denial-sensors-20261218/build/{hexagonrpcd-patched.static (55ac86a0…),hexagonrpcd-patched.stripped (2a57a12f…)}`；`build/hrpcd/libhexagonrpc/libhexagonrpc.so.0.5`（`5aa09d69…`） |
| 21:23–21:24 命令流水（含 `manifest_ok=0 of 140`、`put … sha=5aa09d69…`） | `.pi/sessions/2026-12-19T11-18-30-728Z_01c57202-44b5-4d30-9be3-4efd31c618b2.jsonl` 行 190–231 |
| PITFALLS | #692 `sessions/324-…`、#732 `365-…`、#741 `580-…`、#744 `583-…`、#772 `609-…`、#737 `576-…`、#451 `114-…` |
| 上游同签名（config 缺输出路径 ⇒ `EX:qsh_process:sns_registry_4` ⇒ 重启） | `archive/20261219-reports-old/sensors-hexagonrpcd-20261126.md:102` |
| 11-27 真配置后复位消失 | `archive/20261219-reports-old/sensors-692-real-configs-20261127.md` §0；`sensors-692-file-root-20261127.md` §0 |
| 11-27 串口现场 + #737 修订 | `archive/20261219-reports-old/sensors-692-attach-crash-serial-20261127.md` §0 |
| D22（归因核实 + 挂起裁决） | `TASKS/dim/D22.md` |
| 取证件 | `scripts/forensic-channel.sh`；`packaging/elden-userland/files/usr/local/sbin/pstore-catch.sh` |

## 6. 改动文件 / git

- 新增（本单，**未 commit、未改 SSOT**）：
  - `reports/hexagonrpcd-692-investigation-20261219.md`（本文件）
  - `reports/artifacts/hexagonrpcd-692-investigation-20261219/{device-readonly-probe.log,pstore-console-20261219-210002-tail.txt}`
- 设备侧：**零改动**（全部只读命令；未改 service 状态、未写任何文件、未重启/挂起、未 enable/start/unmask）。
  （注：设备上 12-19 21:24 事故留下的残态仍在：`/usr/local/lib/libhexagonrpc.so.0.5` 72360 B 全 0、
  `sns_reg.conf` 9 B 假桩、registry 嵌套 —— 复验前按 §3.2 修。）
- 未动：`TASKS/`、`INDEX.md`、`PITFALLS/`、`versions/`、`README.md`、`packaging/`、`rootfs/`、`scripts/`。
