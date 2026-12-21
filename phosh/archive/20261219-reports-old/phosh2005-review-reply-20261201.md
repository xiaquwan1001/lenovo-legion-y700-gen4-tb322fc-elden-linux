# phosh!2005 四条评审应答（2026-12-01）

> 范围：只读取证 + 本仓备料。**未 push、未建/改 MR、未发任何邮件、未改上游任何东西、仓内无 commit。**
> 上游对象：`World/Phosh/phosh!2005`（我方 MR，`monitor: Keep power save state consistent when output power setup fails`）

## 0. 事实基线

| 项 | 值 | 取证 |
|---|---|---|
| 评审时间 | `2026-11-30T21:13:40.807Z / 42.987Z / 45.045Z / 47.100Z`（+ `47.618Z` system note「left review comments」） | discussions.json |
| 评审人 | `guidog`（Guido Günther，`bot=false`） | 同上 |
| 类型 | 4× `DiffNote`，全部锚在 `src/monitor/monitor.c` | `position.new_path` |
| MR head | `1cee9e7e4ae4e2ab7f4f63e055ffa2cc20eff099`（base `726bf753…`） | `position.head_sha` |
| 我方在该批之后的回帖 | **0** | discussions.json 中 `created_at > 2026-11-30T21:13:47Z` 的非 system note 数 = 0 |

取数命令（网页 JSON；API v4 对 MR discussions 端点返 406）：

```bash
timeout -k 5 60 curl -sS -A curl/8.5 -o /tmp/d2005.json \
  'https://gitlab.gnome.org/World/Phosh/phosh/-/merge_requests/2005/discussions.json'
python3 - <<'PY'
import json
for d in json.load(open('/tmp/d2005.json')):
    for n in d['notes']:
        if n['created_at'] >= '2026-11-30T21:13':
            print(n['id'], n['created_at'], n['author']['username'], n['type'], n['note'])
PY
```

## 1. 意见表（原文 / 我方动作 / 证据或代码位置）

| # | note id | head 行 | 原文（逐字） | 我方动作 | 证据 / 代码位置 |
|---|---|---|---|---|---|
| ① | 2952579 | 681 | `This happens in two places now \`constructed\` and here so it should be moved to a common function.` | **改代码**：新增 `static void phosh_monitor_request_output_power (PhoshMonitor *self)`，`constructed` 与 `set_power_save_mode` 各调一次 | 补丁 hunk 2/3/4；`monitor.c:303-318`（helper 定义于 listener 表之后；调用点 436 / 683 行） |
| ② | 2952580 | 676 | `How would that branch be reached? When it is still in use by another client?` | **需论证**（不改代码）：回帖说明该分支不是「别家占用」，只是 libwayland 建 proxy 失败的兜底 | `protocol/wlr-output-power-management-unstable-v1-client-protocol.h:148-156`（只返回 `wl_proxy_marshal_flags()`）；wlroots 0.20.x `types/wlr_output_power_management_v1.c:155-160`（占用 → 异步 `send_failed`，对象照建） |
| ③ | 2952581 | 285 | `You don't know this for certain and can only assume it so it should be phrased as such.` | **改代码（注释）**：`We assume another client holds the single power object …` | 补丁 hunk 1 |
| ④ | 2952582 | 288 | `This is not necessarily true. We can assume \`on\` but the comment is misleading.` | **改代码（注释）**：删「the only state consistent with us being able to draw … for the whole session」断言，改为「无法观测面板，报 on 只是让输入/空闲熄屏继续工作」 | 补丁 hunk 1 |

处置计数：**改代码 3（①③④，其中 ③④ 只动注释）/ 需论证 1（②）/ 待确认 0**。

④ 的锚点里正文提到 `on`，与 ③ 同属一段注释（285–291 行）；按「整段两处措辞同时软化」处理。
若维护者本意是另一句（例如 293 行 `set_power_mode(..., ON)` 那行），代码侧不需要再动 —— 回帖不改口、不追问。

## 2. 产物

| 路径 | 内容 |
|---|---|
| `patches-userland/phosh-2005-review-20261201/0001-monitor-share-power-save-state-fixup.patch` | 基于 head `1cee9e7` 的最小 unified diff（+26/−21） |
| `patches-userland/phosh-2005-review-20261201/README.md` | 来源、逐条映射、②的论证、未做/待确认 |
| `out/mail-20261201/phosh-2005-review-reply.txt` | 回帖正文（ASCII，22 行，逐条回应 4 点 + 下一条 commit 说明） |
| `out/mail-20261201/phosh-2005-description-addendum.txt` | MR 描述追加段（8 行，含 `Assisted-by: pi coding agent (LLM)`） |

