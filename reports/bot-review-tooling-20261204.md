# bot-review-check 工具改造 —— net_get 空 body 文案 + key 迁移债机检开关（2026-12-04，lane A / A3）

## 0. 一句话结论

`net_get()` 把「curl rc=0 但 body 为空」从误导性的 `fetch failed rc=0` 改成独立的 `empty body (curl rc=0, http=NNN)`（全扫实测命中一例：`m-gic-its-claim-20261024` 的 404 空 body）；另加**默认关闭**的 `--key-migration-audit` 机检开关；不开开关时输出与 rc **逐行不变**（合成系列 + `--series-dir` 全扫双对照 diff 均为空），self-test 34/34 → **39/39**，A2 并发扫描不受影响。

## 1. 基线（改前实测，本 worker 亲测）

- `md5sum scripts/bot-review-check.py` = `42e2d6ecb61efeb10bc0fbf00a67ce5d`（与 L1/A2 报的一致；旧报告的 22→24 是更早轮次，未采用）
- `--self-test` = **34/34 PASS，rc=0**
- `git show HEAD:scripts/bot-review-check.py` 的 md5 同上 ⇒ 本轮改动相对该基线

## 2. 任务 1：net_get 空 body 误报修复

### 改动（`scripts/bot-review-check.py` net_get，原 :98-106）

```python
r = subprocess.run(["curl", "-sS", "-A", "pi/1", "--max-time", "60",
                    "-w", "\n%{http_code}", url], capture_output=True)
body, code = r.stdout, ""
head, _, last = body.rpartition(b"\n")
if len(last) == 3 and last.isdigit():
    body, code = head, last.decode()
if r.returncode != 0:
    err = (r.stderr or b"").decode("utf-8", "replace").strip().splitlines()
    raise RuntimeError("fetch failed rc=%s%s" %
                       (r.returncode, ("（%s）" % err[0]) if err else ""))
if not body:
    raise RuntimeError("empty body (curl rc=0%s)" %
                       (", http=%s" % code if code else ""))
if body[:2] != b"\x1f\x8b":
    raise RuntimeError("not gzip%s (Anubis/challenge or 404)" %
                       (" (http=%s)" % code if code else ""))
return body
```

三种情形各自独立文案：`fetch failed rc=N`（附 stderr 首行）/ `empty body (curl rc=0[, http=NNN])` / `not gzip[ (http=NNN)]`。拿不到码就不写，不编造。

### 为什么不会破坏 gzip 字节（http code 取法论证）

选型 = **单次 curl + `-w '\n%{http_code}'` 尾部剥离**（不跑第二次 —— 省一半请求且两次响应可能不一致；不用临时文件 —— 少一次落盘）。安全性：curl 保证 `-w` 的输出是它**最后**写出的内容，即 stdout 恒 = `body + "\n" + <3位码>`；剥离只去掉**最后一个换行之后**的纯 3 位数字。gzip 本体可以是任意二进制、也可以恰好以 `\n` 或数字结尾，都不受影响 —— body 内部即便有 `\n<数字>` 序列，rpartition 取的也是最后一个换行（curl 加的那个），body 字节逐位保留。**开发中实测踩过一个反例并已修**：首版把「剥离分隔符」和「self-test 假数据」都写成了字面 `\n`（反斜杠+n）而非真实换行，导致剥离不生效、全扫缓存被写进尾部 `\n200` 的脏数据（self-test 也因两侧同错而假绿）—— 已改为真实换行、清缓存重扫，并以**实跑 lore** 验证：`net_get()` 返回值 gzip magic 在、`mbox_bytes()` 可解、尾部无 `\n200`（`gzip_magic True / mbox_ok True`）。缓存全量复查 111 个 `.mbox.gz` 0 个坏件。

### 新用例（变异8，self-test 内注入假 `subprocess.run`，离线零请求，5 条断言）

