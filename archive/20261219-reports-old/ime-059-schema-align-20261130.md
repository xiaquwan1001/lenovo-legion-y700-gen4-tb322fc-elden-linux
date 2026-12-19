# 工单 U：IME 判据与 stevia 0.59 schema 对齐（2026-11-30）

> 范围：`scripts/ime-single-stack.sh` 的 C2/C3 判据 + `packaging/keyboard-settings/elden-keyboard-settings.py`
> （及**实际部署件** `packaging/elden-userland/files/usr/local/bin/elden-keyboard-settings`，见 §5）。
> 未 commit、未改 deploy 脚本、未装包、未在设备上写任何 gsettings（全部 `--check` 只读）。
> 依据：`patches-userland/stevia-059-20261129/README.md` §4/§5（C2/C3 预判）、`TASKS/next/T58.md`（§14 同批待改）。

## 1. 设备 schema 现查（实测，先查再改）

`scripts/device-ctl ssh 'gsettings list-schemas | grep -i phosh.osk'`：

```
mobi.phosh.osk
mobi.phosh.osk.Completers
mobi.phosh.osk.Completers.Pipe
mobi.phosh.osk.EmojiPicker
mobi.phosh.osk.Terminal
sm.puri.phosh.osk
sm.puri.phosh.osk.Completers
sm.puri.phosh.osk.Completers.Pipe
sm.puri.phosh.osk.Completers.Rime
sm.puri.phosh.osk.EmojiPicker
sm.puri.phosh.osk.Terminal
```

**结论（与工单假设不同，必须按此实现）**：

1. **旧名 `sm.puri.phosh.osk.*` 在设备上仍然存在**（`phosh-osk-stub` 0.46 包仍装着，schema 文件在
   `/usr/share/glib-2.0/schemas`），而且**只有旧名带 `Completers.Rime`**（键 `schema`/`shared-data`/`user-data`）。
2. 新名 `mobi.phosh.osk.Completers`（`/usr/local/share/glib-2.0/schemas/mobi.phosh.osk.gschema.xml`）键只有
   `auto-space`/`default`/`sources`；`mobi.phosh.osk.Completers.Pipe` 只有 `command`；**确无 `Completers.Rime`**。
3. 所以「0.59 无 Rime schema」必须按 **`mobi.phosh.osk.Completers.Rime` 这一个全名**探测 —— 若写成
   `gsettings list-schemas | grep -i phosh.osk.Rime`，旧名会命中并让判据误判成「有 Rime」。
   实测探针：`gsettings list-schemas | grep -c mobi.phosh.osk.Completers.Rime` = **0**（rc=1）。
4. 会话用户（1001）两侧当前值：
   - `mobi.phosh.osk.Completers default` = `'pipe'`（**小写**，`pos-completer-manager.c` 只认 `"pipe"`）
   - `mobi.phosh.osk.Completers.Pipe command` = `'/usr/local/bin/elden-pinyin-completer'`
   - `sm.puri.phosh.osk.Completers.Rime user-data` = `'/home/xuqianhui1001/.local/share/rime'`（旧名侧早配好，0.59 用不到）
   - 根用户 dconf 里 `Pipe command` 曾是 `'cat'`（判据因此不能假设「值一定是绝对路径脚本」）。

## 2. `scripts/ime-single-stack.sh`

### 2.1 schema 名：`sm.puri.phosh.osk` → `mobi.phosh.osk`

本文件在上一轮（T66 升 0.59）已由 `sed` 完成改名，本轮 `grep -n 'sm\.puri\.phosh\.osk' scripts/ime-single-stack.sh`
**0 命中**（标题行/schema 读取/写入全部是 `mobi.phosh.osk.*`）。本轮未再改名字，只改判据语义（§2.2）。

