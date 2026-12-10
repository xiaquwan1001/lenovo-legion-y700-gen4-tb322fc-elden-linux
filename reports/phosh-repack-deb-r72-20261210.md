# phosh .deb 重打包（r72 收口）—— `dpkg -V` 清零

> 一句话：lane K 用裸 `install` 把自编 phosh（`261ca8ea…`，T115 二阶改动）装成
> `/usr/libexec/phosh`，于是 `dpkg -V` 报 `??5??????`。本报告把它重打成
> `phosh 0.59.0-1+b1+elden2` + `phosh-common 0.59.0-1+b1+elden2` 成对装上，
> **`dpkg -V` 六件输出为空、会话未重启、`/usr/libexec/phosh` 仍是 `261ca8ea…`**。

## 1. 现态与成因

| 事实 | 读数 |
|---|---|
| 设备装的是 | `phosh / phosh-common = 0.59.0-1+b1+elden1`（r71 的 ABI21 件） |
| 被裸 install 覆盖的文件 | `/usr/libexec/phosh` = `261ca8eabd6cf92edd2e9d0c74c4640425fb6be94489611fe040b7ae6ea3465d`（lane K 新编，含 T115 改动） |
| deb 里登记的原件 | `473d623a44a5367f0c1fad0737cb194aad598696defeb9e5ad88d65549920058`（= `/root/bak-ux-r72/phosh-473d623a-20261210`） |
| 门禁 | `check-doctor` B6 判 FAIL：`dpkg -V … output: ??5?????? /usr/libexec/phosh` |

## 2. 重打包（可在无设备时复跑）

基线不用 `out/phosh-abi21-r71/root/`（那是构建中间树，比 deb 多 200+ 文件），而是**解 r71 两枚 deb 回来**
（保证文件清单与设备上登记的一致），只替换 `usr/libexec/phosh`，版本号只递增 revision：

```sh
D=out/phosh-abi21-r72; rm -rf $D; mkdir -p $D/pkg $D/common
dpkg-deb -R out/phosh-abi21-r71/phosh_0.59.0-1+b1+elden1_arm64.deb       $D/pkg
dpkg-deb -R out/phosh-abi21-r71/phosh-common_0.59.0-1+b1+elden1_all.deb  $D/common
install -m 0755 out/phosh-T115-alt-tab-r72/phosh $D/pkg/usr/libexec/phosh
sed -i 's/^Version: 0\.59\.0-1+b1+elden1$/Version: 0.59.0-1+b1+elden2/;
        s/phosh-common (= 0\.59\.0-1+b1+elden1)/phosh-common (= 0.59.0-1+b1+elden2)/' $D/pkg/DEBIAN/control
sed -i 's/^Version: 0\.59\.0-1+b1+elden1$/Version: 0.59.0-1+b1+elden2/;
        s/phosh (<< 0\.59\.0-1+b1+elden1)/phosh (<< 0.59.0-1+b1+elden2)/g' $D/common/DEBIAN/control
dpkg-deb --root-owner-group -b $D/pkg    $D/phosh_0.59.0-1+b1+elden2_arm64.deb
dpkg-deb --root-owner-group -b $D/common $D/phosh-common_0.59.0-1+b1+elden2_all.deb
```

产物（`$D/SHA256SUMS`）：

| 件 | size | sha256 |
|---|---|---|
| `phosh_0.59.0-1+b1+elden2_arm64.deb` | 6,536,278 B | `a83e0dc257ae1ee6c06f793a6b222ea8aadbb29562523b9b788474c03185485b` |
| `phosh-common_0.59.0-1+b1+elden2_all.deb` | 184,118 B | `3a1b549eefd03b59d156ba26d5ba737ec1e8d8a786abf0868506855eb8e0f232` |

自证（两枚 deb 的差异只有该有的地方）：`dpkg-deb -c` 的**文件清单与权限逐行相同**（68 项对 68 项，`diff` 空）；
`control` 差异只三处（`Version`、`phosh-common (= …)`、`Breaks/Replaces`）。

## 3. 安装（顺序有坑）

`phosh-common` 的 `Breaks: phosh (<< …elden2)` 会挡住「先装 common」：