## 3. 复跑命令（全部只读 / 本仓写）

```bash
# a) 取评审 JSON 并列出这 4 条
timeout -k 5 60 curl -sS -A curl/8.5 -o /tmp/d2005.json \
  'https://gitlab.gnome.org/World/Phosh/phosh/-/merge_requests/2005/discussions.json'
python3 -c 'import json;[print(n["id"],n["created_at"],n["note"]) for d in json.load(open("/tmp/d2005.json")) for n in d["notes"] if n["created_at"]>="2026-11-30T21:13"]'

# b) 取 MR head 的源文件
timeout -k 5 60 curl -sS -A curl/8.5 -o /tmp/monitor-head.c \
  'https://gitlab.gnome.org/World/Phosh/phosh/-/raw/1cee9e7e4ae4e2ab7f4f63e055ffa2cc20eff099/src/monitor/monitor.c'

# c) apply 检查（rc=0）
rm -rf /tmp/p2005chk && mkdir -p /tmp/p2005chk/src/monitor
cp /tmp/monitor-head.c /tmp/p2005chk/src/monitor/monitor.c
cd /tmp/p2005chk && git init -q . && git apply --check \
  /home/xuqianhui/y700-elden/patches-userland/phosh-2005-review-20261201/0001-monitor-share-power-save-state-fixup.patch; echo rc=$?

# d) 单文件编译门（aarch64 交叉，复用已有 build 的 compile_commands 参数）
#    先按补丁打好的文件铺到 /tmp/p2005chk/src（需整份 src 作兄弟头文件）
cp -a /tmp/phosh-mr-20261130/src/. /tmp/p2005chk/src/
cd /tmp/phosh-mr-20261130/_b && python3 - <<'PY' > /tmp/cc.sh
import json
e=[x for x in json.load(open('compile_commands.json')) if x['file'].endswith('monitor/monitor.c')][0]
c=e['command'].replace('../src/monitor/monitor.c','/tmp/p2005chk/src/monitor/monitor.c')
c=c.replace('-o src/libphosh-tool.a.p/monitor_monitor.c.o','-o /tmp/p2005/monitor_monitor.o')
c=c.replace('-MQ src/libphosh-tool.a.p/monitor_monitor.c.o','-MQ monitor_monitor.o').replace('-MF src/libphosh-tool.a.p/monitor_monitor.c.o.d','-MF /tmp/p2005/monitor_monitor.d')
print('cd /tmp/phosh-mr-20261130/_b'); print(c)
PY
sh /tmp/cc.sh 2>&1 | grep -E 'monitor\.c:[0-9]+:[0-9]+: (warning|error)'; echo "grep rc=$? (1=无诊断)"

# e) 产物自检
git apply --stat patches-userland/phosh-2005-review-20261201/0001-monitor-share-power-save-state-fixup.patch
```

## 4. 编译门结果

**PASS**（单文件编译，非整套 ninja）：

- `git apply --check` → **rc=0**；apply 后文件与本地生成的新文件 `cmp` 一致。
- 交叉编译（`build/tools/cc-aarch64-trixie.sh`，参数原样取自 `/tmp/phosh-mr-20261130/_b/compile_commands.json`）→ **rc=0**，
  `/tmp/p2005/monitor_monitor.o` 生成（134464 B）；`monitor.c` 自身 **0 warning / 0 error**
  （stderr 中只有 sysroot 头 `-Wredundant-decls`（`reallocarray`/`fscanf`/`scanf`/`sscanf`/`vfscanf`/`vscanf`）存量噪声，改动前后一致）。
- 未验证：完整 `ninja`、运行时/上机（本次为重构 + 注释，无行为面新增）。

## 5. 发送前置（人工）

1. 人工复核补丁与回帖正文（`out/mail-20261201/phosh-2005-review-reply.txt`），必要时拆成 4 条 per-thread 回复（内容已按 1–4 编号）。
2. 在 MR 分支上落一个 commit（**rebased on current main**），commit 尾加
   `Assisted-by: pi coding agent (LLM)`，同时 `Signed-off-by: Qianhui Xu <xiaqinghuan@mail.ustc.edu.cn>`；
   MR 描述末追加 `out/mail-20261201/phosh-2005-description-addendum.txt`（已含 Assisted-by 行）。
3. push + 回帖（本 agent 未做，按项目外发政策由人执行/报备）。
4. 回帖后按 `patches-userland/upstream/review-log.md` 追加规则补 1 行（类别：`复用` ×1（①）、`缺证据` ×1（②）、`过长` 类的措辞项 ×2（③④））。