| 位置 | before（0.46 期） | after（本文件现值） |
|---|---|---|
| C2 读 | `gsettings get sm.puri.phosh.osk.Completers default` | `gsettings get mobi.phosh.osk.Completers default` |
| C2 写（--apply） | `set sm.puri.phosh.osk.Completers default 'rime'` | `set mobi.phosh.osk.Completers default 'pipe'` |
| C3 读 | `get sm.puri.phosh.osk.Completers.Rime user-data` | `get mobi.phosh.osk.Completers.Rime user-data`（**schema 在才读**） |

### 2.2 C2：保持「候选后端在位」语义，按 0.59 分叉

before（0.46 口径，硬编码 rime）：

```sh
COMP=$(as_user "gsettings get sm.puri.phosh.osk.Completers default" | tr -d "'")
case "$COMP" in
	*rime*) ok "C2 Completers default=$COMP" ;;
	*) ... no "C2 Completers default=... （应为 rime）" ...
esac
```

after（不硬编码版本号，只看本机 schema 现态）：

```sh
HAS_RIME=$(cnt "gsettings list-schemas 2>/dev/null | grep -qx mobi.phosh.osk.Completers.Rime && echo yes || echo no")
COMP=$(as_user "gsettings get mobi.phosh.osk.Completers default" | tr -d "'\"" | tr '[:upper:]' '[:lower:]')
PCMD=$(as_user "gsettings get mobi.phosh.osk.Completers.Pipe command" | tr -d "'\"")
PCMD_OK=$(cnt "if [ -z '$PCMD' ]; then echo no; elif [ -x '$PCMD' ]; then echo yes;
          elif command -v '$PCMD' >/dev/null 2>&1; then echo yes; else echo no; fi")
case "$COMP" in
  pipe) [ "$PCMD_OK" = yes ] && ok "C2 ...；Pipe command=$PCMD（存在且可执行）" || no/pipe_fix ;;
  rime) [ "$HAS_RIME" = yes ] && ok "C2 ...（0.46 in-tree 引擎路径可用）" || skip "0.59 无 Rime schema ... SKIP（不计 FAIL）" ;;
  "")   no "C2 ... 读不到（gsettings/会话总线不通）" ;;
  *)    no "C2 Completers default=$COMP（应为 pipe；0.59 manager 只认 \"pipe\"）" ;;
esac
```

要点：

- **值 = pipe** ⇒ 再验 `Completers.Pipe command` 指向的东西**存在且可执行**（绝对路径查 `test -x`，
  裸名字查 `command -v`，因为 root dconf 实测是 `'cat'`；纯 `test -x cat` 会误判）。
- **值 = rime 且本机无 `mobi.phosh.osk.Completers.Rime`** ⇒ `SKIP`，文字含「0.59 无 Rime schema」，**不计 FAIL**；
  `--apply` 时顺带切到 pipe。
- 值 = `rime` 且 schema 在（0.46 老件）⇒ `OK`，0.46 语义原样保留。
- 其它值 / 读不到 ⇒ 仍然 `FAIL`（阴性对照见 §4）。

### 2.3 C3：`Completers.Rime user-data` 改成「schema 在才判」

before（0.46 口径，无条件读）：

```sh
UD=$(as_user "gsettings get sm.puri.phosh.osk.Completers.Rime user-data" | tr -d "'")
if [ -n "$UD" ] && S "test -d '$UD'" ...; then ok ...; elif check; then no ...; else install -d & set ...; fi
```

after：

```sh
if [ "$HAS_RIME" != yes ]; then
	skip "C3 Completers.Rime user-data：本机 schema 无 Completers.Rime（0.59 无 Rime schema）⇒ N/A（不计 FAIL；词典由 pipe 后端承担）"
else
	<上面的原判据原样：非空且目录存在 = OK；空串 = FAIL；--apply 建目录并写值>
fi
```

原因（`stevia-059 README` §5-C3 预判 + 实测）：0.59 schema 没有这个键，`gsettings get` 直接报「没有这个架构」，
判据会恒红；词典职责已转移到 pipe 后端（`elden-pinyin-completer` 词库）。

### 2.4 顺带（同文件、文档层）：判据清单补 C8/C9

