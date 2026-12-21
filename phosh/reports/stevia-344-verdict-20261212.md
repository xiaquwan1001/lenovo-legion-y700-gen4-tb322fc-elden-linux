# stevia `!344` closed 理由取证 + data 7 件转 deb 的可否判定（lane G4-b）

> 依据 = `out/userland-divert-r80/divert-decisions.tsv:9`（stevia 行的「退役前置」与「data 7 件转 deb」）。
> 只读 API + 只读仓内件；**未上机**（设备面判据逐条给出命令，未执行）。
> 不写任何 ssot（`versions/local-bins.tsv` / 台账都不动）；需要改台账的两句见 §4。

## 0 结论

| 问题 | 判词 | 一句话依据 |
|---|---|---|
| `!344` 为什么 closed | **元数据可证、讨论原文不可取**：MR 由**我方账号**在 2026-11-30T13:24:09Z 自行 close（非上游 rejected）；母 issue `#127` 由 **guidog** 在 2026-12-02T11:21:04Z close；12-03 我方开 `!348` 删掉 `on_keypad_symbol_pressed()`（12-04 marge-bot 合入），上游 `main` 现把 keypad 符号走 `pos_input_surface_submit_symbol()` ⇒ **`#127` 的 bug 已由上游链路修掉，`!344` 变成多余件** | `api/v4/projects/19269/merge_requests?iid=344` / `issues?iid=127` / `merge_requests?iid=348` 现查（§1）；`main` 源码 §2 |
| 「`!344` close = 维护者意向信号」这句台账判据 | **判据不成立**（closed_by 是我方账号；维护者的动作是 close `#127` + 合 `!348`）⇒ 「layout/rime 7 件上游不会收」需**另起三问门**，不能再用 `!344` 当证据 | 同上 |
| data 7 件转 deb 可行吗 | **技术可行，但不是「装个 deb 就完」**：7 条目标路径全部落在发行版包 `phosh-osk-stevia` 的文件面内 ⇒ 必须选 divert/Replaces 之一，且 `layouts.json` 非 conffile（升级会被静默覆盖） | §5 冲突面 |
| 现在能出这个 deb 吗 | **不能出可上机的 deb**：7 件的 /usr/share 目标 sha、设备现值、`dpkg -S` 归属都 **未上机**；本轮只给「sha 清单 + 冲突面 + 三个候选形态 + 上机命令」 | §5/§6 |

## 1 取证：能取的（只读 API，2026-12-12 现查）

命令（`curl -6 --noproxy '*'`，节流 ≥1 s；单条资源端点曾回 406，改走 **list + `?iid=`** 端点一次拿全，见 §7）：

| 对象 | 现查结果 |
|---|---|
| `!344` | `state=closed`、`closed_at=2026-11-30T13:24:09.988Z`、`closed_by=xuqianhui1001`（我方）、`merged_at=null`、`user_notes_count=6`、`detailed_merge_status=not_open` |
| `#127`（母 issue） | `state=closed`、`closed_at=2026-12-02T11:21:04.265Z`、`closed_by=guidog`（上游维护者）、`user_notes_count=5` |
| `!348`（我方 cleanup MR） | `state=merged`、`title="input-surface: Drop dead on_keypad_symbol_pressed()"`、`merged_at=2026-12-04T07:46:39.867Z`、`merged_by=marge-bot` |
| `main` 分支头 | `8815209ccd96` @ 2026-12-11T14:05:36Z（`Merge branch 'popover-redraw'`） |

**取不到的**：`!344` 的 6 条评论 / `#127` 的 5 条评论原文。

- `GET /projects/19269/merge_requests/344/notes` ⇒ **HTTP 401 `{"message":"401 Unauthorized"}`**（`resource_state_events`、`discussions` 同）；
- 网页面 `/-/merge_requests/344` ⇒ 3038 B 的 WAF 壳，浏览器渲染 ⇒ `CAPTCHA image challenge`（与 H29 fd.o 409 同类）；
- 仓内无 token（`env | grep -i gitlab` 空、无 `~/.python-gitlab.cfg`）⇒ 不绕，按「未证实」记录。

