# ATL 路线 1 S3：`resources-sdk-from-targetSdk` 上游口径 issue 备料（2026-12-20）

> 性质：**只做备料，未外发**——未创建/评论 issue 或 MR、未 push、未发邮件、未碰设备、未重跑 APK。
> 本轮只新增 3 个文件，未改任何既有文件。

## §0 一屏结论

| 项 | 读数 |
|---|---|
| 产物 1（草案） | `patches-userland/atl-resources-sdk-issue-20261220/DRAFT.md` |
| 产物 2（证据） | `patches-userland/atl-resources-sdk-issue-20261220/EVIDENCE.md` |
| 产物 3（本报告） | `reports/atl-resources-sdk-draft-20261220.md` |
| 草案正文硬线 | 粘贴正文 **12 行 / 1196 字符**（`upstream-pr-etiquette` ≤30 行 / ≤1200 字符；`upstream-gate` gitlab issue 软线 1600 字符） |
| 查重分母（`state=all`，含 closed） | issues **130**（1..130 无缺号）+ MRs **377**（1..377 无缺号）+ branches **8**；查询 2026-12-20T06:30–06:32Z |
| 查重命中 | `RESOURCES_SDK_INT` **0** / `targetSdk` **0** / `drawable-v*` **0** / 分支 **0**；邻域命中：`#44`(closed, Build.java)、`#105`/`#107`(opened, `Resources$NotFound`)、`!303`/`!376`(MR)、`!277`/`!324`(MR, minSdk) —— 均非同题 |
| 统一门禁 | `upstream-gate check --no-receipt` → **rc=0，FAIL=0，WARN=4，SKIP=0** |
| 草案红线自查 | 本机路径/机型词 grep = **0**（rc=1 无匹配） |
| 红线 ratchet | `python3 tools/redline-check.py` → rc=0（`REDLINE OK`） |
| 外发状态 | **未外发**（未投 issue/MR、未评论、未 push；待独立审核 + 外发门） |

## §1 备料内容

- **DRAFT.md**：英文 issue 标题 + 可粘贴正文（`PASTE-BEGIN`…`PASTE-END` 逐字块）。
  - 只问口径：`RESOURCES_SDK_INT` 从 `targetSdkVersion` 取（经 `EarlyPackageParser.parseTargetSdkInt()`）是否是期望方向，或应取别的源（如平台 SDK 常量）。
  - 给出上游源码锚点：`Build.java:134-153`、`Build.java:144` 的维护者警告注释、`AssetManager.java:130`、`android_content_res_AssetManager.c:139-145`。
  - 给真实 APK before/after 读数：`views_widgets_samples_flower_finder`（minSdk 21 / targetSdk 30，`0x7f07009a drawable/rose → (v24)`）：
    before `Resources$NotFoundException` ×8 + `Fatal signal 6` + 窗口 1 色；after 无异常 + 窗口 619 色。
  - 含 AI 辅助披露：`Assisted-by: pi coding agent (LLM); reviewed and edited by the author.`（human in the loop）。
- **EVIDENCE.md**：上游源码行号锚点、r74 复现命令与逐字 verdict/像素读数、`state=all` 查重全量分母与命中判读、贡献要求（无 `CONTRIBUTING*` / 无 `.gitlab/` 模板；issue 无 CI 门）、门禁读数。
- 读数来源：`reports/atl-gap-r74-20261210.md` §2–§3 与 `patches-userland/atl-r74-20261210/0002-resources-sdk-from-targetSdk.patch`。
  本轮**未重跑 APK**（本仓工作区当前未检出 `out/atl-r74/` 与相关前缀）；读数逐字引用已封账报告。

## §2 查重读数（只读，token 未打印/未落盘）

凭据只从既有本机配置现读；全量 JSON 仅落临时目录。分母与命中：

| 关键词 | issues | MRs | 明细 |
|---|---|---|---|
| `RESOURCES_SDK_INT` | 0 | 0 | — |
| `targetSdk` | 0 | 0 | — |
| `Resources\$NotFound` | 2 | 2 | `#105`(opened)、`#107`(opened)；`!303`(closed)、`!376`(opened) |
| `Build\.java` | 1 | 0 | `#44`(closed, "SDK Version Too Low") |
| `resource qualifier` | 0 | 1 | `!376`(opened，仅作为下一处无关墙提及) |
| `minSdk` | 0 | 2 | `!277`(merged)、`!324`(merged) |
| `drawable-v24` / `parseTargetSdk` / `sdkVersion` | 0 | 0 | — |
| 分支名 | — | — | 0/8 |

