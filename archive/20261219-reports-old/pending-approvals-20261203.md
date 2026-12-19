# 待人工 / 待外发清单（2026-12-03 22:35Z，第四轮收口时点）

> 来源 = `archive/20261219-reports-old/upstream-ready-check-20261203.md`(A)、`reports/d10-monitor-20261203-f.md`(B)、`archive/20261219-reports-old/droidloom-issue48-20261203.md`(D)、`out/mail-20261203/`(文稿 lane)、`archive/20261219-reports-old/outbound-review-20261203.md`。
> 口径：能机检且无风险的一律已做；本表只列**需要人点头**或**需要外部凭据/设备**的项。

## A. 需要你先裁决（挡住下游）
| # | 裁决点 | 选项 | 影响 |
|---|---|---|---|
| A1 ✅ | **panel v3 4/4 应对**（Neil：「This is a hack, fix it in the core instead」） | ① A 案：保留守卫 + 说明契约变更应单独成补丁 + 愿另发（`out/mail-20261203/panel-v3-4of4-reply-A.txt`）；② **B 案（文稿 lane 推荐）**：撤回 4/4、保留 1/4–3/4 等取件，另开 v4 做 core（`…-reply-B.txt`） | **★技术前提更正（2026-12-03 22:4x，文稿 lane 自核 `drm_panel.c`）**：core 的 `prepare/enable` 确实是 void 且丢错误（行 661/679、763/780），但 **core 已用 `panel->prepared` 记住失败**（行 681）⇒ 「panel 侧守卫不可省」不成立，core 侧可实现 ⇒ **推荐 B 案**。发送前须重核 `drm-misc-next` 的 `drm_panel.c` 行号（本轮只在 mainline 验过） |
| A2 ✅ | **发信总闸**：12-02「上游暂不发邮件」是否恢复 | **已解除**（2026-12-03 用户：「今天开始邮件可以发」） | 已解除 |

## B. 纯外发（草稿已就绪，政策放行 + 你批准即可发）
| # | 件 | 草稿 | 触发 |
|---|---|---|---|
| B1 ✅ | panel 4/4 回信 | `panel-v3-4of4-reply-B.txt` | **已发 2026-12-03T14:37Z**，MID `<179630866361.3175134…>`，报备 `out/mail-20261203/SENT.md` §1 |
| B2 ✅ | 回 Loic：camss v2 四条意见 | `m4c-loic-reply.txt` | **已发 2026-12-03T14:37:49Z**，MID `<179630866936.3175234…>`（Sent Items UID 498），报备同上 §2 |
| B3 | A2 battmgr 第二封 ping | `ping-a2-battmgr.txt` | **2026-12-09 起**且线程仍无人类回帖 |
| B4 | P3 gamma LUT 第二封 ping | `ping-p3-gamma-lut.txt` | 同上 |
| ~~B5~~ | **M1-U6 q6v5_pas ping = ⛔ 撤回不发** | `ping-m1u6-pas.WITHHELD-20261203.txt` | **撞车**：Gopikrishna Garmidi 2026-11-27 已投同一 hunk（state=new / 0 回帖），语义与我方 v1 相同 ⇒ 先裁「合流/撤回」，不能再发「没人理」的 ping |
| B6 | aw86927 ping | `ping-aw86927.txt` | **2026-12-10 起**且 v4 线程仍无人类回 |
| B7 | elden DTS v10 ping（不发 v11） | `ping-elden-dts-v10.txt` | **2026-12-10 起**且 `qcom.yaml` 仍 0 个 `elden` |

## B′. 落点缺陷（投错了收件面，来自 `archive/20261219-reports-old/upstream-routing-audit-20261203.md`）
| # | 件 | 缺陷 | 补救 |
|---|---|---|---|
| B′1 | M4-c camss v2 | **漏 `Mauro Carvalho Chehab <mchehab@kernel.org>`**；Bryan 现用 `bod@kernel.org`（旧地址仍活） | 下一版/重投时补；已发的 Loic 回信也漏他，但线程内可接受 |
| B′2 | M11 pstore 1/2 | `0001` 改 `init/initramfs.c`，**漏 `linux-fsdevel` + Viro/Brauner/Jan Kara**；且不该 Cc `linux-arm-msm`（噪声） | 12-14 若出 v2 时补；**不存在 `linux-pstore` 列表**（MAINTAINERS 无 `L:`，lore 404） |
| B′3 | M3 dwc3 v17 1/3 | binding 文件**漏 `Felipe Balbi`** | 下一版补 |
| B′4 | G-E2 aw86927 v4 | **Lee Jones 11-27 起 10 连发**在改同一驱动（`aw86927`） | ping 前先查他的系列是否覆盖我方改动 |