## 2 取证：代码面（仓内 + 上游 `main` 现查，不依赖评论）

```
# v0.59.0：keypad 符号在 IM 活跃时直接 send_string ⇒ 字面 "KEY_BACKSPACE" 落进输入框（bug 成立）
$ raw .../repository/files/src%2Fpos-input-surface.c/raw?ref=v0.59.0 | grep -n on_keypad_symbol_pressed -A8
821: on_keypad_symbol_pressed(...)
826:   if (pos_input_method_get_active (self->input_method)) {
828:     pos_input_method_send_string (self->input_method, symbol, TRUE);

# main（8815209c，12-11）：该函数已不存在，keypad 符号走共享提交路径
$ raw .../files/src%2Fpos-input-surface.c/raw?ref=main | grep -c on_keypad_symbol_pressed
0
831: on_keypad_key_symbol (pos_input_surface_submit_symbol (self, symbol);)
592: pos_input_surface_submit_symbol (...)   # 内部把 "KEY_BACKSPACE" 转成 key_down/up（:333/:334）
```

⇒ 关闭理由的**实质**是「修法在上游自己那条路径里已经存在/已落地」，不是「上游否掉了这个方向」。
`src/pos-keypad.c:109` 至今仍 `symbol_clicked("KEY_BACKSPACE")`（符号名不变，变的是消费端）——
这点很重要：把「仍有 `KEY_BACKSPACE` 字符串」当「bug 还在」是错判。

`!344` 的时间顺序也支持这个读法：我方 close `!344`（11-30 13:24）**早于** guidog close `#127`（12-02 11:21），
所以「上游拒绝」在时间上不成立——是我方先撤，维护者后收口。

## 3 与仓内既有叙述的冲突（本轮新发现，需父会话裁）

- `patches-userland/stevia-059-20261129/README.md` §7 写「母 issue `#127` 已于 2026-12-02 关闭（**我们**自认原复现段有误、并撤回 `!344`）」
  ⇒ 前半句**不准确**：`#127` 的 closed_by = guidog（维护者），不是我方；我方撤回的是 `!344`。结论（两件不再投递）不变。
- `divert-decisions.tsv:9` 的「`!344` 被 close = 维护者意向信号」⇒ 事实错误（closed_by 是我方），
  该行「layout/rime 7 件上游不会收」的**证据链要换**（见 §4）。

## 4 建议的台账改法（**未执行**；`versions/**` 与台账 = ssot，由父会话写）

1. `out/userland-divert-r80/divert-decisions.tsv:9` 的退役条件列：把「`!344` 被 close = 维护者意向信号」
   改成「`#127` 由维护者 close（12-02）+ 我方 `!348`（12-04 merged）删掉 `on_keypad_symbol_pressed()` ⇒
   `#127` 修法回上游；layout/rime 7 件的「上游不会收」须另立三问门（本行未证）」。
2. 同一行的「`!344` 重投需先读 close 理由」：**判为「不重投」**——理由 = 上游已修（`main:831` 走
   `pos_input_surface_submit_symbol()`），不是「理由没读到」。本地 `layout/0006`+`0007` 因此只服务 0.59 基线。

## 5 data 7 件 → deb：sha 清单 + 冲突面（**未上机**）

「7 件」= 现行 overlay payload 里**除二进制与 locale `.mo` 外的全部数据件**
（`patches-userland/stevia-059-20261129/payload/stevia-059-overlay.tar`，92 条目里的 7 个数据文件）。
sha/size 取自该 tar（**0.59 rebase 2026-12-02 构建产物**，不是设备现值 ⇒ 未上机）：