文件头「判据（--check 全绿 = 单栈成立）」只列到 C7，正文已有 C8（0.59 lfb 震动链）/C9（`ELDEN_PINYIN_LIMIT`）。
本轮把这两行补进清单，并使 C2/C3 描述与新判据一致；另加 `skip()` 输出与 `SKIP=n` 计数（不参与 FAIL 判定），
汇总行变为 `结果: 单栈成立（FAIL=0 SKIP=1…）`。

## 3. `elden-keyboard-settings`（GTK4 UI）

### 3.1 `GSCHEMA` 常量

上一轮已改为 `"mobi.phosh.osk.Completers"`（两件同值，核对无残留 `sm.puri.phosh.osk`）。

### 3.2 引擎项：按运行时探测，不在 0.59 下显示 rime

before：

```py
GSCHEMA = "mobi.phosh.osk.Completers"
ENGINES = ["rime", "pipe", "none"]          # 常量列表，永远三项
...
self.engine_row.set_model(Gtk.StringList.new([ENGINE_LABELS[e] for e in ENGINES]))
engine = ENGINES[self.engine_row.get_selected()]
```

after：

```py
RIME_SCHEMA = GSCHEMA + ".Rime"      # 0.46（osk-stub）有；0.59（stevia）没有
PIPE_SCHEMA = GSCHEMA + ".Pipe"
ENGINES = ["rime", "pipe", "none"]   # 顺序/文案不变，rime 代码路径保留

def list_schemas(): ...              # gsettings list-schemas → set（失败返回空集）
def available_engines(schemas=None):
    return [e for e in ENGINES
            if e == "none" or (RIME_SCHEMA if e == "rime" else PIPE_SCHEMA) in schemas]
...
self.engines = available_engines()   # 每开窗一次探测
self.engine_row.set_model(Gtk.StringList.new([ENGINE_LABELS[e] for e in self.engines]))
engine = self.engines[self.engine_row.get_selected()]
```

- 0.59 现态下 UI 的「补全引擎」下拉 = `pipe` / `none`（无 rime 项）；换回 0.46 divert 件后探测到
  `Completers.Rime`，rime 项**自动重现**，不需要改代码（代码路径保留，注释里写明这一点）。
- `none` 始终列出（它不是 schema，而是 `default` 的取值之一：无补全器）。
- 探测失败（无 gsettings / 无会话总线）⇒ 只列 `none`，且「当前生效值」显示「读取失败」——
  不会假装成功，也不影响震动那一组。未动其它功能（震动、apply、pkexec、focus 清理全未改）。

## 4. Verify（原始输出）

### a) 语法

```
$ bash -n scripts/ime-single-stack.sh
bash -n OK
$ python3 -m py_compile packaging/keyboard-settings/elden-keyboard-settings.py        → PYCOMPILE_OK_1
$ python3 -m py_compile packaging/elden-userland/files/usr/local/bin/elden-keyboard-settings → PYCOMPILE_OK_2
```

本脚本**没有** `--selftest` 开关（`grep -n selftest` 0 命中）；只读模式 = 默认 `--check`，见 (b)。
`--help` 正常输出（头注释 2..40 行），已含新 C2/C3 文字。

### b) 真机 `timeout 200 bash scripts/ime-single-stack.sh`（只读，exit=0）

