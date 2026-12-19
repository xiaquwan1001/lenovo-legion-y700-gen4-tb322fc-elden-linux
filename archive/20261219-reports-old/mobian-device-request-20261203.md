# Research: Mobian 设备支持请求（sm8750 / Lenovo Y700 Gen 4 "elden"）— 查重 + 落点 + 备料

## Summary

Mobian 侧**没有任何** sm8750 / TB322FC / elden / Lenovo Y700 的设备支持线索：6 个关键词 × issue/MR/分支三面 + 组级搜索，命中集**恒等于我们自己 2026-11-29 开的 `qcom-linux#61`**（1 条评论、无维护者回复）。两处事实迫使请求改口：上游当下维护的是 **7.3 线**分支（不是 #61 里提的 7.2），且 payload 惯例是 `debian/patches/<soc>/` quilt（不是我们 fork 上的树内 162 文件提交）。四个落点中只有 `droid-juicer` 的 `lenovo,elden.toml` 不依赖 Mobian 建分支，其余（内核 MR、`sm8750-support` 包）都被「维护者先定分支/版本」阻塞。

## Findings

1. **查重：Mobian 全组只有我们自己的 #61，无第三方先例。**
   `GET /projects/Mobian-team%2Fdevices%2Fkernels%2Fqcom-linux/issues?search={sm8750,SM8750,elden,TB322FC,Y700,Lenovo}` 全部 HTTP 200、命中 1 条且都是 `#61`；阴性对照 `search=lgion` 命中 0（证明 search 参数真在过滤，不是忽略参数返回全表）。全量 issue 61 条、MR 63 条（标题含 `8750` 的 0 条）、分支 54 条（含 `8750` 的 0 条）。组级 `groups/Mobian-team/{issues,merge_requests}?search=sm8750|elden` → issue 各 1（仍是 #61）、MR 各 **0**。
   来源：<https://salsa.debian.org/api/v4/projects/Mobian-team%2Fdevices%2Fkernels%2Fqcom-linux>（API），原始输出 `out/mobian-device-request-20261203/dedupe-raw.txt`
   · 支持：**直接证据** · 置信度：**high**

2. **`#61` 至今无维护者回复；评论正文本轮取不到。**
   `GET /issues/61` → `state=opened`、`user_notes_count=1`、`created_at 2026-11-29T13:01:48Z`、`updated_at 2026-11-30T03:11:32Z`（未再更新）。`GET /issues/61/notes` → **HTTP 401**（salsa 的 note 接口要认证），issue 页面 HTML 的 note 是前端渲染（页面 200、63 700 B，但 `data-note-id` 0 命中）⇒ 11-30 那条追问的确切措辞无法复核，只能信 `TASKS/next/T41.md` 的转述。
   来源：同上 API + `dedupe-raw.txt`
   · 支持：**直接证据**（计数）/ **推断**（「维护者未表态」——只有计数能证明，不能说「已读待议」） · 置信度：**high**（计数）/ **medium**（语义）

3. **上游分支命名与新近节奏：`mobian-<soc>-<maj.min>`，当下维护 7.3 线。**
   54 个分支里 7.3 线 4 个 SoC：`mobian-sc7280-7.3`（committed 2026-12-02）、`mobian-sdm845-7.3`（2026-12-01）、`mobian-sdm670-7.3`（2026-11-30）、`mobian-sm6350-7.3`（2026-11-23）；另有 `wip/tiol/7.4-sdm845`、在评审的 `!63 7.3-sm6350`。默认分支 = `mobian-sdm845-6.12`。**我们没有 sm8750 分支可指。**
   来源：`.../repository/branches`（API）、`.../merge_requests?state=all`
   · 支持：**直接证据** · 置信度：**high**
   ⇒ 直接后果：#61 首帖提的 `mobian-sm8750-7.2`（基 `v7.2.15`）与上游当下节奏不一致，**版本只能问不能默认**。

