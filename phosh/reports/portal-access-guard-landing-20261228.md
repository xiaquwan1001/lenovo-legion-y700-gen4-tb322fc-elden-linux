# Access 门户 UnknownMethod 修复落地：A 派生 conf 切 gtk + B phosh 0.59 guard/export 补丁构建与自检 2026-12-28

> 任务单 = `t-20261228-6f3f76`（attempt=2；上一轮 claim 后网关 429 已 release，本轮重新 claim）。
> 来源 = `phosh/reports/portal-access-unknownmethod-rootcause-20261228.md`、
> `phosh/shell/drafts/portal-access-guard-20261228/{phosh-portals.conf,0001-portal-access-answer-already-open.patch}`、
> `droidloom/reports/droidloom-74-userland-review-20261228.md` §1.2。
> **零设备、零外发、零子代理、零 git commit/push**。状态词只用「已实证 / 未证实 / 未上机 / 未部署」。
> 证据目录 = `phosh/reports/artifacts/portal-access-20261228/`（含 `SHA256SUMS-portal-access-guard.txt`）。

---

## 0 结论（先数字）

| 项 | 结果 | 判据/证据 |
|---|---|---|
| A 派生 conf | **1 份可部署件，Access 首后端 = `gtk`**（整份 11 个 key，sha256 `7c114d19…abaa`） | `phosh/shell/patches/portal-access-guard-20261228/phosh-portals.conf` |
| A host conf parser | **PASS**：GLib.KeyFile（`groups=['preferred']`）解析成功，`org.freedesktop.impl.portal.Access=gtk;` 首后端 gtk；`gtk.portal` 存在且 `Interfaces` 声明 Access | `A-conf-validate.txt`（rc=0） |
| A host 目标文件存在性/安装回滚演练 | **PASS**：system 与 user 两 scope 演练安装后目标文件存在且 sha 与派生件一致（`7c114d19…`），rollback 后目标 absent；`/usr/share` 原件未触碰 | `A-install-rollback-drill.txt`（install/rollback rc=0） |
| B 补丁应用 | **PASS**：对 pristine 0.59.0 `patch --dry-run -p1` rc=0；应用到 `kernel/cache/build/phosh-059-portal-access` 干净（2 文件 2 hunk） | `B-patch-apply.txt`、patch sha `f7d628c6…aa78` |
| B phosh 0.59.0 aarch64 构建 | **PASS rc=0**：chroot `elden-chroot-build`，meson + ninja **993/993 targets**，`RESULT: PASS`；产物 aarch64 ELF `phosh`，sha256 `c38e850d…8177`，size 10,908,280 B | `build-phosh-059-portal-access.log`、`B-build-binary.txt` |
| B 既有单测/meson test 数字 | **定义 50 个**（`-Dtests=true -Dphoc_tests=disabled`，baseline 同口径）；本轮执行 **2/2 PASS、0 FAIL**（`rotate-button-geometry` 0.04s、`rotation-suggestion` 0.91s） | 同上 build log 末段 |
| B host 自检 | **4/4 断言 PASS**（模型）+ **2/2 PASS**（补丁源树静态）：`busy=TRUE -> (uint32 2, @a{sv} {})` 且无 UnknownMethod；`busy=FALSE -> (uint32 0, @a{sv} {})`；exported 阴性对照 `export_failure ok=0 exported=0`；`export_success ok=1 exported=1` | `B-guard-selftest-model.txt`（rc=0）、`B-guard-selftest-source.txt`（rc=0） |
| 设备侧 | **未部署 / 未上机**（零设备约束；设备现态未改） | 本轮仅 host/chroot |

**一句话**：路径 A 的派生 conf 与安装/回滚命令已落盘且 host 校验全 PASS；路径 B 补丁对 phosh 0.59.0 应用干净、aarch64 chroot 构建 rc=0（993 targets）、2/2 既有单测 PASS、host 自检覆盖 busy 两分支与 exported 阴性对照全 PASS；**两者均未部署到设备、未上机**。