```
== ime-single-stack（check）设备=root@192.168.7.1 用户=xuqianhui1001(1001) ==
  OK    C1 screen-keyboard-enabled=true（system-db 已锁）
  OK    C2 Completers default=pipe；Pipe command=/usr/local/bin/elden-pinyin-completer（存在且可执行）
  SKIP  C3 Completers.Rime user-data：本机 schema 无 Completers.Rime（0.59 无 Rime schema）⇒ N/A（不计 FAIL；词典由 pipe 后端承担）
  OK    C4 fcitx5 未运行、未自启（is-enabled=disabled）
  OK    C5 指示器/focusd 未运行、未自启
  OK    C6 应用网格 'Fcitx 5' 启动项已隐藏（NoDisplay=true）
  OK    C7 osk-stevia 在跑（pid=1059612）、持有 sm.puri.OSK0、本 boot 无 'Input method unavailable'
  OK    C8 每键震动链在位（0.59 lfb：二进制含 lfb 触发符、default.json 主题在、/dev/input/event2 在）
  OK    C9 每页候选数已抬（/etc/environment: ELDEN_PINYIN_LIMIT=20）

结果: 单栈成立（FAIL=0 SKIP=1；SKIP = 本机 schema 没有该键的 N/A 判据）
机器部分（旁证，非判据升级）：scripts/device-ctl unlock && scripts/device-ctl assert-window 'osk|OSK'
  ★这只证 osk toplevel 在（wlrctl list 命中），不证键盘真弹出、也不证按键进入应用 —— 输入框不收键 / 候选窗不出，它照样 PASS
人看部分（判据本体）：点任意输入框（Firefox 地址栏最省事）→ 键盘应弹出；打 nihao 应出候选。
```

（`SKIP=1` 只来自 C3；C2 在 0.59 现态走 OK 分支。）

### c) `timeout 120 bash scripts/ime-candidates-check.sh`（未改动本文件，回归确认）

```
PASS  profile Items/0 = rime                         rime
PASS  phosh 环境无 GTK_IM_MODULE=fcitx（#618 遮蔽） 0
PASS  im-fcitx5.so（GTK3/4 IM 模块）在位       2
PASS  OSK 进程在跑（phosh-osk-stub / stevia / squeekboard 任一） 1
---
汇总: PASS=4 FAIL=0 DEFER=5  （策略 OSK_FIRST=1；判据正文 = PITFALLS #618/#619/#653/#660）
EXIT=0
```

（另有 5 DEFER + 3 WARN 属 osk-first 策略下的既定延后项，与本轮无关。）

### d) UI 件的可执行性

- 设备上确有 `/usr/local/bin/elden-keyboard-settings`（11060 B，sha `eb5b06fa…`，= 改前仓内部署件）与
  `/usr/local/bin/elden-kbd-settings`；**该件不支持 `--help`/`--selftest`**（无 argparse；`main()` 直接 `App().run()`）。
  按工单「不装包/不部署」口径，**未把新件推上设备**（推上去会让 §16 的 sha 门暂时绿得没有意义，且属部署动作）。
- 替代验证：`python3 -m py_compile` 两件均通过 + 用桩替掉 `gi` 后直接调用新函数（本机 x86 无 GTK4/Adw）：

```
GSCHEMA          = mobi.phosh.osk.Completers
RIME_SCHEMA      = mobi.phosh.osk.Completers.Rime
PIPE_SCHEMA      = mobi.phosh.osk.Completers.Pipe
0.59 现态 (Completers+Pipe)         -> ['pipe', 'none']
0.46 现态 (Completers+Rime+Pipe)    -> ['rime', 'pipe', 'none']
只有基 schema 无子键                 -> ['none']
gsettings 全查不到（空集）           -> ['none']
真实 list_schemas() 本机（x86 无该 schema）-> {}
```

（两件分别跑，输出逐字相同。脚本 `/tmp/ks-probe-test.py`，不在仓内。）

### e) 阴性对照（证明 C2 不是永远绿、N/A 分支不遮真错）

做法：把脚本复制到 `/tmp`，只把远端 `gsettings get` 的**返回值**替换成假值（设备侧仍跑 `--check`，未写任何键），
再跑同一套判据。五种情形：

