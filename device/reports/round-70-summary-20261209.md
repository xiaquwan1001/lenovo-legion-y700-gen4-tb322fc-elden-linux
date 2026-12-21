# 第七十轮一页读数（2026-12-09）

派单 = `.pi/plans/2026-12-09-第七十轮/PLAN.md`；过程 = `TASKS/sessions/2026-12-09-第七十轮.md`。
三条 lane：**a** T113（cell 出网 + PI 读数）、**e** Krzysztof 线程、**h** 仓库整理（L1 自派 4 叶，由父会话交办）。
外加一件用户当场交办：**phosh !2018 CI 修复**。

## 0. 结论数字

| 项 | 读数 | 判据 |
|---|---|---|
| T113 判据① | cell→`droidguard.googleapis.com:443` **通**（阴性对照：直连 8 s Timeout / 0 B） | `out/t113-r70/logs/10-negative-chello.txt` vs `16-cell-tlsprobe.txt`（TLS 1.3 / `PEER-CN=upload.video.google.com` / `ISSUER=WE2`） |
| T113 判据② | SPIC 回 **`deviceRecognitionVerdict: []`**，`MEETS_*` 命中 0，归纳 `NO_INTEGRITY` | `out/t113-r70/spic-json.png`、`logs/spic-ui8.xml`（nonce `7Op9AKHF…a8DU`、`timestampMillis=1796809996800`）、`logs/spic-logcat2.txt` |
| T113 判据③ | 2026-12-09 / release 61 / sdk 37 / GMS 26.15.32 / Phonesky 50.7.34 | `logs/spic-ui8.xml` + 报告 §3 |
| T113 判据④（回滚） | `net-selfheal --check` **rc=0**；release 61；`Android is ready`；包数 **139**；gms **0**；nft **6 张原表**；无 28/8 路由；`/data/local/tmp/mihomo-t113` 已删 | 报告 §5（L0 锁内独立复跑） |
| phosh !2018 CI | pipeline **1161994**（sha `aed8d78`）= **18 success / 0 failed / 2 manual**；`commit-log-check` **success** | jobs API（`7503409`） |
| Krzysztof 线程 | 他那封 = **回 v4**（`2026-12-09T08:04:03Z`，MID `<20261209-manipulative-cinnamon-lizard-0afd8c@quoll>`）；v5 已关掉 12-05 三条；回信 **12-10** approved | `reports/wcn7861-krzysztof-thread-r70-20261209.md` |
| H19 | **A（fallback pair）** 用户裁定；AI 披露已进 v5 补丁（sha `cd8f43f1…890d` → `389cb8f9…1080`） | `TASKS/HUMAN.md` H19、`v5/BASELINE.tsv` |
| 仓库整理 | 死链 8 修 / 死脚本 30 登记 / 移件 12；**`out/boot-elden.img` 实为 lts72-dsc 实验内核**（在机 vk200 三列 PASS）；7 处现役脚本过时构建命令 | `reports/repo-hygiene-r70-20261209.md` |
| 门 | `gate.sh --lane a` **11 PASS/0 FAIL**；`--lane e` **6 PASS/0 FAIL**；`--selftest` 2 PASS | 本文件同级 `gate.sh` |

## 1. T113 通路形态（关键设计，替代原派单建议）

```
cell netns OUTPUT nat: tcp 80/443 → 127.0.0.1:7893, tcp+udp 53 → 127.0.0.1:7874, udp 443 reject（促 TCP 回退）
   → cell 内 mihomo（redir-port 7893 + fake-ip DNS 7874，单条 MATCH,ws）
   → 工作站 mixed-port 17890 → 真实出口
```

**为什么不在宿主 `dlh1001` 上 `prerouting`**（原派单建议，实测否决）：
1. `inet droidloom_u1001` 的 input 链 drop 全部 `iif=dlh1001` 的 INPUT（只放行 adb 回包），supervisor 表禁改 ⇒ dnat 到宿主本机监听到不了 socket；
2. 本内核**没有 `nft_redir` 模块**（`redirect` 语句不可用），只能 dnat，而 dnat 到工作站会丢 `SO_ORIGINAL_DST` ⇒ 透明代理断链。

⇒ 唯一同时满足「不改 supervisor 表 + 保住原始目的地址」的位置 = **cell netns 的 OUTPUT nat**（dnat 到 127.0.0.1 经 lo 回 INPUT 绕开 drop；netns 消亡即自动回滚）。
工具 = `scripts/cell-egress-proxy.sh`（`apply/revert/check/--selftest`，sha256 `afa15897…b782`）。

## 2. T113 对 G2 C2 的意义

- 阻断②（**环境性**）**已打掉并复验**：有真实 verdict 回包，不再是 `-17` 超时。
- 阻断①（**无 TEE 证明锚**）**结构性不变**：`deviceRecognitionVerdict = []` 就是 Google 对本环境的判定 ⇒ **有读数，仍进不了 DEVICE/BASIC 档**，C2 等级不变（不再"不可测"）。
- Widevine 仍 ClearKey-only（`media.drm` 服务不存在），本实验不涉及。

## 3. 未做 / 显式划边

1. **未做有账号登录的 PI**（无 Google 账号登录，`accountDetails` 恒 `UNEVALUATED`）；`appIntegrity` 也恒 `UNEVALUATED`（自签 SPIC 变体）。
2. **未做长时间稳定性**：单次读数（09:53Z），未做 N 次重复或 24 h 稳定性。
3. **未把通路做成常驻件**：`cell-egress-proxy.sh apply` 是实验形态，收尾已 revert；若将来要常驻，需接 systemd unit 并按 `droidloom-cell-net` 的形态过门（未立项）。
4. `deviceRecognitionVerdict` 为空**不等于**「Google 拒绝」——它是本环境（无 TEE、自签 app）下的真实判定，归因见 T113 阻断①。

## 4. 四件与本轮无关但必须记录的发现（来自仓库整理 lane）

1. **`out/boot-elden.img` 实为 lts72-dsc 实验内核**（sha256 已独立复核）——名字与内容不符，勿当基线用；在机 vk200 本身三列对齐 PASS。
2. 现役脚本 **7 处过时构建命令**（`deploy-v4l2loopback.sh:64` 的 `-j26`、`rambuild` 绕 `kbuild()` 等）——待整改（未执行，需授权）。
3. `.pi/trash/` 新增 12 件（`2026-12-09-repo-hygiene/`，MANIFEST 可还原）。
4. 文档死链 8 处已修（5 个文件），`docs-health` 复跑全绿。