---

## 1 路径 A：派生 `phosh-portals.conf` + 安装/回滚命令

### 1.1 交付物

| 路径 | 说明 | sha256 |
|---|---|---|
| `phosh/shell/patches/portal-access-guard-20261228/phosh-portals.conf` | 可部署派生件（整份；仅 `org.freedesktop.impl.portal.Access=gtk;`，其余与 phosh 0.59.0 自带件同） | `7c114d196622528d061a63ef16dfbd474885d8416ea0c1770ba949fb57ddabaa` |
| `phosh/shell/scripts/portal-access-conf-install.sh` | `validate`（GLib.KeyFile parser + 后端 `.portal` 目标文件存在性）、`install`/`rollback`/`status`（system/user scope，`--root` 可 host 演练，保留安装前备份 `*.pre-portal-access.bak`） | `4f47d0e48e99fd2895a501ce474229a7e39f97c2248ae59500a39617186d1b65` |

> 草稿件 `phosh/shell/drafts/portal-access-guard-20261228/phosh-portals.conf` 未改（sha 与派生件一致 `7c114d19…`）。

### 1.2 部署/回滚命令（设备侧执行，本轮**未执行**）

```sh
# 方案 1：用脚本（在仓库根或任意路径调用；用户级用普通用户执行，system 级需 root）
bash phosh/shell/scripts/portal-access-conf-install.sh validate \
  --conf phosh/shell/patches/portal-access-guard-20261228/phosh-portals.conf \
  --portals-dir /usr/share/xdg-desktop-portal/portals

# 单用户（设备用户 xuqianhui1001；xdp 不做多文件合并，必须整份）
bash phosh/shell/scripts/portal-access-conf-install.sh install --scope user
systemctl --user restart xdg-desktop-portal

# 或全用户
sudo bash phosh/shell/scripts/portal-access-conf-install.sh install --scope system
systemctl --user restart xdg-desktop-portal

# 回滚（删派生件或恢复安装前备份）
bash phosh/shell/scripts/portal-access-conf-install.sh rollback --scope user
# 或： sudo bash phosh/shell/scripts/portal-access-conf-install.sh rollback --scope system
systemctl --user restart xdg-desktop-portal
# 读回：/usr/share 原件未动 ⇒ dpkg -V phosh 应无输出
```

等价手工命令（不依赖脚本）：

```sh
# 安装（系统级）
install -d /etc/xdg-desktop-portal
install -m 0644 phosh/shell/patches/portal-access-guard-20261228/phosh-portals.conf \
  /etc/xdg-desktop-portal/phosh-portals.conf
systemctl --user restart xdg-desktop-portal
# 安装（单用户；$HOME=/home/xuqianhui1001）
install -d ~/.config/xdg-desktop-portal
install -m 0644 phosh/shell/patches/portal-access-guard-20261228/phosh-portals.conf \
  ~/.config/xdg-desktop-portal/phosh-portals.conf
systemctl --user restart xdg-desktop-portal
# 回滚
rm -f /etc/xdg-desktop-portal/phosh-portals.conf
# 或 rm -f ~/.config/xdg-desktop-portal/phosh-portals.conf
systemctl --user restart xdg-desktop-portal
```

### 1.3 host 校验（已跑，rc=0）

- **conf parser PASS**：`GLib.KeyFile.load_from_file()` 解析成功；`groups=['preferred']`；读出 11 个 key，其中 `org.freedesktop.impl.portal.Access=gtk;`；首后端 `gtk`；`default=phrosh;phosh;gtk;`。
- **目标文件存在性 PASS**：host `/usr/share/xdg-desktop-portal/portals/gtk.portal` 存在且 `Interfaces` 含 `org.freedesktop.impl.portal.Access`。host 另有 `gnome-keyring.portal`；`phrosh`/`phosh`/`wlr` 在 host 无对应 `.portal`（仅 NOTE，设备侧由 logs/02、logs/13 证在版包提供）。
- **安装/回滚演练 PASS**：`--root /tmp/...` 系统级与 `HOME=/tmp/fakehome-...` 用户级各 1 轮：install 后目标文件存在、sha=`7c114d19…`，status=MATCH，rollback 后 `absent`。