| 编号 | 伪造内容 | C2 输出 | C3 输出 | 汇总 |
|---|---|---|---|---|
| nv1 | `default=hunspell`（不可能的值） | `FAIL C2 Completers default=hunspell（应为 pipe；…）` | SKIP | `未收敛（FAIL=1 SKIP=1）` |
| nv2 | `default=rime`（0.59 无 Rime schema） | `SKIP C2 …（0.59 无 Rime schema）⇒ 该值不出候选；按 0.59 判法 = SKIP（不计 FAIL）` | SKIP | `单栈成立（FAIL=0 SKIP=2）` |
| nv3 | `default=pipe` + `Pipe command=/nonexistent/no-such-completer` | `FAIL C2 Completers default=pipe，但 Pipe command=… 不存在/不可执行 ⇒ 无中文候选` | SKIP | `未收敛（FAIL=1 SKIP=1）` |
| nv4 | 强制「Rime schema 存在」 | `OK C2 …=pipe` | `FAIL C3 Rime user-data=查不到（空串 ⇒ #713…）` | `未收敛（FAIL=1 SKIP=0）` |
| nv5 | 强制 schema 存在 + `default=rime` | `OK C2 …=rime（本机 schema 有 Completers.Rime ⇒ 0.46 in-tree 引擎路径可用）` | `FAIL C3 …空串…` | `未收敛（FAIL=1 SKIP=0）` |

读法：

- nv1/nv3 ⇒ C2 对「错引擎名」「pipe 后端缺失」都会红，**不是永远绿**。
- nv2 ⇒ 0.59 下 `rime` 是 SKIP 而非 FAIL（工单要求的降级），文字明确写出「0.59 无 Rime schema」。
- nv4/nv5 ⇒ C3 的 N/A 分支**只在 schema 真缺时**跳过；把 schema 探针强制成「在」后 C3 立刻按原判据判并 FAIL，
  说明 N/A 没有把真错遮掉（与 T58 工单 S 对 deploy §14 做的同类阴性对照同构）。
- 恢复：设备侧从未被写（全部 `--check`）；跑完再次执行真脚本仍 `FAIL=0 SKIP=1`，`gsettings get` 三个值不变。

### f) C2/C3 新旧判据对照表

| 判据 | 0.46（有 `Completers.Rime`） | 0.59（现态，无 `mobi…Rime`） | 变化 |
|---|---|---|---|
| C2 `Completers default` | `rime` ⇒ **OK**（in-tree RIME 引擎）；`pipe` ⇒ 再验 `Completers.Pipe command` 可执行；其它 ⇒ FAIL | `pipe` + Pipe command 可执行 ⇒ **OK**；`rime` ⇒ **SKIP**（「0.59 无 Rime schema」）；其它 ⇒ FAIL | 硬编码 `*rime*` → 按 schema 现态分叉；新增 pipe 后端在位校验 |
| C3 `Completers.Rime user-data` | 非空且目录存在 ⇒ OK；空串 ⇒ FAIL；`--apply` 建目录并写值 | 键所在 schema 不存在 ⇒ **SKIP/N/A**（不计 FAIL） | 无条件判 → schema 探针先判 |

### g) 双版本离线模拟（证明同一份脚本在 0.46 与 0.59 下都能跑，且不靠版本号）

做法：把脚本复制到 `/tmp/sim046`、`/tmp/sim059`，各带一个只拦截 `S()` 的 `lib-ssh.sh` 桩（解开 `as_user` 的 base64 负载后
按 `SIM=046|059` 回放 `gsettings` 输出与 `list-schemas`）。设备不被访问。

```
===== 0.46 模拟（default='rime'，schema 含 Completers.Rime，user-data=/home/u/.local/share/rime）
  OK    C2 Completers default=rime（本机 schema 有 Completers.Rime ⇒ 0.46 in-tree 引擎路径可用）
  OK    C3 Rime user-data=/home/u/.local/share/rime（目录在）

===== 0.59 模拟（default='pipe'，schema 无 Completers.Rime）
  OK    C2 Completers default=pipe；Pipe command=/usr/local/bin/elden-pinyin-completer（存在且可执行）
  SKIP  C3 Completers.Rime user-data：本机 schema 无 Completers.Rime（0.59 无 Rime schema）⇒ N/A（不计 FAIL；词典由 pipe 后端承担）
```