4. **payload 惯例 = `debian/patches/<soc>/` quilt 系列，不是树内提交。**
   `mobian-sdm670-7.3` 的 `debian/patches/` = `debian` / `sdm670` / `series`，`debian/patches/sdm670/` 单页 100 枚 `.patch`（`0001-arm64-dts-qcom-sdm670-google-Add-NFC-support.patch`、`0010-arm64-dts-qcom-sdm670-add-adsp.patch` …）；Debian wiki `Mobian/Porting` 原文：「Mobian kernel maintain the patches inside the `debian/patches` folder, applying those using the `gbp pq import` command」。
   来源：`.../repository/tree?path=debian%2Fpatches&ref=mobian-sdm670-7.3`、<https://wiki.debian.org/Mobian/Porting>
   · 支持：**直接证据** · 置信度：**high**
   ⇒ 我们 fork 分支 `mobian-sm8750-7.2`=`48bccc69` 是**树内 3 提交 / 184 文件 / +41197−719** 形态（`TASKS/next/T41.md`），提之前需转 quilt 或主动声明可转。

5. **四个上游落点，逐个都在上游有同名先例。**
   ① `qcom-linux`：`mobian-<soc>-<ver>` 分支 + `debian/patches/<soc>/`；
   ② `mobian-recipes`：`devices/qcom/configs/{sc7280,sdm670,sdm845,sm6350,sm7150,wip}.toml`（**无 sm8750.toml**），设备条目形如 `[[device]] vendor="google" model="blueline"`；内核 `.deb` 可丢 `devices/qcom/packages/`；
   ③ `qcom-support`：`debian/control` 8 个 `Package:`（`qcom-support-common`/`qcom-support`/`sdm845-support`/`sm6350-support`/`sm7150-support`/`sm7225-support`/`sdm670-support`/`sc7280-support`），per-SoC 元包形如 `Depends: linux-image-6.18-sdm670, qcom-support-common` ⇒ **无 `sm8750-support`**；
   ④ `mobian1/droid-juicer`（gitlab.com）：`configs/` 19 个 `vendor,model.toml`，**无 `lenovo,*`**。
   来源：各仓 API tree / raw 文件（HTTP 均 200）
   · 支持：**直接证据** · 置信度：**high**

6. **官方 porting 流程与「没有内核分支时的逃生口」。**
   wiki `Mobian/Porting`（最后修改 2026-09-27）原文要点：「Mobian ships LTS kernel versions (e.g. 6.1/6.6/6.12/6.18) … please use the last available LTS kernel version」（非 LTS 只能进 staging）+ 「add kernel .deb … to `devices/qcom/packages/`」+ `qcom-wip` 设备类型（`mobian-recipes!102`、Mobian 博客 2025-02）。⇒ 存在一条「不起 SoC 分支也能出镜像」的合法路径，这是被拒时的退路。
   来源：<https://wiki.debian.org/Mobian/Porting>（web_fetch 全文）
   · 支持：**直接证据**（引文）· 置信度：**high**

7. **固件不可分发是本请求的硬约束：27 件在位，linux-firmware 只覆盖 5 件，3 块 16 件不可再分发。**
   `DEVICE/CAPABILITIES.md` §0 与 §1 第 5/7/26/27 行：NT36536 触屏固件、WCN7861（ath12k PEACH BDF 8 件 + btqca 5 件）、awinic ACF 均「不可分发」⇒ 镜像在别人机器上必须靠 droid-juicer 从 vendor 分区抽取，而 droid-juicer **没有** `lenovo,*` 配置 ⇒ 这是唯一「提了立刻有用、且不依赖维护者决策」的贡献。
   来源：`DEVICE/CAPABILITIES.md`（本仓，2026-11-27 核实）、`archive/20261219-reports-old/hw-capability-firmware-20261127.md`
   · 支持：**直接证据**（仓内取证记录）· 置信度：**medium-high**（未本轮重跑设备）

8. **新基线事实（请求正文的事实基础）。**
   `/etc/debian_version = forky/sid`、`dpkg --get-selections` **2035** 行 / `^ii` **2030**、桌面栈全为归档件（`phoc 0.59.0-1`、`phosh 0.59.0-1+b1`、`phosh-osk-stevia 0.59.0-1`、`libgmobile0 0.7.5-1`、`mesa-* 26.2.7-1`）、V1–V5 独立重跑一致；残留偏离收敛到 **2 divert + 2 hold**（mesa），另有 T98 的本地 phoc/stevia 两件（IME 线）。
   来源：`archive/20261219-reports-old/forky-baseline-claim-audit-20261202.md` §1.1、`archive/20261219-reports-old/forky-vs-minimal-install-diff-20261202.md` §3.1、`archive/20261219-reports-old/t98-device-acceptance-20261203.md`、`versions/local-bins.tsv`
   · 支持：**直接证据**（仓内已复核读数，本轮沿用、未重跑设备）· 置信度：**high**