原始输出：`phosh/reports/artifacts/portal-access-20261228/A-conf-validate.txt`、`A-install-rollback-drill.txt`。

---

## 2 路径 B：phosh 0.59.0 guard/export 补丁构建与自检

### 2.1 交付物

| 路径 | 说明 | sha256 |
|---|---|---|
| `phosh/shell/patches/portal-access-guard-20261228/0001-portal-access-answer-already-open.patch` | 补丁落地件（与草稿件逐字节相同） | `f7d628c6f4b99a8f1a04d136623b5fa64daf92fb322e11783a0364df2d30aa78` |
| `phosh/shell/scripts/portal-access-guard-selftest.sh` | 补丁后 host 自检（模型 + `--source` 静态判据） | `5371a19c288f6e8079609d44d32f8291c312671daf985187a2686f3b7f72a9ab` |
| 已打补丁源树 | `kernel/cache/build/phosh-059-portal-access`（由 0.59.0 源树复制后 `patch -p1`） | `portal-access-manager.c` `dd33e752…e77f`；`portal-request.c` `0f14ddb3…be78` |
| 构建产物（chroot 内） | `/opt/elden/arm64-sid/build-phosh-059-portal-access/build/src/phosh` | `c38e850d1b46dbcb1a52d50a357be5d62b1b868e82855d4a7ec936cf1ea28177` |

> **源树选择说明**：`/opt/elden/arm64-sid/build-phosh-src0580/phosh` 的 `meson.build` 是 `version: '0.58.0'`；本任务要求 phosh 0.59，故选用 0.59.0 源树 `/opt/elden/arm64-sid/build-phosh-baseline/src`（`version: '0.59.0'`；两文件与 0.58.0 源逐字节相同），复制到 `kernel/cache/build/phosh-059-portal-access` 后打补丁。`patch --dry-run` 对 pristine 0.59.0 源 rc=0。

### 2.2 实际构建命令（chroot 唯一入口，无裸 make）

```sh
sudo -n /usr/local/sbin/elden-chroot-build \
  /home/xuqianhui/y700-elden/kernel/cache/build/phosh-059-portal-access \
  --name phosh-059-portal-access \
  --subprojects-from /opt/elden/arm64-sid/build-phosh-baseline/src \
  --test rotation-suggestion --test rotate-button-geometry \
  -- -Dtests=true -Dintrospection=true -Dman=false -Dgtk_doc=false \
     -Dvapi=false -Dbindings-lib=false -Dphoc_tests=disabled
```

结果：meson setup 通过；ninja `993/993` 完成；`1/2 rotate-button-geometry OK 0.04s`、`2/2 rotation-suggestion OK 0.91s`；`Ok: 2 / Fail: 0`；`RESULT: PASS`（rc=0）。产物 `ELF 64-bit LSB pie executable, ARM aarch64`，size 10,908,280 B，sha256 见上。

### 2.3 host 自检（已跑，rc=0）

命令：
```sh
bash phosh/shell/scripts/portal-access-guard-selftest.sh
bash phosh/shell/scripts/portal-access-guard-selftest.sh --source kernel/cache/build/phosh-059-portal-access
```

模型输出（4 条断言全 PASS）：
- `busy=TRUE  (patched: answer 2 ALREADY_OPEN) -> OK reply=(uint32 2, @a{sv} {})`，且无 `UnknownMethod`；
- `busy=FALSE (prompt free: answer 0) -> OK reply=(uint32 0, @a{sv} {})`；
- 阴性对照：`export_failure ok=0 exported=0`（export 失败时 `exported` 保持 FALSE；旧代码会误置 TRUE）；
- 正对照：`export_success ok=1 exported=1`。