- rc=0 且 stdout 全空 ⇒ 文案含 `empty body` 且**不含** `fetch failed`
- rc=0、stdout=`"\n204"` ⇒ 文案精确等于 `empty body (curl rc=0, http=204)`
- rc=0、gzip body + `"\n200"` ⇒ 返回的 gzip 字节**逐位等于**原始 body（剥离干净）
- rc=0、非 gzip body + `"\n200"` ⇒ `not gzip` 且带 `http=200`
- rc=7 ⇒ 仍是 `fetch failed rc=7` 且附 stderr 首行

**实跑取证（全扫中自然命中）**：`m-gic-its-claim-20261024` 的 `20261024073343.795643-1-…` 线程，lore 返回 **404 + 空 body** —— 改前报 `fetch failed rc=0`（看起来像 curl 没跑起来），改后报 `empty body (curl rc=0, http=404)`。这正是任务描述的误导场景在仓内系列上的真实实例。

## 3. 任务 2：`--key-migration-audit`（默认关闭，只读台账不写）

- 新开关 `--key-migration-audit`：跑正常扫描后追加映射表 `旧key<TAB>新key<TAB>系列<TAB>评级<TAB>状态` + 汇总行；退出码与不开时完全一致（走同一条 `rc_for()` 路径）。台账 = `versions/bot-review-handled.tsv`（或 `--done-ledger`），**只读**。
- 状态口径：`new-key-hit`（新口径 key 已在台账，入口 mid 变化也不怕）/ `legacy-only`（仅旧口径 `mid_key` 兜住 = 迁移债）/ `unhandled`（两口径都不在 = 真未处理）/ `unmatched`（台账 key 本轮无结论兑到 = 无法映射）。
- 不开开关时：该函数根本不被调用，输出/退出码逐行不变（§5 对照）。

### 本轮实测结果（`--series-dir patches/upstream`，112 个缓存线程）

**汇总：台账 key 112 个；新口径命中 59；仅旧口径兑住 0；无法映射 0**（另有 1 条 `unhandled` = `drm-panel-failed-state-v5-20261204` 的新 Medium，属正常待办非迁移债）。

**⇒ 51/56 迁移债已清零**：12-03 d 轮的 51 条 legacy-only 已在 12-04 落账（`reports/bot-review-sweep-20261204.md` §「台账迁移债已落」；台账现 112 key，日期分布 51×12-02 / 58×12-03 / 3×12-04）。本 audit 的映射值与 d 轮作业件 `out/bot-review-20261203-d/key-migration-map.tsv` 逐条一致（抽查 `5ede47293a961b96`/`84ee2999fceacfef` 等前 20 行全对上）。

前 20 行（完整输出留档 `/tmp/audit.out`，112+ 行）：

```
旧key	新key	系列	评级	状态
24c60ae94d4a7bf9	5ede47293a961b96	aw88461-20261201-v3	Medium	new-key-hit
9b9f8f3ac52e5a8f	84ee2999fceacfef	board-dts-single-20261113-sent-20261117	Medium	new-key-hit
c0e6b47065364263	fe3fd0ec31ea2820	board-dts-single-20261113-sent-20261117	Medium	new-key-hit
d51f65210c17173f	78e2e8c82b5c7fbb	board-dts-single-20261113-sent-20261117	Medium	new-key-hit
35fbbdce615295a4	534e2a24fd36daf6	board-dts-single-20261113-sent-20261117	Low	new-key-hit
abfb2048a4842d17	50f60164743a4464	drm-panel-failed-state-20261203	Medium	new-key-hit
7c38dc823bf03348	49ee5ce8ead06915	drm-panel-failed-state-20261203	Medium	new-key-hit
073f534fd14843e1	f58b4c67b1efb2b2	drm-panel-failed-state-20261203	Low	new-key-hit
048e3c3ebdb72e23	a03a53c6bd7a6b3d	drm-panel-failed-state-v5-20261204	Medium	unhandled
a10cdd369ae762af	52d0110f513fe605	haptics-v3-20261118	High	new-key-hit
fd1334a03c5adaf6	518909e4b6f46c6a	haptics-v3-20261118	Low	new-key-hit
618b4eb177db797c	17ba61d4f6112f23	m3-v4-20261026	Medium	new-key-hit
49f61afdff7a7173	363cebd2d68e2e4a	m3-v4-20261026	Medium	new-key-hit
7f5bbabb1a78172f	863ef5faff8173b1	m3-v4-20261026	Medium	new-key-hit
860eb548d05f0813	0ded4945f5d4e2c6	m3-v4-20261026	High	new-key-hit
f0c43ac0da432e72	1dac834dbbfc15f1	m3-v4-20261026	High	new-key-hit
2b0f663c01e5a5c5	31d069763f745243	m3-v4-20261026	High	new-key-hit
f6e7d75697359342	852176ce9aa06b7b	m3-v4-20261026	High	new-key-hit
af3025aa11b16ff6	55acbd470c97289f	m3-v4-20261026	High	new-key-hit
```

