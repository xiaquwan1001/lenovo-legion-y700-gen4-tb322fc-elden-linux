# #913 droidloom 升级在 `apply:install` 中途设备复位 ⇒ 7 个 `/usr/bin/droidloom*` 留成 0 字节；旧回滚只备 3 件 ⇒ 「回滚成功」但 cell 仍起不来

**日期**：2026-12-12（第八十九轮，droidloom 61→64 升级）

## 症状

- **设备侧 `scripts/droidloom-64-upgrade.sh --apply` 在 `phase=apply:install` 之后**没有任何后续 phase 行**，宿主侧 `ssh` 会话静默挂住 23 分钟（宿主侧命令 `tail` 无新输出）。**
- **设备上 `droidloom.service` = `failed (start-limit-hit)`，`droidloomd.service` = inactive，`adb` 无设备，但 `/usr/share/droidloom/package.json` 已是 `"release": 64`。**
- **`/usr/bin/droidloomd`、`droidloom-wayland`、`droidloom-supervisor`、`droidloom-audio`、`droidloomctl`、`droidloom-devices`、`droidloom-gpu-server` **全部 0 字节**（sha 全是 `e3b0c442…` = 空文件）。**
- **`systemctl --user -M xuqianhui1001@ status droidloom.service` 里 `droidloomctl` 报 **`Exec format error`**（0 字节文件被 exec）。**

## 根因（两条，缺一不会这么惨）

- **设备在 install 中途复位**：`/proc/sys/kernel/random/boot_id` 已变、`uptime` 只有 24 min ⇒ 升级开始（17:47:50）后约 1 分钟设备重启过。`install -m755` 只落了目录项，数据块没落盘 ⇒ 目标件 0 字节。属本机既有 abrupt-reset 家族（见 `reports/dpu-hang-evidence-20261212.md` §1）。
- **回滚只备 7 件**：`backup_all()` 的名单 = `$HOST_BINS`（droidloomd / droidloom-wayland / droidloom-supervisor）+ `droidloom-package-helper` + `droidloom-applications` + `droidloom-doctor`；而 `install_new()` 会用 64 runtime 包的 **`/usr/bin/*` 全量**覆盖 ⇒ `droidloom-audio` / `droidloomctl` / `droidloom-devices` / `droidloom-gpu-server` **没有备份**，`--rollback` 只能恢复 7 件里的 3 件，剩下 4 件仍是 0 字节 ⇒ 回滚后的判据 1/2/5/6 全 FAIL（`droidloomctl` 都 exec 不了）。

## 判据（复现式）

```sh
# ① 复位证据（不是猜的）
cat /proc/sys/kernel/random/boot_id          # 与 phase log 里的 boot_id 不同 ⇒ 中途重启过
uptime                                        # 24 min << 升级开始时刻
tail -3 /root/droidloom-64-phase.log          # 最后一行 phase=apply:install
# ② 坏件证据
for f in /usr/bin/droidloom*; do printf "%10s %s\n" "$(stat -c %s "$f")" "$f"; done
# ③ 回滚缺口证据（备份目录里没有这 4 件）
ls /root/droidloom-backup-64-*/ | grep -cE 'droidloom-(audio|ctl|devices|gpu-server)'
```

## 修复（已落 `scripts/droidloom-64-upgrade.sh`）

- **`backup_all()`：在原有 7 件名单之后，**再把 `$BIN/droidloom*` 全量收进备份**（已有同名件不重复拷）。**
- **`rollback()`：恢复完原 7 件后，**遍历 `$BACKUP/droidloom*`** 一律 `cp -a` 回 `$BIN`（跳过 `SHA256SUMS`）。**
- **`install_new()`：装完 `$PKG_DIR/runtime/usr/bin/*` 后**立刻做非空不变量**（`[ -s "$BIN/$b" ] || die`），把「静默 0 字节」变成「当场 die ⇒ 走自动回滚」。**

`sh -n` + `--selftest`（13/13）已复跑绿。

## 人工恢复配方（这次实际走的）

```sh
# 1) 用脚本回滚（恢复 runtime/images/package.json/cell.json + 3 件宿主件）
scp scripts/droidloom-64-upgrade.sh root@192.168.7.1:/tmp/ && \
  ssh root@192.168.7.1 'sh /tmp/droidloom-64-upgrade.sh --rollback'
# 2) 回滚缺口：从 61 代 runtime 包单独取 4 件（本机缓存 ~/.cache/pi-tmp/dl61/）
for f in droidloom-audio droidloomctl droidloom-devices droidloom-gpu-server; do
  tar --zstd -xf droidloom-runtime-0.1.0-61-aarch64.pkg.tar.zst usr/bin/$f
  scp usr/bin/$f root@192.168.7.1:/tmp/$f.new
  ssh root@192.168.7.1 "install -m755 -o root -g root /tmp/$f.new /usr/bin/$f"
done
# 3) 起两层服务（droidloomd 是 **system** unit，cell 是 user unit）
ssh root@192.168.7.1 'systemctl start droidloomd.service; \
  systemctl --user -M xuqianhui1001@ reset-failed droidloom.service; \
  systemctl --user -M xuqianhui1001@ start droidloom.service'
# 4) 判据 = 20 s 内 ready：journalctl -b | grep -c 'Android is ready' ≥1 且 adb 见 10.177.0.2:5555
```

恢复后实测：`release=61`、`systemctl --failed`=0、`service list`=275、`am start -W` `Status: ok`/153 ms、相机 1 台、DRM 0/50、传感器 `devInitCheck : -19`（与升级前一致）。

## 教训（可迁移）

- **升级脚本的「回滚完备性」要按「安装写入面」算，不按「宿主件名单」算**：只要 install 循环会写某个目录，备份就必须覆盖该目录的全部被写目标。
- **回滚后判据 FAIL 不是「回滚失败」，可能是「回滚不完整」** —— 先逐件比大小/sha，再看服务日志里的 `Exec format error`。
- **设备复位是常态风险（N11 家族）**：任何多次写的安装步骤都要能在「写到一半断电」后自证（非空不变量 + 幂等重装）。