9. **草稿只写能在 ⑤ 桶找到上机证据的功能。**
   10 条「working」全部对应 `DEVICE/CAPABILITIES.md` ⑤ 桶或 `TASKS/G1.md` 已收口行（显示 165 Hz/DP、freedreno a830、NT36536、ath12k+BT、WCD939x+双功放+模拟麦、ADSP 传感器、双摄 libcamera 软 ISP、iris VPU35、触觉/充电含旁路/55 thermal/2 remoteproc）；5 条「未验证」也都有出处（s2idle 已验但长时空闲仍在采样 = Q24 口径；libcamera 无闪光灯控制与 sm8750 CAMSS 树外 = `DEVICE/CAPABILITIES.md` M4；iris 上游 node disabled = 桶②；16 件固件 = Finding 7；mesa chip id = T89）。
   来源：`DEVICE/CAPABILITIES.md` §1、`TASKS/G1.md`
   · 支持：**直接证据** · 置信度：**high**

10. **写产物引出的门状态：我的报告已挂指针，`reports/` 仍有 3 篇历史孤儿（不是本轮产生）。**
    `scripts/reports-orphan-check.py --check`：加指针前 `ORPHAN=4`（含我新增的），在 `TASKS/next/T88.md` 增一节指针后 `ORPHAN=3`（`bot-review-sweep-20261203-b.md`、`stevia-059-rebase-device-20261203.md`、`t82-fixdts-prep-20261203.md`，均由 `060843fb0` 提交、未挂角度指针）。
    来源：本机命令输出
    · 支持：**直接证据** · 置信度：**high**

## Contradictions / Missing evidence

- **本仓两份报告对 mainline `sm8750.dtsi` 的 GPU chip id 说法冲突**：`archive/20261219-reports-old/device-probe-20261201.md` 说 `pristine-7.3.6/…/sm8750.dtsi:3773` = **`0x44050001`**；`TASKS/next/T89.md` §2 说上游基线树 `sm8750.dtsi:3773` 与 `a6xx_catalog.c:2709` 都是 **`0x44050000`**（两棵不同树：`build/replay-20261129/pristine-7.3.6` vs `build/daily/...`）。**本轮未裁决**，草稿因此只写「board DT 用 0x44050001、stock mesa 只认 KGSL 路径」，不断言 mainline 写的是哪个。
- **`#61` 评论正文不可得（HTTP 401）**：本轮无法复核 11-30 追问的确切措辞，也无法 100% 排除「维护者私信/IRC 里回过」。
- **wiki「用最后一个 LTS」vs 仓库「7.3 线在活跃维护」**：两者不自洽（7.3 非 LTS）。不静默取一，草稿把它做成显式问题 1。
- **未查**：OFTC `#mobian` / Matrix / debian-mobile 邮件列表（无公开检索 API）；salsa 站内全局搜索（需登录）；`repo.mobian.org` 包表（沿用 12-02 读数）；`mobian-recipes` 的 `devices/qcom/packages/` 实际内容（只列了 configs 与顶层结构）。
- **`DEVICE/CAPABILITIES.md` 与 `DEVICE/README.md` 触觉型号不一致**（`aw86927 ×2` vs `AW86937`）⇒ 草稿回避型号，只写 "haptics"。

## Sources

Kept:
- `salsa.debian.org` 公开 API（qcom-linux issues/MRs/branches/tree、qcom-support control、mobian-recipes tree、组级 search）— 查重与落点的全部一手证据，可复跑（`dedupe-raw.txt`）。
- <https://wiki.debian.org/Mobian/Porting> — 官方 porting 流程、quilt/LTS 要求、`qcom-wip` 逃生口的原文。
- `gitlab.com/api/v4/projects/mobian1%2Fdroid-juicer/repository/tree?path=configs` — 证明 `lenovo,*` 配置为净新增。
- 本仓：`TASKS/next/T41.md`（#61 与 `48bccc69` 全账）、`archive/20261219-reports-old/forky-baseline-claim-audit-20261202.md`、`archive/20261219-reports-old/forky-vs-minimal-install-diff-20261202.md`、`archive/20261219-reports-old/mobian-bengalos-desktop-baseline-20261202.md`、`DEVICE/CAPABILITIES.md`、`DEVICE/README.md`、`TASKS/G1.md`、`TASKS/next/T89.md`、`archive/20261219-reports-old/t98-device-acceptance-20261203.md`。