## C. 需外发但走 issue/评论（非邮件，仍要你批）
| # | 落点 | 内容 | 依据 |
|---|---|---|---|
| C1 | fd.o `wayland-protocols#343` | `RAOF` 质疑「为何牵连合成器」+ `agx` 指描述里 phosh/phoc 链接 404 + `nav-back` 事件 vs 手势两分法 ⇒ **改描述 + 回应** | B §3 |
| C2 | droidloom `#58` | DNS 硬编码半边（唯一「继续投」项） | D 三态 |
| C3 | droidloom `#83` / `#74` / `#69` / `#79` | 回复；`#79` 上游要我方**拉伸截图** | D |
| C4 | salsa `#62` | **已定（2026-12-03 23:0xZ）**：note `841321` = 我方 `xuqianhui` 13:05:18Z 的技术回复（内容：指 `mobian-sdm845-6.12` 的 `sdm845/0033` 仍带旧上下文），归属 = **当日 13:0xZ 的 Mobian CI 会话**，非第四轮 lane。凭据已找到：`secret-tool search server debian` → label `gitlab: salsa.debian.org (xuqianhui) [pat]`；另有 `host=salsa.debian.org`（git oauth2 凭据）。API 实测 200 |

## D. 需设备/凭据（不是发信，但卡在这）
| # | 项 | 缺什么 |
|---|---|---|
| D1 | droidloom release **57 复测**（`#74`） | 设备窗 + 失败要 `WAYLAND_DEBUG=1` |
| D2 | cell-net 真 reboot 验证（E 报告 5 项） | 设备窗（会断桌面 1–2 min） |
| D3 | droid-juicer `!46` 若维护者要来源证明 | 切 Android 回读 `modem` 分区清单 |
| D4 | salsa 相关操作（Mobian CI、`#62`） | **已解决**：`secret-tool lookup server debian` 即为有效 PAT（`/api/v4/user` → 200）；token 值不入仓 |

## E. 等对方，不需要你动
stevia `!348`（0 note）· phosh `#1329`（已答）· droid-juicer `!46`（1 note）· dwc3 v17 · elden v10 · aw88461 v3 · nt36536 v5 · M6 DSI-PHY v3（有 Dmitry R-b）· M11 pstore（12-14 再评一次）· G-E3（已裁，不发厂商函）

## F. 本轮已裁决（不需你点头，已落盘）
| # | 事项 | 裁决 | 产物 |
|---|---|---|---|
| F1 | blob 漂移门禁接线到哪 | **不接 `check-doctor`**（联网 + 3–5 min + rc=2 无二元位置）；接 `send-preflight.sh` **opt-in G7**（`--with-blob-drift` 默认关 / `--blob-drift-strict` 把不可核也判红） | commit `81eabb106e`，验收 `archive/20261219-reports-old/upstream-blob-drift-gate-20261203.md`，receipt `reports/artifacts/send-preflight/g7-*.txt` |
| F2 | 给已有系列补 `BASELINE.tsv` | **不批量写**（等于把已漂现值钉成基线 = 把漂移合法化）；只对「确认换基线」的件单独写 | 同上 §5 |
| F3 | panel v3 1/4–3/4 | **只等不催**（Neil 取件窗口 ~12-17）；12-09/12-10 的 5 封 ping 维持「先等」 | `out/mail-20261203/` |

## G. 2026-12-04 第六轮新增（等你的动作）
| # | 事项 | 现状 | 需要你做什么 |
|---|---|---|---|
| G1 | **drm/panel core v2（`[PATCH v2]`，sashiko 3 条全判真并修好）** | 备件 = `patches/upstream/drm-panel-failed-state-v5-20261204/`；四道门 rc=0（apply@真 drm-misc-next / checkpatch --strict 0E0W / msg-style GREEN / `drm_panel.o` W=1 编译）+ 漂移门 NO-DRIFT；v1 已发（patchwork `15051099`） | 过一眼 → `scripts/send-approval.sh --request --series patches/upstream/drm-panel-failed-state-v5-20261204`，批准后由 `--approve --by <你>` 放行（**未批准前不发**） |
| G2 | T82 `0002` 裁决已出 = **不做**（保持下游 4 条精确 ID） | `archive/20261219-reports-old/t82-0002-smmu-smr-20261204.md` | 无需动作，除非你不同意这条裁决 |
| G3 | USTC IMAP 对账（D10 盲区） | 无图形会话 ⇒ keyring 锁死，本轮邮件面只能 lore + Outlook 降级证据 | 图形登录解锁一次后，下一轮补 `2026-12-03T14:15:05Z` 起的 INBOX/Junk/Sent UID 对账 |
| G4 | 机器人评审口径覆盖缺口 | 全扫 rc=2「未核 35」中，已确认新发系列（如 `15051099`）不在缓存 ⇒ 靠 patchwork comments 面补 | 无需动作；若要彻底消债，需给 `scripts/bot-review-check.py` 补「按 patchwork 全量 series 反查」的模式（可下一轮立项） |