（两次 `结果: 未收敛（FAIL=7…）` 是桩没模拟 C1/C4–C9 的远端状态，与 C2/C3 无关；真机跑见 (b) `FAIL=0`。）
另在同一桩上跑过 `--apply`：`FIX C2 已设 Completers default=pipe（Pipe command 缺失时补 /usr/local/bin/elden-pinyin-completer）`
分支无 shell 错误（真机未跑 `--apply`，见 §6）。

## 5. 改动的文件（4 个）

| 文件 | 性质 |
|---|---|
| `scripts/ime-single-stack.sh` | C2/C3 判据重写 + `skip()`/`SKIP=n` + 头部 C2/C3/C8/C9 描述 |
| `packaging/keyboard-settings/elden-keyboard-settings.py` | 引擎列表改为运行时探测（RIME/PIPE schema 常量 + `list_schemas`/`available_engines`） |
| `packaging/elden-userland/files/usr/local/bin/elden-keyboard-settings` | **实际部署件**（deploy §16 `KS_DIR` 指向它、设备 sha 与它一致），同源改动逐字同步 |
| `archive/20261219-reports-old/ime-059-schema-align-20261130.md` | 本报告 |

**关于「同源 files 件」的路径更正**：`packaging/keyboard-settings/` 下**没有** `files/usr/local/bin/`；
真正部署到 `/usr/local/bin/elden-keyboard-settings` 的是 `packaging/elden-userland/files/usr/local/bin/elden-keyboard-settings`
（`scripts/deploy-desktop-shell.sh:740` `KS_DIR=$ROOT/packaging/elden-userland/files`，设备 sha 与之相等）。
两件**内容不同**（部署件多 `shutil`/`Gio`/`GLib` 焦点处理等 7 处小改），不是逐字同源，故本轮把同一处引擎探测逻辑
分别落到两件（语义一致、上下文各自保留），没有把两件合并。

`git status`（无 staged）：` M packaging/elden-userland/files/usr/local/bin/elden-keyboard-settings`、
` M packaging/keyboard-settings/elden-keyboard-settings.py`、` M scripts/ime-single-stack.sh`、
` M .pi/AGENT-OPS.md`（**后者的改动不是本轮做的**，进门时既已存在）。

## 6. 剩余人工项 / 未做项

1. **部署 UI 新件**（人/授权动作）：`scripts/deploy-desktop-shell.sh` 非 check 模式跑一次 §16，
   把新 `elden-keyboard-settings` 推上设备；在此之前 §16 的「app sha 与仓内一致」会 MISS（仓内已变、设备仍旧）。
   推之前请在设备上肉眼确认下拉里不再出现 RIME 项、且「当前生效值」仍显示 `pipe`。
2. **deploy §14 同批改**（工单未授权改 deploy 脚本）：`scripts/deploy-desktop-shell.sh:556` 已有
   `mobi.phosh.osk.Completers.Rime` 探针（上一轮 T58 工单 S 落的），但它的 `--apply` 分支仍写
   `Completers.Rime user-data`；建议下一轮按本文件 §2.3 的口径同批对齐（pipe 后端 + N/A）。
3. **`/usr/local/bin/elden-kbd-settings`（0.59 专用新 UI，33 KB）与这两件的关系**未在本轮处理：
   它是另一支更完整的实现，若它是设备上用户实际打开的入口，需另立工单裁决「谁是真入口、旧件何时退役」
   —— 本轮按工单范围只改指定两件。
4. **`scripts/README.md:190`** 仍引用本脚本旧的一句话描述（“+ RIME completer”）；本轮未改该索引件（范围外）。
5. **`--apply` 未在真机跑**（本轮只做只读判据）：写路径只在离线桩上跑通（§4g），若下轮要真跑，先确认
   `Completers.Pipe command` 会写成 `/usr/local/bin/elden-pinyin-completer`（真机现值本来就是它，正常不会变）。
6. **人看判据未变**：键盘真弹出 / 打 `nihao` 出候选（脚本尾部两行已写明）；C2 的 pipe 后端在位只是机器旁证，
   不等于拼音候选质量。
