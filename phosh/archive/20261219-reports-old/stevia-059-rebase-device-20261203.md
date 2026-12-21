# stevia 0.59 + rebase 补丁集 上机（T93 后半，2026-12-03）

- 件：`out/stevia-059-rebase-20261202/phosh-osk-stevia`（sha256 `0f310307784f674419a0a3f5bd042971a52a2f6fe35ad054e370a06e39c914f0`，2 276 032 B，max GLIBC 2.34）
- 安装：`dpkg-divert --package elden-stevia-059-override --divert /usr/bin/phosh-osk-stevia.dpkg-dist --rename` + `apt-mark hold phosh-osk-stevia`（PITFALLS #654 两层防护）
- 回滚件：`/usr/bin/phosh-osk-stevia.dpkg-dist` = `23b83b5b4c47e5d8aeda6a0e056eb4a0719eafda0e798a51e0595a94bf732e73`（forky 0.59.0-1 原件）

## 1 安装读数

```console
$ sha256sum /usr/bin/phosh-osk-stevia /usr/bin/phosh-osk-stevia.dpkg-dist
0f310307784f674419a0a3f5bd042971a52a2f6fe35ad054e370a06e39c914f0  /usr/bin/phosh-osk-stevia      ← 自编件
23b83b5b4c47e5d8aeda6a0e056eb4a0719eafda0e798a51e0595a94bf732e73  /usr/bin/phosh-osk-stevia.dpkg-dist
$ strings /usr/bin/phosh-osk-stevia | grep -c …
POS_BACKSPACE_VIA_IM: 1   on_keypad_layout_menu_requested: 5   purpose_wants_keypad: 1
```

## 2 判据（会话重启后跑不起来 ⇒ **C1–C9 未取得**）

重启会话（`systemctl restart greetd`）后：

```console
$ journalctl -b -o cat | grep -i stevia | tail -3
/usr/bin/phosh-osk-stevia: error while loading shared libraries:
    libgnome-desktop-3.so.20: cannot open shared object file: No such file or directory
mobi.phosh.OSK.service: Main process exited, code=exited, status=127/n/a
mobi.phosh.OSK.service: Failed with result 'start-limit-hit'.
```

- 真因同 phoc 件：件 `NEEDED` 要 `libgnome-desktop-3.so.20`，设备 forky 只有 `.so.21`
  （sysroot `out/sysroot-sid-arm64` 的 gnome-desktop 仍是 trixie 44.x）。见 `archive/20261219-reports-old/phoc-059-rebase-device-20261203.md` §3。
- 侧证（不改件、只给库）：`LD_LIBRARY_PATH=<trixie 44.3 .so.20 目录> /tmp/stevia-059 --version` → `Stevia 0.59.0` ⇒ **唯一缺件就是这把库**，
  二进制本身、GLIBC 版本（max 2.34 ≤ 设备 2.43）都没问题。
- **没有采用**把 trixie `libgnome-desktop-3.so.20` 塞进私有目录的绕法（会同时影响 phoc，且把 ABI 债藏起来）；正解 = 重编（lane H5）。

## 3 回滚（已执行，设备已恢复）

```console
$ apt-mark unhold phosh-osk-stevia
$ rm -f /usr/bin/phosh-osk-stevia
$ dpkg-divert --package elden-stevia-059-override --divert /usr/bin/phosh-osk-stevia.dpkg-dist --rename --remove /usr/bin/phosh-osk-stevia
$ sha256sum /usr/bin/phosh-osk-stevia   → 23b83b5b…（原件；dpkg-divert --list 里 stevia 计数 0）
$ systemctl --user reset-failed mobi.phosh.OSK.service && systemctl --user start mobi.phosh.OSK.service
$ ps -eo comm | grep -c stevi            → 1
```

## 4 下一步

- 等 lane H5 出 `NEEDED = libgnome-desktop-3.so.21` 的新件；到位后按本文 §1 同一流程装，再跑 `scripts/ime-single-stack.sh --check`（C1–C9）与 H1/H2（需真人）。
- 本轮 `versions/local-bins.tsv` 的 stevia 行已撤回（回滚后无 divert 可登记）。
数据面说明：数据面（/usr/share/phosh-osk-stevia/{layouts.json,completers}）本轮沿用包内件，未随二进制下发 —— 与 L2 报告的「数据面风险」一致，重编后仍按此口径（补丁 07 的 zh_CN.mo 已在二进制内，不依赖数据面）。

## 5 第二轮上机（lane H5 重编件，2026-12-03 06:2x）—— ✅ 通过

- 新件：`out/stevia-059-rebase-20261202/phosh-osk-stevia` = `e473ceefefaf77137cc2c48adee24707b73b833b3f963f2daf893a236d547c6b`（`NEEDED` = `libgnome-desktop-3.so.21`）。
- 安装（同一 divert 名 `elden-stevia-059-override` + hold）+ 会话重启后：`mobi.phosh.OSK.service` = `active`，`ps -eo comm | grep -c stevi` = 1。
- `bash scripts/ime-single-stack.sh --check`（宿主跑，走 ssh）：

```
OK  C1 screen-keyboard-enabled=true（system-db 已锁）
OK  C2 Completers default=pipe；Pipe command=/usr/local/bin/elden-pinyin-completer（存在且可执行）
SKIP C3 0.59 无 Completers.Rime schema ⇒ N/A（不计 FAIL）
OK  C4 fcitx5 未运行、未自启        OK  C5 指示器/focusd 未运行
OK  C6 应用网格 'Fcitx 5' 已 NoDisplay
OK  C7 osk-stevia 在跑（pid=28083）、持有 sm.puri.OSK0、本 boot 无 'Input method unavailable'
OK  C8 每键震动链在位（lfb 触发符在、default.json 主题在、event2 在）
OK  C9 每页候选数已抬（ELDEN_PINYIN_LIMIT=20）
结果: 单栈成立（FAIL=0 SKIP=1）
```

- **顺带修掉 C8 的一个假红**：`scripts/ime-single-stack.sh` 里 C8 读的是 `/usr/local/bin/phosh-osk-stevia`（forky 迁移后该路径已不存在）⇒ 恒 0。
  改成 `command -v phosh-osk-stevia`（回退 `/usr/bin/…`）。
- 未做：C 类以外的人手项（H1 中文/Rime 布局切换与候选条、H2 数字键盘布局菜单）需真人；C8 的「震动手感」也是人工判据。
