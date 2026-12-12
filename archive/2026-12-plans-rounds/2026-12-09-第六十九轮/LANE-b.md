# LANE-b 回执（phosh/phoc，2026-12-09 第六十九轮）

## 结论
PASS。① 四项 GitLab 只读跟进全部拿到原始读数（!2018 / #1165 / !2013 / phoc#125）；!2018 无新评审意见 ⇒ **本轮未改版**，未跑构建。
② T28 断点函数级定因落 reports/t28-relay-r69-20261209.md（函数+行号+一条可上机实验）。零评论、零 push、零 commit、未碰设备。

## 产物路径
- reports/phosh-phoc-follow-r69-20261209.md（态势 4 行表 + 出口口径 + pipeline 读数）
- reports/t28-relay-r69-20261209.md（T28 定因）
- 原始读数（临时区）：/tmp/f2018.json /tmp/f2018n.json /tmp/f1165*.json /tmp/f2013*.json /tmp/f125*.json、/tmp/r69b-cm.json
- 源码行号基准树：build/phoc-mr-20261128/（input-method-relay.c、input-popup.c、subprojects/wlroots-0.20.x/types/wlr_input_method_v2.c）

## 关键数字
- 出口：IPv6 直连带 token = 8/8 端点 HTTP 200；不带 token 单端点 = 406（varnish cache-nrt）；代理 127.0.0.1:7890 对 GNOME = TLS unexpected_eof（本轮不可用）。
- !2018：opened、sha ba689419、notes(非系统)=0、head_pipeline id=1161145 status=manual（Blocked，12-08T01:12Z 起）。
- #1165：末条我方 12-08T01:04:53Z（guidog 末条 12-07T15:11:37Z，之后无新评论）。
- !2013：closed（11-30，guidog 判移 p-m-s）；phoc#125：opened、末条 11-28T09:42Z（等我方走 wayland #343）。
- T28：断点 = phoc_input_popup_update_position()（input-popup.c:83）三早退 :90/:95/:102 + relay_send_im_done 门A（relay.c:231）；nested 已证链路通。

## 复现命令
- gate：`bash .pi/plans/2026-12-09-第六十九轮/gate.sh --lane b`（本轮 rc=0，PASS=8 FAIL=0 SKIP=0）
- GitLab 读：见 reports/phosh-phoc-follow-r69-20261209.md §4（curl -6 --noproxy '*' --interface eno1 + PRIVATE-TOKEN）
- comm-monitor：`python3 scripts/comm-monitor.py --since 2026-12-08T00:00:00Z --json`（04:52:15Z 跑通 gitlab face changed=[phosh!2018, phosh#1165]）