| # | overlay 路径 | 转 deb 后的目标路径 | size | sha256（payload tar 内） |
|---|---|---|---|---|
| 1 | `usr/lib/systemd/user/mobi.phosh.OSK.service` | `/usr/lib/systemd/user/mobi.phosh.OSK.service` | 468 | `4e365dff654fa20d252c522b03947db2f19c457216be914c9e19e83216e273dd` |
| 2 | `usr/local/share/applications/sm.puri.OSK0.desktop` | `/usr/share/applications/sm.puri.OSK0.desktop` | 2105 | `03160a805eb8f57ff0b465c28f69c589b3aa9e5298414a5ff6079a883edfd60d` |
| 3 | `usr/local/share/glib-2.0/schemas/mobi.phosh.osk.enums.xml` | `/usr/share/glib-2.0/schemas/mobi.phosh.osk.enums.xml` | 973 | `8cafc664b00e1839274e76bd8dab23a42f70d6f855feedc1b3f37562bce5643b` |
| 4 | `usr/local/share/glib-2.0/schemas/mobi.phosh.osk.gschema.xml` | `/usr/share/glib-2.0/schemas/mobi.phosh.osk.gschema.xml` | 5173 | `7c0efb72c726538f9a592e133bfa4e6a184a4e438f2cc15e780da06a24f43111` |
| 5 | `usr/local/share/metainfo/mobi.phosh.Stevia.metainfo.xml` | `/usr/share/metainfo/mobi.phosh.Stevia.metainfo.xml` | 13136 | `e6d8d99efe67b72dc33fc69031e9afbdbdb0da46db2471ccc884c6d62500d153` |
| 6 | `usr/local/share/phosh-osk-stevia/completers/hunspell.completer` | `/usr/share/phosh-osk-stevia/completers/hunspell.completer` | 5240 | `9ca7b50c82fd92f5609cc80302c90bd000f88bee6a62d803dc2b52c20f723df7` |
| 7 | `usr/local/share/phosh-osk-stevia/layouts.json` | `/usr/share/phosh-osk-stevia/layouts.json` | 6660 | `792d37c04fcfa44f8ef1a4a6f92e743e1a6471f4a04cf3634fe858d11f3c8d24` |
| — | `usr/local/bin/phosh-osk-stevia` | **不进 data deb**（二进制走 divert 或回发行版） | 2274024 | `0f310307784f674419a0a3f5bd042971a52a2f6fe35ad054e370a06e39c914f0`（`archive/20261219-reports-old/stevia-059-rebase-device-20261203.md` §1） |

（`payload` 里另有 23 个 `.mo`；zh_CN 翻译是否已编进二进制而未落在 payload 的 `.mo` 集合里，**未核实** ⇒ 若 data deb 要带
zh_CN，必须另加 `usr/share/locale/zh_CN/LC_MESSAGES/*.mo`，这会把「7 件」变成「8+ 件」，需先定口径。）

### 冲突面（三类，全部指向「这 7 条路径都有人管」）

1. **dpkg 文件归属**：7 条 `/usr/share|/usr/lib` 路径在上游 = `phosh-osk-stevia` 包的 install 面
   （`data/meson.build:24/33/48/67/83`、`data/completers/meson.build:7`、`pkgdatadir`）。
   ⇒ 直接装会 `trying to overwrite ... which is also in package phosh-osk-stevia`。
   **未上机**：设备上到底哪个包持有（平板同装 `phosh-osk-stub` 0.46，`sm.puri.OSK0.desktop` 可能双属）没现查。
2. **`versions/local-bins.tsv:12` 已在册的人工件是 `/usr/bin/phosh-osk-stevia`**（`elden-stevia-059-override` 的 divert），
   与 data 面**无关**；data deb 若不登记 divert，`dpkg -S` 与 `local-bins.tsv` 会出现两套互不知情的覆盖面。
3. **conffile 语义**：`layouts.json` 与两份 schema xml 都不是包的 conffile ⇒ 发行版升级时会**静默覆盖**我们的数据件
   （与 `#654` 同族风险：装完看不出问题，下次 apt 升级回原件）。

### 三个候选形态（择一，需裁决）

| 形态 | 做法 | 优点 | 代价 |
|---|---|---|---|
| A（推荐） | `elden-stevia-data` deb 装到 `/usr/local/share/...`（prefix=/usr/local 面，dpkg 不拥有） | **零文件冲突**，与现行 overlay 一致；回滚 = 删 deb | 只在**我们自己编的二进制**（prefix=/usr/local）下生效；二进制回发行版后 `/usr/bin` 的 stevia 读 `/usr/share`，A 形态失效 |
| B | 装到 `/usr/share/...` + 逐件 `dpkg-divert`（7 条）+ `apt-mark hold phosh-osk-stevia` | 与「二进制回发行版」相容 | 7 条 divert 面（比二进制单条脆弱），且需 `/usr/share` 侧 divert 表登记 |
| C | 装到 `/usr/share/...` + `Replaces:/Breaks: phosh-osk-stevia` | 无需 divert | 抢包所有权，`apt` 面最脏（升级/依赖解析风险最高），与 #654 的两层防护口径相反 |