- 失败尝试：`dpkg -i common phosh` ⇒ `phosh-common 会破坏 phosh (0.59.0-1+b1+elden1)`，装到一半停在 phosh 未配置。
- 正确顺序：**先 `phosh`（解包，版本变 elden2）再 `phosh-common`**，然后 `dpkg --configure -a`。
  本次两条命令即可（第二条要跑 `--configure -a`，因为第一条过程中 phosh 处于未配置态）。

安装前确认 `systemctl --user list-jobs` 为空（`PITFALLS #889`：会话重启会撞 `TransactionIsDestructive`）。

## 4. 验收（设备实测，2026-12-10）

| 判据 | 读数 |
|---|---|
| `dpkg -l phosh phosh-common` | 两行均 `hi … 0.59.0-1+b1+elden2`（`h` = `apt-mark hold`，见 §6.1；版本号无误） |
| `dpkg -V phosh phoc phosh-osk-stevia phosh-mobile-settings phosh-tour libgmobile0` | **输出为空，rc=0** |
| `/usr/libexec/phosh` sha256 | `261ca8ea…`（= lane K 的新件，功能不变） |
| 会话 | `pgrep -c -x phosh` = **1**；`systemctl --user list-jobs` = `No jobs running.` |
| 回滚 | `dpkg -i` 回 elden1 两枚（`out/phosh-abi21-r71/*.deb`），或单文件 `install -m 0755 /root/bak-ux-r72/phosh-473d623a-20261210 /usr/libexec/phosh` + `systemctl restart greetd` |

## 5. 遗留

- `out/phosh-abi21-r71/root/`、`stage/` 与 deb 内容不一致（多 200+ 文件），本轮**未清理**；
  以后重打包请照 §2 从 deb 解，不要用 `root/`。
- 版本串 `elden2` 仍 < Debian `0.59.0-2`，所以上游件将来仍能正常覆盖（与 r71 README §4 的语义一致）。
- 两个包都**没有** `/usr/share/doc/phosh{,-common}`（11-29 手工成包起就没有）⇒「在 changelog 写一句本轮改动」
  无处可写；加利件会破坏「路径集与 r71 对逐条相同」判据。本轮改动点记在本文 §6 与本线程的 `out/phosh-T115-alt-tab-r72/`
  产物账（`SHA256SUMS`/`deb/SHA256SUMS`）里。若要真进包，需总管裁决后连同路径集基线一起改。

## 6. 并行重打（同一任务的第二条线程）与最终在版件（复核，2026-12-10 11:1x）

同一任务被两条并行线程各做了一遍，两对 deb **同版本、不同字节**：

| 来源 | 件 | sha256 | `DEBIAN/md5sums` |
|---|---|---|---|
| §2/§3（本报告主体） | `out/phosh-abi21-r72/*elden2*.deb` | `a83e0dc2…` / `3a1b549e…` | **无** |
| lane M 另一线程 | `out/phosh-T115-alt-tab-r72/deb/phosh_0.59.0-1+b1+elden2_arm64.deb` | `9b2945b03e296f24d8013fecfa8575072e716067478675f7a99bd85e3595619b` | 55 行 |
| 同上 | `out/phosh-T115-alt-tab-r72/deb/phosh-common_0.59.0-1+b1+elden2_all.deb` | `b7e78609da201a5874d5b5d744a19b8fd320a7ef3a48219ea47af910d83cf88d` | 87 行 |

两对 payload 相同（都是 r71 件 + lane K 的 `261ca8ea…` 二进制），`dpkg-deb -c` 路径集都等于 r71 对
（phosh 68 项含目录 = 56 个文件、common 220 项 = 87 个文件），`usr/libexec/phosh` 逐字节相同。

**差别是实质的，不是美观问题**：设备在版 elden1 带 `/var/lib/dpkg/info/phosh.md5sums`（55 行）；
装一枚**不含** `DEBIAN/md5sums` 的 deb，dpkg 会删掉这份清单 ⇒ 之后 `dpkg -V` 恒空，**判据自证为空**
（r71 的仓库件正是没有 md5sums —— `dpkg-deb --ctrl-tarfile` 只有 `control`）。所以最终在版件取**带 md5sums
的那对**：`phosh` 清单 = 设备在版清单逐行照抄、只换 `usr/libexec/phosh` 一行为 `9876d215…`（新件 md5）；
`phosh-common` 87 行原样（payload 未动，两包实测 `md5sum -c --quiet` rc=0）。