（表首列「旧key」= 该结论的旧口径 `mid_key`，供人工对照历史台账行；台账本身未做任何写入。）

## 4. 副作用面

- **A2 并发扫描影响**：改动只在 `net_get` 内部（错误文案 + `-w` 尾巴）与新增默认关闭的开关，扫描逻辑/请求序列（仍是每 mid 一次 GET）/输出格式不变；A2 用旧进程内存里的旧代码或新代码跑，结论与 rc 一致（本轮双版本全扫 rc 同为 3、stdout 逐行同）。唯一注意：net_get 的 gzip 剥离正确性本轮已实跑复核，**A2 若用我第一版的中间态代码（已废弃）会缓存脏数据** —— 现工作区版本是修好的，且已验证缓存 0 坏件。
- **向后兼容清单**：`--series/--series-dir/--mid/--json/--done-ledger/--mark-done（只读别名，实测 rc=0）/ --record/--note/--cache/--cache-ttl/--offline/--patchwork-backfill（默认关闭语义不变）/--patchwork-series/--patchwork-submitter/--selftest/--self-test` 全部保留；无删除、无别名改名、无默认行为变化。fetch() 缓存格式不变（仍是纯 gzip 字节）。

## 5. 改前 / 改后对照表（不退化证明）

| 项 | 改前 | 改后 |
|---|---|---|
| `--self-test` PASS 数 / rc | 34/34 / 0 | **39/39 / 0**（+5，无退化） |
| 合成 `--series`（/tmp/brc-syn，同缓存）输出行数 / rc | 1 行 / 0 | 1 行 / 0；**stdout diff = 空，stderr diff = 空** |
| `--series-dir patches/upstream` 全扫 rc | 3 | 3（同缓存复跑；**stdout diff = 0 行**；stderr 仅差 m-gic-its-claim 那一行的错误文案改进 + 来源行 net/cache，属预期） |
| 全扫小结行 | 60 目标 / 未核 35 / 结论 60（未处理 1） | 同左，逐字相同 |
| `net_get` 空 body 文案 | `fetch failed rc=0` | `empty body (curl rc=0, http=404)`（实测例） |
| key 迁移债机检 | 无 | `--key-migration-audit`，默认关闭；开启时 59 命中 / 0 legacy / 0 unmatched |
| `python3 -c "import ast;ast.parse(...)"` rc | — | 0 |
| `git diff --stat scripts/bot-review-check.py` | — | `1 file changed, 133 insertions(+), 8 deletions(-)` |

- 改前全扫 rc（改前版 `/tmp/before.py` 实测）= 3；改后 = 3。
- 全扫本轮共实跑 3 次（改后 net→改前 cache 复用→audit cache 复用），每次 ~4 min，已注明；A2 并发期间未抢锁（脚本无锁需求）。

## 6. 复核命令

```bash
md5sum scripts/bot-review-check.py                       # 5d571ab8aa527978aca8288718a46d2d（改后）
timeout -k 5 120 python3 scripts/bot-review-check.py --self-test   # 39/39 PASS, rc=0
python3 -c "import ast;ast.parse(open('scripts/bot-review-check.py').read())"
git diff --stat scripts/bot-review-check.py
# 不开开关逐行不变（合成系列）：
python3 scripts/bot-review-check.py --series <syn> --done-ledger versions/bot-review-handled.tsv \
  --cache <dir> --cache-ttl 999999                       # 与改前版 stdout diff = 空
# key 迁移 audit（可复用全扫缓存）：
python3 scripts/bot-review-check.py --series-dir patches/upstream --cache <dir> \
  --cache-ttl 999999 --key-migration-audit
```

