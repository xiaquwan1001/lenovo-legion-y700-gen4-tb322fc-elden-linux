# GTK !10837 fork 分支 CI 调参（timeout multiplier）与 pipeline 1174630 验证（2026-12-28）

结论（数字）：**CI 调参已落地并 push 到 fork 41979 分支 `fix-entrycompletion-popup-oscillation`**
（`f9e07ddc77` → `ee5a21397b0ffcd6b1a4d7e93751f08204fdebf5`，仅 `.gitlab-ci.yml` +5 行）；
新 pipeline **1174630** 终态 **failed**（1359 s），但目标 job `gnomeos-x86_64` **7599620 success 1146.48 s**，
`gdk - gtk:memorytexture` **OK 9.148 s**，测试汇总 `Ok 9638 / Fail 0 / Skipped 471`（无 Timeout）。
pipeline 唯一 failed 为 `macos-arm64` **7599627**（`get_sources` 406，既有基础设施故障，与本改动无关）。

## 0 数字结论

- fork 分支：`xuoqianhui1001/gtk`（项目 41979）`fix-entrycompletion-popup-oscillation`；
  新 head **`ee5a21397b0ffcd6b1a4d7e93751f08204fdebf5`**（commit `ci: raise gnomeos test timeout multiplier`，仅 `.gitlab-ci.yml`）。
- 改动内容：`gnomeos-x86_64` **job 级** `MESON_TEST_TIMEOUT_MULTIPLIER: 15`（全局仍 `3`，其他 job 不变）。
  meson 默认 30 s/测试 × 15 = **450 s**（原 90 s），覆盖根因报告估算的慢跑 ~350 s（+27% 余量）。
- 新 pipeline **1174630**（`merge_request_event`，sha `ee5a21397b`，11:43:30Z 创建 → 12:06:11Z 结束，1359 s）：**failed**
  - success 16 / manual 10 / skipped 1 / **failed 1**；
  - `gnomeos-x86_64` job **7599620 success，1146.48 s**（runner `hetzner-3 (donated by GIMP)`；trace 第 3790 行确认 `--timeout-multiplier 15`）；
  - `gdk - gtk:memorytexture`：**OK，9.148 s**（artifacts `meson-logs/testlog-wayland.json`；11360/11360 子测试，`# slow test` 0 条）；
  - 测试阶段：`Ok: 9638 / Fail: 0 / Skipped: 471`，**无 Timeout、无 Summary of Failures**；
  - `fedora-x86_64` job **7599621 success，1344.73 s**（未受 job 级 multiplier 影响，仍全局 3）；
  - 唯一 failed：`macos-arm64` job **7599627**（20.43 s，`get_sources`：
    `fatal: unable to access 'https://gitlab.gnome.org/xuqianhui1001/gtk.git/': The requested URL returned error: 406`，
    与 12-27 记录的上游 MacStadium 406 同错）。
- MR `!10837` 只读回读：`sha=ee5a21397b0ffcd6b1a4d7e93751f08204fdebf5`、`state=opened`、
  `detailed_merge_status=unchecked`、`head_pipeline=1174630 (failed)`；未对 MR/issue/评论做任何写操作。

## 1 改动与 push

- 本地树：`/tmp/gtk10837-rework/repo`（原 rework 工作区，branch `fix-entrycompletion-popup-oscillation` @ `f9e07ddc77`）。
- diff（仅 `.gitlab-ci.yml`）：

```diff
@@ -250,6 +250,11 @@ gnomeos-x86_64:
   image: "quay.io/gnome_infrastructure/gnome-build-meta:gnomeos-devel-nightly"
   variables:
     EXTRA_MESON_FLAGS: "--buildtype=debug --default-library=both"
+    # gdk:memorytexture has 11360 subtests and no GPU is available in this
+    # container, so the bare wayland setup can fall back to a slow software
+    # GL/Vulkan path: normally 11-30s, but ~350s when it hit the 90s timeout
+    # (3x multiplier) on a slow shared runner. Give this job more headroom.
+    MESON_TEST_TIMEOUT_MULTIPLIER: 15
   script:
     - .gitlab-ci/show-info-linux.sh
```

- YAML 校验：`python3 -c 'yaml.safe_load(...)'` 通过；`gnomeos-x86_64.variables.MESON_TEST_TIMEOUT_MULTIPLIER=15`，全局仍 `3`。
- push 命令（token 从 `~/.config/pi-auto/tokens.env` 的 `GITLAB_TOKEN_GNOME` 读，不落盘）：
  `git push https://oauth2:$GITLAB_TOKEN_GNOME@gitlab.gnome.org/xuqianhui1001/gtk.git HEAD:fix-entrycompletion-popup-oscillation`
  → `f9e07ddc77..ee5a21397b HEAD -> fix-entrycompletion-popup-oscillation`（fast-forward，未 force）。