⇒ **A 是当前唯一「可先做且不会静默被冲掉」的形态**；B/C 都要等「二进制回发行版」这个前置（= divert 拆分退役）成立。
即：**data 7 件转 deb 的前置不是 !344，而是二进制侧 divert 拆分**——这与台账把 `!344` 当前置的写法不一致。

## 6 上机判据（下一设备窗；只读为主，**本轮未执行**）

```sh
# 1) 7 条路径的归属（冲突面的事实来源）
timeout -k 5 30 scripts/device-lock.sh ssh root@192.168.7.1 '
  for p in /usr/lib/systemd/user/mobi.phosh.OSK.service \
           /usr/share/applications/sm.puri.OSK0.desktop \
           /usr/share/glib-2.0/schemas/mobi.phosh.osk.enums.xml \
           /usr/share/glib-2.0/schemas/mobi.phosh.osk.gschema.xml \
           /usr/share/metainfo/mobi.phosh.Stevia.metainfo.xml \
           /usr/share/phosh-osk-stevia/completers/hunspell.completer \
           /usr/share/phosh-osk-stevia/layouts.json; do
    printf "%s\t" "$p"; dpkg -S "$p" 2>&1 | head -1
  done
  dpkg-divert --list | grep -i stevia; apt-mark showhold | grep -i stevia'
# 2) 设备现值 sha（与 §5 表逐条对照；不一致 = 设备是别的构建）
#    用 sha256sum 同一组 7 条路径
# 3) 二进制读的是哪个 prefix（决定 A/B 形态是否成立）
timeout -k 5 30 scripts/device-lock.sh ssh root@192.168.7.1 \
  'strings /usr/bin/phosh-osk-stevia 2>/dev/null | grep -m3 "phosh-osk-stevia/"; \
   strings /usr/local/bin/phosh-osk-stevia 2>/dev/null | grep -m3 "phosh-osk-stevia/"'
```

判据口径：①`dpkg -S` 命中数 = 7（全属 `phosh-osk-stevia`）⇒ B/C 必须；命中 <7 ⇒ 可整包 `Replaces` 面变小。
②设备 sha 与 §5 表一致 ⇒ payload 仍是在役数据面；不一致 ⇒ 先弄清设备现值再谈 deb。

## 7 复算命令（本文件所有 API 读数）

```sh
B=https://gitlab.gnome.org/api/v4/projects/19269
for q in 'merge_requests?scope=all&iid=344' 'merge_requests?scope=all&iid=348' 'issues?iid=127'; do
  timeout -k 5 30 curl -sS -6 --noproxy '*' "$B/$q" | python3 -m json.tool | grep -E '"(iid|state|closed_at|merged_at|user_notes_count)"'
  sleep 1
done
timeout -k 5 30 curl -sS -6 --noproxy '*' "$B/merge_requests/344/notes?per_page=100" -w '\nHTTP %{http_code}\n'   # → 401
timeout -k 5 30 curl -sS -6 --noproxy '*' "$B/repository/branches/main" | python3 -m json.tool | head -20
timeout -k 5 30 curl -sS -6 --noproxy '*' "$B/repository/files/src%2Fpos-input-surface.c/raw?ref=main" -o /tmp/m.c
grep -c on_keypad_symbol_pressed /tmp/m.c        # → 0
```

## 8 边界

- 未改 `versions/local-bins.tsv`、未改任何台账（建议改法在 §4）。
- 未上机：7 件设备 sha、`dpkg -S` 归属、divert 表现值、二进制 prefix — 全部「未现查」。
- 未做：deb 打包（形态未裁；A 形态可做但取决于「是否维持 /usr/local 前缀」这一条产品口径）。
