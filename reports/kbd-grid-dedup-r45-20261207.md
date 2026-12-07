# 键盘设置网格去重「落到设备」+ §23⑤ 现判 — 第四十五轮 lane a（2026-12-07）

> 背景：`T77` 的未做小项 = 「应用网格重复两份『键盘设置』（删旧份或 NoDisplay，并改 `deploy §23` 判据为只有一份）」。
> 仓内 2026-12-01 已把 v0 `.desktop` 置 `NoDisplay=true`、`§23⑤` 判据也已写好 —— **但设备上那份从未更新**，
> 网格里仍是两个同名图标。本轮把它真正落到设备，并用 §23⑤ 的同一段程序现判。

## 1. 结论（put 前后 + 现判）

| 项 | 修前（设备） | 修后（设备） |
|---|---|---|
| `/usr/share/applications/elden-keyboard-settings.desktop` sha256 | `916273cb7b1e…` | `db82cfd7b419…`（= 仓内 `packaging/elden-userland/files/…`） |
| 该件 `NoDisplay` | `false` | **`true`** |
| `/usr/local/share/applications/elden-kbd-settings.desktop` sha256 | `1e7ba287200f…` | `1e7ba287200f…`（= 仓内 `extra/…`，未变） |
| `§23⑤` 判据（`KBD_GRID_PROG`） | 2 条 `VISIBLE`（两份都叫「键盘设置」） | **1 条**：`VISIBLE 键盘设置 /usr/local/share/applications/elden-kbd-settings.desktop` |
| `deploy-desktop-shell.sh --check` §23 | — | `ok 应用网格「键盘设置」可见条目唯一（可见 1 个：…/elden-kbd-settings.desktop）` |

根因：`NoDisplay=true` 那次改动只进了仓（`606c07b2bb`），设备侧靠重跑 `deploy-desktop-shell.sh` 才会 put；
此后没重跑过 ⇒ 仓/设备漂移。**不是**判据缺失（§23⑤ 早就在门上）。

## 2. 命令与原始读数

```bash
# 修前：设备两份都 NoDisplay=false，v0 sha 与仓内不同
scripts/device-ctl ssh 'sha256sum /usr/share/applications/elden-keyboard-settings.desktop …; grep -H "^NoDisplay" …'
# 916273cb7b1e85fb75b5475884e9cf162d6b2a5c91240bc96ea860fdbf9125e4  /usr/share/applications/elden-keyboard-settings.desktop
# /usr/share/applications/elden-keyboard-settings.desktop:NoDisplay=false
# /usr/local/share/applications/elden-kbd-settings.desktop:NoDisplay=false
# 仓内：db82cfd7b419e166586e929aa97aa4366230f78596e2da0b24d7415d895c4d2c  packaging/…/elden-keyboard-settings.desktop

# 修：device-ctl put（两侧 sha256 对齐 + 原子 mv，#800 防呆）
scripts/device-ctl put packaging/elden-userland/files/usr/share/applications/elden-keyboard-settings.desktop \
  /usr/share/applications/elden-keyboard-settings.desktop --mode 644
# put: … sha=db82cfd7b419e166586e929aa97aa4366230f78596e2da0b24d7415d895c4d2c size=658

# 修后现判（与 deploy §23⑤ 同一段程序，不是另写一套）
scripts/device-ctl ssh '<KBD_GRID_PROG 等价循环>'
# VISIBLE	键盘设置	/usr/local/share/applications/elden-kbd-settings.desktop
```

**负控（证明判据会红）**：把 v0 临时改回 `NoDisplay=false` 再 put 上机 ⇒ 同段程序输出 **2 条** `VISIBLE`
（`/usr/share/applications/elden-keyboard-settings.desktop` + `/usr/local/share/applications/elden-kbd-settings.desktop`）；
随后用仓内原件再 put 复原，`VISIBLE` 回到 1 条、sha 回到 `db82cfd7…`。

```
[same loop against the mutated copy]
VISIBLE	键盘设置	/usr/share/applications/elden-keyboard-settings.desktop
VISIBLE	键盘设置	/usr/local/share/applications/elden-kbd-settings.desktop

[restore]
put: … sha=db82cfd7b419e166586e929aa97aa4366230f78596e2da0b24d7415d895c4d2c size=658
VISIBLE	键盘设置	/usr/local/share/applications/elden-kbd-settings.desktop
```

证据：`out/kbd-grid-r45/{before.txt,repo-sha.txt,put.txt,after.txt,grid.txt,negcontrol.txt}`、
`deploy --check` 全量日志 `/tmp/deploy-check-r45.log`（§23 段第 98–104 行）。

## 3. 同趟发现的另外 3 条漂移（**本轮不改**，记成下轮候选）

`deploy-desktop-shell.sh --check` 整体 **rc=1**，除本轮修掉的 §23 外还有 3 条 MISS（都与本轮无关，属存量）：

| # | 读数 | 初判 |
|---|---|---|
| D1 | `MISS phosh-osk-stub`（§ 包清单） | 设备已随 phosh 全量对齐走 stevia（`phosh-osk-stevia`），脚本 PKGS 清单可能过期 |
| D2 | `MISS 设备上 --selftest 红 ⇒ 看 /tmp/voice-st.log`（§22 语音输入） | STT 件（whisper-cli/模型）不在位，属已知环境门 |
| D3 | `MISS phosh-mobile-settings 版本 0.59.0-1（期望 0.55.0-elden1）⇒ 重跑本脚本`（§24） | **设备比脚本期望新**（0.59.0-1 是官方包，符合 T88「对齐发行版全量包」裁决）⇒ 门期望值过期，不是设备坏 |

⇒ 下轮候选：把 D1/D3 的期望值按现态改成「官方包版本或 ≥X」并同样加阴性对照；D2 需人给模型/授权，留 HUMAN 口径。

## 4. 回退

设备：`scripts/device-ctl put` 旧的 `NoDisplay=false` 件回去（sha `916273cb…` 可从 `git show 606c07b2bb^:…` 取；或直接把该件删掉让 §16 判 MISS）。
仓内：本轮未改仓内 `.desktop`，无仓侧回退。