判读：**无同题**；`#44` 是 `SDK_INT` 过低旧讨论，`#105/#107` 是 JNI 异常放大 / 主题属性解析，`!376` 只在「修完 Fragment 后下一墙」提到资源限定符。决定走 `new:`（不贴入旧线）。

## §3 检查与门禁

```bash
# 草案本机路径/机型词自查（机型词模式从 tools/redline-check.py 现读；另加路径模式；期望 0 命中）
python3 - <<'PY'
import re
src = open('tools/redline-check.py').read()
redline = eval(re.search(r'PAT = (re\.compile\(.*?\))', src).group(1))
pat = re.compile(redline.pattern + r'/(home|Users)/')
hits = [i for i, l in enumerate(open('patches-userland/atl-resources-sdk-issue-20261220/DRAFT.md'), 1) if pat.search(l)]
print('hits=%d' % len(hits), hits)
PY

# 红线 ratchet（期望 rc=0）
python3 tools/redline-check.py

# 统一门禁（草案 = 粘贴正文；--no-receipt 不落 receipt；期望 rc=0/FAIL=0）
~/.pi/agent/bin/upstream-gate check --draft /tmp/issue-body.md \
  --channel gitlab --kind issue --repo android_translation_layer/android_translation_layer \
  --placement "api-impl: ..." --motivation "..." --reuse "..." --env "..." --repro "..." \
  --attribution-evidence "..." --dedup-evidence /tmp/ug-dedup.json --channel-evidence /tmp/ug-probe.json \
  --attach-decision "new: ..." --topic-count 1 --no-receipt
```

现查结果：

- 本机路径/机型词自查：**hits=0**；粘贴正文 **12 行 / 1196 字符**（2026-12-20 独立审核后读数）。
- `python3 tools/redline-check.py`：**rc=0**，`REDLINE OK: 43 files / 95 hits <= frozen baseline (43 allowlisted paths)`。
- `upstream-gate check`：**rc=0，FAIL=0，WARN=4，SKIP=0**。WARN 逐条：
  - `U4` 查重有 7 条邻域命中、已给 `new:` 理由（Gate 对另起一线给 WARN）；
  - `U10` 无 `Signed-off-by`（ATL 不要求 DCO，r104/r116 抽查 0/20）；
  - `U12` 未给 `--flood-evidence`（issue 仅 WARN）；
  - `U15` 未给 `--reviewed-by`（独立审核尚未完成，故意留待审核后填）。
- 工作区：`git status --short` 仅显示 3 个新文件（提交前），提交后 `git status` 干净；本地 commit 中文题名、**不 push**。

## §4 待审核点（独立子代理 / 用户外发门前逐条过）

> 2026-12-20 独立审核（记录在审核仓 `reports/review-external-drafts-20261220.md`）已改 3 处：披露行补 human-in-the-loop
>（`; reviewed and edited by the author.`）、`parseTargetSdkInt()` 前标 `a new`（上游尚不存在）、长度从 1194 → 1196 字符（仍 ≤1200）。
> 其余待审点（#44 呼应、读数是否重跑、外发门）仍未关闭。

1. **口径问法**：issue 只问「`RESOURCES_SDK_INT` 是否应取 `targetSdkVersion`（代理值），或改取平台 SDK 常量」是否足够中性；是否要补一句「已读 `#44`（`SDK_INT` 过低旧 issue）」显式呼应（现正文受 ≤1200 字符硬线所限未加，可在 EVIDENCE 里有判读）。
2. **是否过度暗示方案**：正文提到 `EarlyPackageParser.parseTargetSdkInt()` 与 `max(minSdk, targetSdkVersion)`，是流程性读数而非直接提 MR；若维护者更希望先不给具体实现，可考虑删去方法名（但会少一个 file:line 证据锚点）。
3. **正文措辞人工润色**：按 `upstream-pr-etiquette` §6，外发文本须用户人工润色/逐字确认；AI 披露行保留 `Assisted-by: pi coding agent (LLM); reviewed and edited by the author.`，不加免责段落。
4. **门禁 WARN**：`U10`/`U12` 属 ATL issue 可接受项；`U15 --reviewed-by` 应在独立审核完成后补填并重跑（`--no-receipt` 仍保留，外发前由外发流程按规则生成 receipt）。
5. **真实读数复现范围**：本轮未重跑 APK，读数来自 r74 已封账报告；若审核要求「本机重跑复现」，需先恢复 `out/atl-r74` 证据目录或重建前缀（属环境重跑，需单独授权）。
6. **投递后动作**：实际投递需用户外发门批准；投后按路线 1 S3 判据回读 `#iid`/URL/创建时间/逐字节一致并新建 `SENT.md`；`TASKS/next/T109.md` 台账不在本 lane 写面，请父会话补记。