Rejected:
- Mobian 博客 2025-02 / `mobian-recipes!102`：只作 `qcom-wip` 的旁证（二手转述），不单独支撑结论。
- `repo.mobian.org` 的 Release/Packages：本轮未重跑，12-02 读数已够（Mobian 不重打桌面栈）。

## Next steps

1. 等用户放行后，按 `out/mobian-device-request-20261203/send-plan.md` 的 L0 改 `#61` 正文（不需要别人批，但本轮禁止投递）。
2. **先做 L4**（`lenovo,elden.toml` + 设备上实测 droid-juicer 抽出 16 件固件）——唯一不被维护者决策阻塞的贡献。
3. 版本/分支名等 `#61` 回答；在此之前不 push、不转 quilt（避免白做 1.4 GB 级分支）。
4. 与用户裁决并行：`mesa` chip id `0x44050001` 值得单独立项（freedreno/mesa 落点），不混进 Mobian 请求。

---

## 本轮落盘（父代理接管时看这里）

| 路径 | 内容 |
|---|---|
| `out/mobian-device-request-20261203/draft.md` | 请求正文（英文 56 行，A1 改 `#61` 正文 / A2 新 issue 两种版式）+ 投递前自检 6 条 |
| `out/mobian-device-request-20261203/dedupe.md` | 查重逐面（6 关键词 × 4 面 + 阴性对照 + 盲区） |
| `out/mobian-device-request-20261203/dedupe-raw.txt` | 查重脚本原文 + 原始输出（可复跑） |
| `out/mobian-device-request-20261203/send-plan.md` | 四个落点 × 独立性 × 谁批 × 命令模板（标 DO NOT RUN）× 风险 |
| `archive/20261219-reports-old/mobian-device-request-20261203.md` | 报告（索引 + 判据 + 边界自证） |
| `TASKS/next/T88.md` §5a | 新增指针 + 两条「必须改口的事实」（同时解掉该报告的孤儿判定） |

**未做**（按禁令）：任何投递/评论/推分支/`git commit`/`git push`/写设备/凭据入文件。仓内 `git status` 只多 2 个未跟踪/已改动文件（`archive/20261219-reports-old/mobian-device-request-20261203.md` 新增、`TASKS/next/T88.md` 改动），`out/` 为 gitignore 目录。

---

## 6. 投递尝试（2026-12-03 用户放行「mobian 可发」后）

- 准备完成：正文从 `out/mobian-device-request-20261203/draft.md` §B 逐字抽出 → `out/mobian-send-20261203/body.txt`（3 416 字符 / 68 行），
  标题按 §A1 改为 `[sm8750] Lenovo Legion Y700 Gen 4 (TB322FC) — Debian forky baseline; enablement ready, which base version?`；
  投递前现场复核 `GET /issues/61` = `opened`、`user_notes_count=1`、`updated_at 2026-11-30T03:11:32Z`，原 `description` 2 474 字符已备份到 `out/mobian-send-20261203/issue61-before.json`。
- **投递被凭据挡住**：keyring 里 `salsa.debian.org` 的 PAT（`glpat-…`，2026-11-30 写入）现在
  `GET /api/v4/user` 两种头（`PRIVATE-TOKEN` / `Authorization: Bearer`）均返回 **401 Unauthorized** ⇒ token 已失效/吊销，
  `PUT /issues/61`（改正文）同样 401。仓库里没有第二份 salsa 凭据（`glab` 只登录了 gitlab.com）。
- ⇒ **需要用户**：① 在 salsa 重新签发一次 PAT（scope `api`）后我再投；或 ② 你直接在网页里粘贴 `body.txt` 正文 + 新标题。
  **【已解决】2026-12-03T03:18Z 用户新签 PAT（keyring `label=debian-gitlab-token`/`server=debian`）⇒ 投递成功**：`PUT /issues/61` 200（标题+正文 = 3 415 字符，`updated_at=2026-12-03T03:18:25Z`）、`POST /issues/61/notes` 201（note id **841141**）。旧 PAT 条目已按要求删除（`secret-tool clear host salsa.debian.org` rc=0）。全账 = `out/mobian-send-20261203/SENT.md`。
  两种情况都不影响已备料的 L4（`droid-juicer` 在 **gitlab.com**，`glab` 已登录 `xiaquwan1001`，那条不依赖 salsa PAT）。
- 未发送任何内容；`out/mobian-send-20261203/` 下只有请求体、改前备份与响应码记录。