静态判据（2 条全 PASS）：guard 分支回 `PORTAL_ACCESS_DIALOG_ALREADY_OPEN(2)` + `return TRUE` 且无 `return FALSE`；`portal-request.c` export 失败分支不含 `exported=TRUE`，`else` 分支置 `exported=TRUE`。

原始输出：`phosh/reports/artifacts/portal-access-20261228/B-guard-selftest-model.txt`、`B-guard-selftest-source.txt`、`B-patch-apply.txt`。

---

## 3 未证实 / 未上机 / 边界 / 残余风险

- **未部署**：派生 conf 未写入设备 `/etc/xdg-desktop-portal/` 或用户 `~/.config/xdg-desktop-portal/`；补丁构建件未替换设备 `/usr/libexec/phosh`（若部署按 AGENTS/PITFALLS #654：`dpkg-divert` + `apt-mark hold`）；均需设备窗与用户批准。
- **未上机**：路径 A 的 gtk 后端 Access 对话框在 phosh 会话/锁屏/灭屏态的可交互性；路径 B 的「并发第二个 AccessDialog 回 2」实机表现；两者端到端相机取流均未上机。
- **未证实**：xdp 1.22.1 在 AccessDialog 成功返回后是否写 `PermissionStore camera`（沿用根因报告边界，本轮无设备/无外网）；设备上 gtk.portal 的 `UseIn=gnome` 在 `phosh-portals.conf` 显式映射下是否会被 xdp 过滤（host parser 只证文件与声明存在，未做 xdp 运行期后端选择；建议部署后按根因报告 §4 共同验证行 1 读回）。
- **未跑全量**：meson 定义 50 个测试（`-Dphoc_tests=disabled`），本轮只跑 2 个既有单测（与 `build-phosh-fork-tests.sh` 同款）；baseline 既有构建的 4 个测试因 qemu/环境失败（PipeWire、glycin bwrap、dbus uid、缺 xmlstarlet），本环境未因此改判。
- **范围**：仅 Access 接口与 phosh 0.59.0；路径 B 只做 guard 回 2 + 导出标记，未加「sender 消失/Request.Close 销毁 prompt」更大改动（沿用根因报告限制；B 单独上仍须让卡住 prompt 消失，或配合 A/C）。

---

## 4 证据清单

| 路径 | 内容 |
|---|---|
| `phosh/reports/artifacts/portal-access-20261228/A-conf-validate.txt` | GLib.KeyFile parser + gtk.portal 目标存在性（rc=0） |
| `phosh/reports/artifacts/portal-access-20261228/A-install-rollback-drill.txt` | host system/user scope install→status→rollback 演练 |
| `phosh/reports/artifacts/portal-access-20261228/B-patch-apply.txt` | patch dry-run rc=0、已应用源 sha、2 文件 diff |
| `phosh/reports/artifacts/portal-access-20261228/build-phosh-059-portal-access.log` | chroot 构建完整可见输出（993 targets、2/2 单测、RESULT: PASS） |
| `phosh/reports/artifacts/portal-access-20261228/B-build-binary.txt` | 产物 file/sha256/size + meson test 摘要 |
| `phosh/reports/artifacts/portal-access-20261228/B-guard-selftest-model.txt` | busy=TRUE/FALSE + exported 阴性对照模型自检 |
| `phosh/reports/artifacts/portal-access-20261228/B-guard-selftest-source.txt` | 已打补丁源树静态判据 |
| `phosh/reports/artifacts/portal-access-20261228/SHA256SUMS-portal-access-guard.txt` | 交付件/产物/证据 sha256 汇总 |
| `phosh/shell/patches/portal-access-guard-20261228/` | 路径 A 派生 conf + 路径 B 补丁落地件 |
| `phosh/shell/scripts/portal-access-conf-install.sh` | 路径 A 校验/安装/回滚/状态脚本 |
| `phosh/shell/scripts/portal-access-guard-selftest.sh` | 路径 B host 自检脚本 |