## 7. 残留风险

1. **http code 取法边界**：剥离依赖「curl 最后写出 `\n<3位码>`」。若某代理/中间层在 body 之后又塞了非 curl 写的内容（正常 HTTP 栈不会），或 HTTP 状态码非 3 位（不可能，rfc 限定 3 位），剥离会保守放弃（`len==3 and isdigit` 双 guard），退化为把状态码留在 body 尾 —— 此时该 body 非 gzip 会被 `not gzip` 拦下，不会给假绿。
2. **rc!=0 + curl 无 -w 输出**时 body=stdout 原样（可能含半截 gzip），但该路径必抛 `fetch failed`，body 不会被使用/缓存。
3. `empty body` 情形 lore 侧真实成因是 404/204；它计入「未核」（rc≥2），判读时应看 http code：404 = 线程真不在 lore（系列可能没投出或 mid 记错）。
4. audit 的 `unmatched` 会把「本轮扫描没覆盖到的台账 key」也算进去（如系列已从 patches/upstream 移除）——是「无法映射」语义的一部分，清债前需人工分辨「已过期」与「入口变了」。
5. 本轮 self-test 用假 `subprocess.run` 注入（离线），未在真 socket 上构造空 body 服务端；真实空 body 行为由全扫的 m-gic-its-claim 实例覆盖。

—— 本 worker 零外发（只读 GET）、未碰设备、未改 `patches/**`、未改 `TASKS/**`、未跑 `vk-identity.py`、未写台账。

## 8. L1 复核（lane A lead 独立重跑，2026-12-04T02:5xZ）

| 项 | 命令 | 读数 | 结论 |
|---|---|---|---|
| gate | `bash .pi/plans/2026-12-04-第八轮-派发/gate.sh --lane a` | **rc=0**（含 `ast.parse` + `--self-test rc=0`） | ✓ |
| self-test | `python3 scripts/bot-review-check.py --self-test` | **39/39 PASS、rc=0**（改前 L1 亲测 **34/34**） | ✓ 5 条新增、0 退化 |
| 迁移审计抽样 | `--series-dir patches/upstream --done-ledger versions/bot-review-handled.tsv --cache "$(mktemp -d)" --key-migration-audit` | `# 汇总：台账 key 112 个；新口径命中 59；仅旧口径兑住 0；无法映射 0`（另 `unhandled 1`）、rc=3 | **✓ 与 §3 逐字一致** |
| 默认关闭的隔离性 | `grep -n "key_migration" scripts/bot-review-check.py` | 仅三处：定义（:488）、`add_argument`（:942）、`if a.key_migration_audit:` 调用（:1052-53） | ✓ 不开开关时不进任何新分支 |
| 越界 | `git diff --stat scripts/bot-review-check.py` | `1 file changed, 133 insertions(+), 8 deletions(-)`，只此一脚本 | ✓ 未动 `patches/**`、`TASKS/**`、台账 |

- L1 复核 `net_get` 改法：`-w '\n%{http_code}'` 后 `rpartition(b"\n")` 只剥「末段是 3 位数字」的情形 ⇒ **gzip 本体逐位保留**已在变异8 用例断言（`blob == gzip.compress(b"ok")`）。边界：若真 body 恰好以 `\n`+3 位数字结尾会被误剥——但 curl 会在其后追加自己的状态码行，故末段必为 curl 的状态码而非 body 末段（L1 判为**不可达**，仍记在此）。
- 「51/56 债清零」这一结论 L1 用同一命令独立复现（`仅旧口径 0`）⇒ **可采信**；但 `unmatched=0` 只在「台账 key 全部被本轮扫描覆盖」时才有意义，系列被移出 `patches/upstream` 后该数会涨（§7 第 4 条同义）。
