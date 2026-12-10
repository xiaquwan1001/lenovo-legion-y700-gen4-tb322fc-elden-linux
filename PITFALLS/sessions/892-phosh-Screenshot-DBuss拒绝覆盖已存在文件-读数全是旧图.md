## #892 phosh 的 Screenshot D-Bus 方法**拒绝覆盖已存在文件**：只看返回假的 `false` 不看文件，读数全是上一轮的旧图

**症状（2026-12-10 第七十三轮，T115 二阶真机探针实测）**

- 探针脚本对 `org.gnome.Shell.Screenshot.Screenshot` 传固定文件名（`/tmp/t115probe-base.png` …）反复截图，
  打印的「平均亮度」与 sha256 **四次完全一致**，据此连判 4 条 FAIL（和解锁失败、点不出抽屉）。
- 真实原因不在被测代码：`journalctl -t phosh` 里明写
  `Failed to create screenshot /tmp/t115probe-base.png: 打开文件"…"出错：文件已存在` ——
  `gdbus call` 仍打印 `(false, '…')` 就结束了，**文件保持上一轮内容**；`identify`/`sha256sum` 读的是旧图。
- 第一次跑时那张旧图恰好是**锁屏**（时钟页），于是后续每一轮都被读成「还是锁屏」⇒ 连锁误判
  「解锁失败 → 画面没变 → 步进没发生」。

**判据（30 秒内认出来）**

- 多张不同时刻的截图 **sha256 相同**（时钟分辨率只有分钟级，跨分钟不该相同）⇒ 先怀疑文件没被写。
- `journalctl -t phosh | grep -i screenshot` 出现 `Failed to create screenshot … 文件已存在`。
- 截图方法返回 `false` 时**必须**同时核文件 mtime：`stat -c '%y %s' <file>`。

**处置**

- 截图前 `rm -f`，或每次用唯一文件名（本轮探针 = `/<prefix>-$(date +%H%M%S)-<name>.png`）。
- 探针脚本把「截图失败」当**硬错误**：返回 `false` 直接判 FAIL，不拿旧文件当读数（`scripts/t115-alt-tab-probe.sh`）。

**预防**

- 任何「跑命令 + 读文件」的证据链，先证**文件是这次写的**（mtime/sha 变化），再读内容；
  与 `criterion-self-proof` 的「夹具/读数可能陈旧」同一类。
- 探针类脚本第一版就该打印文件的 mtime+sha，而不是只打印内容摘要。
