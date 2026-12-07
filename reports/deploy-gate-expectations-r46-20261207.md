# deploy 门期望值对齐设备现态（OSK 包名 / pms 版本允许集）— 第四十六轮 lane a（2026-12-07）

> 来源 = 第四十五轮 lane a 的同趟发现（`reports/kbd-grid-dedup-r45-20261207.md` §3 的 D1/D3）。
> 两条 MISS **不是设备坏，是门的期望值停在旧栈**；D2（语音输入 `--selftest` 红，STT 件/模型不在位）归人，本轮不动。

## 1. 结论

| 项 | 改前 | 改后 |
|---|---|---|
| `deploy-desktop-shell.sh --check` MISS 清单 | 3 条：`phosh-osk-stub` / 语音输入 `--selftest` 红 / `pms 0.59.0-1（期望 0.55.0-elden1）` | **1 条**：只剩语音输入（STT 件，归人） |
| `§2 包盘点` | `MISS phosh-osk-stub` | `ok phosh-osk-stevia` |
| `§24 移动设置` | `MISS 版本 0.59.0-1（期望 0.55.0-elden1）` | `ok 版本 = 0.59.0-1（允许集：0.55.0-elden1 0.59.0-1）` + 其余 5 条事实判据仍全 `ok` |
| `scripts/doctor/22-desktop-chain.py`（check-doctor §22） | 要求 PKGS 含 `phosh-osk-stub` | 要求 `phosh-osk-stevia`；反作弊自检（删包）仍 5/5 抓到 |

## 2. 改动

`scripts/deploy-desktop-shell.sh`
- `PKGS`：`phosh-osk-stub` → **`phosh-osk-stevia`**（phosh 0.59 栈改名；`#682` 的事故语义不变 = 没有 OSK 会话总线必黑底转圈）。
  条目数改前实测 **12**，改后仍 12（不丢件）。头注 a) 与「回归门」注释同步。
- §24：新增 `PMS_VER_OK="0.55.0-elden1 0.59.0-1"` + 谓词 `pms_ver_ok()`，三处比较改用它（check / run 前置 / 装后复查）。
  依据 = `T88` 裁决「长期基线 = 对齐发行版全量包」：设备现态是**官方** `phosh-mobile-settings 0.59.0-1`。
  `0.46`（trixie 仓库版）仍必须拒 —— 它绑 `sm.puri.phosh.plugins`，phosh 0.59 已改名 `mobi.phosh.shell.plugins`（启动即 GLib-GIO-ERROR）。
  run 档逻辑保持「不在允许集才装自编 0.55.0-elden1 件」，**不会把官方包降级**。

`scripts/doctor/22-desktop-chain.py`
- `PKG_REQUIRED` / `ANCHORS(#682)` / 文档字符串 / 输出文案 / 反作弊自检的删包目标全部由 `phosh-osk-stub` 换成 `phosh-osk-stevia`（否则 §22 会在改完 deploy 后立刻假红）。

## 3. 判据与原始读数

```bash
bash -n scripts/deploy-desktop-shell.sh                 # rc=0

# 谓词自证（口径从脚本里现取，不另写一份）：允许集过、0.46/空 被拒
fn=$( { sed -n '/^PMS_VER_OK=/p' scripts/deploy-desktop-shell.sh; \
        sed -n '/^pms_ver_ok()/,/^}/p' scripts/deploy-desktop-shell.sh; } )
bash -c "$fn; pms_ver_ok 0.59.0-1 && echo ok1; pms_ver_ok 0.55.0-elden1 && echo ok2; \
         pms_ver_ok 0.46.0-1 || echo reject46; pms_ver_ok '' || echo rejectEmpty"
# ok1 / ok2 / reject46 / rejectEmpty

python3 scripts/doctor/22-desktop-chain.py | tail -6
#   [ok] 反作弊自检：删 phosh-osk-stevia ⇒ 抓到了：[FAIL] PKGS 缺必需包：phosh-osk-stevia（…）
#   [ok] 反作弊自检通过（5/5）

bash scripts/deploy-desktop-shell.sh --check > /tmp/deploy-check-r46.log 2>&1; echo rc=$?
# rc=1（只剩语音输入那条）
grep -E '^  (MISS|no) ' /tmp/deploy-check-r46.log
#   MISS  设备上 --selftest 红 ⇒ 看 /tmp/voice-st.log（STT 件不在位也会计 FAIL，先推 whisper-cli/模型）
sed -n '/^== 24)/,+4p' /tmp/deploy-check-r46.log
# == 24) 移动设置（phosh-mobile-settings：允许集 0.55.0-elden1 / 官方 0.59.0-1，…）==
#   ok    phosh-mobile-settings 版本 = 0.59.0-1（允许集：0.55.0-elden1 0.59.0-1）
#   ok    二进制 /usr/bin/phosh-mobile-settings 在位
#   ok    应用网格入口 mobi.phosh.MobileSettings.desktop 在位
#   ok    gschema 件 mobi.phosh.MobileSettings 在位
```

改前读数（同命令，第四十五轮存档）：`/tmp/deploy-check-r45.log` 第 11 / 97 / 106 行 = 三条 MISS（osk-stub / voice / pms 版本）。

## 4. 仍未绿的一条（归人）

`§22 语音输入`：`MISS 设备上 --selftest 红 ⇒ 看 /tmp/voice-st.log（STT 件不在位也会计 FAIL，先推 whisper-cli/模型）`
⇒ 需要 STT 件 + 模型（体积/来源由人定），不进本轮；已在报告与 `TASKS/NEXT.md` 的 D2 项里记账。

## 5. 回退

`git checkout -- scripts/deploy-desktop-shell.sh scripts/doctor/22-desktop-chain.py`（本轮无设备写入）。