## 2 验证读数（只读 API + artifacts）

证据目录：`phosh/reports/artifacts/gtk-10837-fork-ci-tuning-20261228/`（见其 `README.md`）。

- pipeline 1174630：`at-start` / `final` / `jobs-at-start` / `jobs-final` JSON 均落盘。
- job 7599620 meta、完整 trace（502,843 B）、artifacts zip（4.1 MB，含 148 MB 的 `testlog-wayland.json`）、
  trace 摘要与 `memorytexture` 提取件落盘。
- trace 第 3790 行实证 multiplier 生效：`meson test -C _build --quiet --timeout-multiplier 15 --num-processes 8 ... --setup=wayland ...`。
- 终态 job 枚举：`Counter({'success': 16, 'manual': 10, 'skipped': 1, 'failed': 1})`；唯一 NONOK = `7599627 macos-arm64`
  （allow_failure=false，失败于 `get_sources` 406；trace 4,482 B 落盘）。
- 与 12-27 根因报告对照：同一 `wayland` setup、同一镜像 `gnomeos-devel-nightly`、测试集不变，`memorytexture` 9.15 s（正常范围 11–30 s 内，本次更快）；
  无超时发生，因此**本轮没有触发 450 s 上限**（改动的超时余量是否足够只在慢跑 runner 上才能直接验证）。

## 3 未证实与边界

- **慢跑复现未证实**：新 pipeline 跑在 `hetzner-3`，`memorytexture` 9.148 s 正常速度；450 s 预算相对 90 s 的理论余量按根因报告
  ~350 s 估算设定，但在慢跑 runner（原 `hetzner-1`）上是否真能跑完**未在本轮直接观测**。
- **pipeline 整体仍红**：唯一失败 `macos-arm64`（`get_sources` 406）是 GNOME GitLab / MacStadium 基础设施侧既有故障，
  本轮未处理、也非本改动覆盖范围；因此 `head_pipeline` 仍是 `failed`，上游 MR 闸门是否认这条 pipeline **未证实**。
- **MR head 变化**：fork 分支即上游 MR `!10837` 的 source branch，push 后 MR head 从 `f9e07ddc77` 变为 `ee5a21397b`，
  即 MR diff 现额外包含这条 `.gitlab-ci.yml` CI 调参 commit（用户裁决 (a) 授权「仅 fork 对应分支 CI 改动」；未改 MR 描述/评论/上游代码）。
  如后续希望 MR 只保留功能补丁，需要回退该 commit 或把 CI commit 拆到独立分支（**未做**）。
- `detailed_merge_status=unchecked`（push 后 GitLab 尚未重算/或与 12-27 相同）未进一步验证。
- 网络侧：本轮 `HTTP_PROXY=http://127.0.0.1:7890` 的 mihomo 上游自 ~11:51Z 起不可达（TLS EOF/000，github/google 同），
  但 `--noproxy '*'` 直连 `gitlab.gnome.org` 正常，所有 API 均直连完成；代理本身为何失效**未排查**（不属本任务）。

## 4 复现/复核命令

```bash
tok=$(grep '^GITLAB_TOKEN_GNOME=' ~/.config/pi-auto/tokens.env | cut -d= -f2- | tr -d '"')
# pipeline 终态
curl --noproxy '*' -sS -H "PRIVATE-TOKEN: $tok" \
  "https://gitlab.gnome.org/api/v4/projects/41979/pipelines/1174630" | python3 -m json.tool | head -20
# 目标 job
curl --noproxy '*' -sS -H "PRIVATE-TOKEN: $tok" \
  "https://gitlab.gnome.org/api/v4/projects/41979/jobs/7599620" | python3 -c \
  'import json,sys;d=json.load(sys.stdin);print(d["status"],d["duration"],d["runner"]["description"])'
# trace 确认 multiplier 与测试汇总
curl --noproxy '*' -sS -H "PRIVATE-TOKEN: $tok" \
  "https://gitlab.gnome.org/api/v4/projects/41979/jobs/7599620/trace" | grep -nE "timeout-multiplier|Ok:|Fail:|Timeout:" | tail
# 若需慢跑复现：只能等共享 runner 分到慢机重跑 gnomeos-x86_64，本轮未做
```

## 5 回滚点

- fork 分支回滚：`git push --force-with-lease` 回 `f9e07ddc772ac492bc41133743e87d2445feaae3`（即删除 CI commit）。
- 本轮未在主仓 commit/push；产物与报告位于工作树未提交文件。