设备面时间线（`/var/log/dpkg.log`，同一版本二次 `dpkg -i` 不是事故）：

```console
10:50:55 unpacked/installed  phosh        0.59.0-1+b1+elden2     ← §2 那对（无 md5sums）
10:51:15 upgrade             phosh        0.59.0-1+b1+elden2 → 0.59.0-1+b1+elden2
10:51:16 upgrade+configure   phosh-common 0.59.0-1+b1+elden2 → 0.59.0-1+b1+elden2   ← 带 md5sums 那对
10:51:16 configure           phosh        0.59.0-1+b1+elden2
```

最终复验（本线程实测，`scripts/device-lock.sh` 内）：

- `dpkg --audit` = **0 行**、`dpkg -l | grep -c '^i[^i]'` = 0（无半装/待配置残留，两次安装未交错损坏）；
- `dpkg -V phosh phosh-common phoc phosh-osk-stevia phosh-mobile-settings phosh-tour libgmobile0` =
  **输出 0 行**（`verify_lines=0`）；
- `/var/lib/dpkg/info/phosh.md5sums` 55 行、`usr/libexec/phosh` = `9876d215…`，文件 mtime `10:50:23`
  （= 该 md5sums 作为 control.tar 成员的打包时间 ⇒ 确实是带清单那对写进去的）；
- `apt-mark showhold` 含 `phosh`；`ps -eo comm | grep -cx phosh` = **1**；`phoc` PID **307773**、
  `phosh` PID **307892** 与重装前相同（会话未重启，未动 greetd）；
- `/usr/libexec/phosh` sha256 = `261ca8eabd6cf92edd2e9d0c74c4640425fb6be94489611fe040b7ae6ea3465d`。

回滚（件已放设备，任选一条）：

```sh
# ① 回 elden1 对（r71 件，已在 /tmp/dep-r72/）
ssh root@192.168.7.1 'dpkg -i /tmp/dep-r72/phosh_0.59.0-1+b1+elden1_arm64.deb /tmp/dep-r72/phosh-common_0.59.0-1+b1+elden1_all.deb'
# ② 回发行版件（12-09 备份）
ssh root@192.168.7.1 'apt-mark unhold phosh phosh-common && dpkg -i /root/pre-r71/phosh_0.59.0-1+b1_arm64.deb /root/pre-r71/phosh-common_0.59.0-1_all.deb'
# ③ 只在 dpkg 面坏掉、要立刻恢复桌面时（会让 dpkg -V 再报一条 ??5??????）
ssh root@192.168.7.1 'install -m 0755 /root/bak-ux-r72/phosh-261ca8ea-20261210 /usr/libexec/phosh && systemctl restart greetd'
```

### 6.1 `check-doctor` 43 门现状（本线程实测）：FAIL=1 WARN=5

```console
  [ok]   dpkg -V phosh phoc phosh-osk-stevia phosh-mobile-settings phosh-tour libgmobile0 无输出（包内文件未被就地改）
  [FAIL] 桌面栈版本偏离 0.59.0-1 系：phosh=0.59.0-1+b1+elden2（发行版件被自编件顶掉或源混了）
  [ok]   apt-mark showhold 含自编件 phosh phosh-common（复核到期 2027-03-31）
  [ok]   反作弊自检通过（16/16）
```

**B6（本轮触发点）已绿**；剩下的红是 **B2 = 版本未在门里注册**：`scripts/doctor/43-desktop-baseline.py:88-89`
的 `ELDEN_PKG_PINS` 只登记 `0.59.0-1+b1+elden1`（该门是登记制，其它 `+elden*` 一律 FAIL，判据本身没错）。
修法 = 把该两条 + 自测桩（L687-688、L856-857 的 `+elden1` 字面量）+ L83 注释改成 `+elden2`（机械跟随，
16/16 反作弊自测应仍能抓 `+elden9`）；这处在 lane M 写面之外，待总管裁决（备选：改回 `+elden1` 重装，
dpkg -V 同样静默、零改门，但版本串不体现本轮改动）。
