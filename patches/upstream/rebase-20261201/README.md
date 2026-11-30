# M2 / M1-U6 / M4-c 重做备料（2026-12-01 lane，rebase 到 mainline `7.4-rc5`）

> **STATUS: DRAFT（非邮件；本轮零投递）**。目录只含「已 rebase 且重新过门禁」的补丁文本 + 账。
> 投递口径仍按 `TASKS/UPSTREAM.md` §7（默认允许 + 发完报备），但本轮任务显式 hold（用户 11-29 19:x 裁决：等逐字确认）。
> 本目录**不覆盖**任何原目录；原件（已实发、已进 lore 的证物）保持不动。

## 1. 基线与复现

| 项 | 值 |
|---|---|
| remote | `mainline` = `https://github.com/torvalds/linux`（HTTP；**未碰 `gh443`/`torvalds` 两个 ssh remote**） |
| 取法 | `timeout -k 5 300 git -C build/daily fetch --depth=50 mainline master` |
| commit | `fe6ff8d5d675c01793b9f051d16055dd4aa75244` |
| tag/describe | `v7.4-rc4-512-gfe6ff8d5d675c`（=`Linux 7.4-rc5`） |
| `make kernelversion` | **`7.4.0-rc5`** |
| 提交时间 | 2026-11-29T14:20:14-0800 |
| 工作树 | `wt/rel-20261130-rebase`（`git worktree add … <sha>`，**未动 build/daily 的 checkout**；收工已 `worktree remove --force`） |
| 备料时刻 | 2026-11-30T13:4xZ |

```sh
cd /home/xuqianhui/y700-elden
timeout -k 5 300 git -C build/daily fetch --depth=50 mainline master
timeout -k 5 300 git -C build/daily worktree add /home/xuqianhui/y700-elden/wt/rel-20261130-rebase fe6ff8d5d675c01793b9f051d16055dd4aa75244
cd wt/rel-20261130-rebase && make kernelversion && git describe --tags HEAD
```

## 2. 逐件 apply 结果（6 个补丁文件，6/6 干净）

`git apply --check -v` 与 `git am` 在 `fe6ff8d5d675c` 上**同轮各跑一次**；下表的「偏移」= `git apply -v` 打印的行偏移。

| 件 | 本目录文件 | 源目录（已发件） | `git apply --check` | `git am` | 偏移 | diffstat |
|---|---|---|---|---|---|---|
| A2 battmgr `do not report power_now` | `a2-battmgr/0001-…power_now-on.patch` | `m2-a2-linuxnext-20261027/0001-…` | **rc=0** | **rc=0** | 0（5/5 hunk 零偏移） | 1 file, +27 −2 |
| P3 dpu gamma `reject undersized LUT` | `p3-dpu-gamma/0001-…gamma-LUT-blobs.patch` | `dpu-gamma-lut-v2-20261113-sent-20261117/0001-…` | **rc=0** | **rc=0** | 0 | 1 file, +15 |
| M1-U6 `release the DTB firmware` | `m1-u6-pas-dtbfw/0001-…DTB-firmware-af.patch` | `m1-pas-dtbfw-20261027/0001-…` | **rc=0** | **rc=0** | hunk#1 → 115（+21）、hunk#2 → 269（+28） | 1 file, +5 −4 |
| M4-c camss 1/2 `csid unwind` | `m4-c-camss-v2/0001-…through-a-.patch` | `m4-camss-v2-20261031/v2-0001-…` | **rc=0** | **rc=0** | 0 | 1 file, +45 −37 |
| M4-c camss 2/2 `video stream helper` | `m4-c-camss-v2/0002-…into.patch` | `m4-camss-v2-20261031/v2-0002-…` | **rc=0** | **rc=0** | 0 | 1 file, +109 −69（含 helper 搬移） |
| （对照）A1 GC 块 | —（不复制，已判废） | `m2-2026-10-13/0001-drm-msm-dpu-add-the-missing-GC-block…` | **rc=1**（`dpu_hw_catalog.c:428` 冲突） | — | — | 见 §4 |

补充（A2 的旧代，备用而非现役）：`m2-2026-10-13/0001-power-supply-…power_now-on.patch`（10-13 首发件）在 rc5 上 `rc=0`
但偏移 hunk#2/#3 +1、#4/#5 +27；现役是 10-27 重发件（上表第一行），**不要用 10-13 件重发**。

`git diff --stat fe6ff8d5d675c HEAD`（四组全部 `git am` 后）：

```
 drivers/gpu/drm/msm/disp/dpu1/dpu_crtc.c        |  15 ++++
 drivers/media/platform/qcom/camss/camss-csid.c  |  45 +++++-----
 drivers/media/platform/qcom/camss/camss-video.c | 109 ++++++++++++++----------
 drivers/power/supply/qcom_battmgr.c             |  29 ++++++-
 drivers/remoteproc/qcom_q6v5_pas.c              |   9 +-
 5 files changed, 132 insertions(+), 75 deletions(-)
```

## 3. 与源件的差异（只有三种，全是 rebase 副作用）

逐件 `diff <(awk '/^diff --git/{p=1} p' 源件) <(awk '/^diff --git/{p=1} p' 本目录件)`：

1. `index` 行的 blob 哈希（基线换了，正常）；
2. 尾部署名 `-- \n2.53.0` 被 `format-patch --no-signature` 去掉；
3. **仅 M1-U6** 有 hunk 头行号变化（`@@ -94,7` → `@@ -115,7`），**正文一字未改**。

⇒ 代码内容与已发件**逐字节相同**；本目录的价值在「基线 = rc5 + 门禁账」，而不在新内容。
A2 与本轮之前（11-29T09:19:17Z）已实发的 `[PATCH v3]`（基线 `7.4-rc4`）同样只差 index 行。

## 4. 门禁

见 `GATES.md`（checkpatch 逐条、DT 门 N/A 的理由、内容级 grep 的三树取数命令）。

## 5. 使用方式（12-09 判据触发后）

| 件 | 现役已发件 | 12-09 若仍静默的正确动作 |
|---|---|---|
| A2 | v3 `20261129091917.1324744-1-…`（11-29T09:19:17Z，rc4 基线） | **只发 ping**，不要再投；本目录件留给「v3 之后的再 rebase」 |
| P3 | v2 `20261117052046.32092-1-…` + 11-29 ping | 发 v3（零代码改动），用本目录件 + `out/mail-20261129/p3-gamma-v3-resend-draft.txt` |
| M1-U6 | v1 `20261027132944.242550-1-…`（从未 ping） | **首封 ping**；若维护者要求 rebase 再用本目录件重投 v2 |
| M4-c | v2 系列 `20261031041154.308030-*` | 先在 M4 lane 逐条回 Loic（11-02T09:22:10Z），再 ping；**不要盲目重投 v3** |

版本前缀（`[PATCH v2]`/`[PATCH v3]`）与 In-Reply-To 由发送时的 `git send-email` 参数决定，本目录件**不预置**。
