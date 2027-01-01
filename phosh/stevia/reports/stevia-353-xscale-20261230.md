# Stevia !353：显示动画交叠跨 scale（主机隔离复核，2026-12-30）

**固定尺度重放 30/30 与旧表逐字节一致（A 超时/断言 15/15，C 0/0）。新跨 scale 矩阵 60/60 有效交叠（2 fixture × 5 场景 × A/C × 3）：实际输出读回 1050 为 `2.000000→2.101562→2.000000`，1171 为 `2.750000→1.250000→2.750000`；每 fixture 每臂每个实际交错组均 ≥3（stable 3、trigger-before-attach 3、scalecfg-after-attach 9）。A/C 在首非空 attach 前后触发的 24/24 样本（每臂每 fixture 各 6）均交入不可被新 buffer scale 整除的旧图并触发 Phoc 协议错误、客户端断连（1050 `1920x484@3`；1171 `1179x798@2`），A/C 完全对称，未见 C 独有旧图抢交、断连或回归；但跨 scale 显示动画中切换本身存在双方共有的致命负例，明确不放行设备。其余 36/36 样本无协议错误/断连，输入各收到一次 `commit_string(" ")`；其中 1171 常显/remap/cfg2 的 A 有 9/9 超时+断言，C 为 0/0 且 ack→正确图 100.996–108.903 ms。仅本地隔离主机，未上机、未部署、未外发、未推送、未代签。**

产物：[逐样本](artifacts/stevia-353-xscale-20261230/runs.tsv) · [逐 configure/serial](artifacts/stevia-353-xscale-20261230/serials.tsv) · [逐 commit](artifacts/stevia-353-xscale-20261230/commits.tsv) · [聚合表](artifacts/stevia-353-xscale-20261230/summary.tsv) · [输入哈希与读回](artifacts/stevia-353-xscale-20261230/inputs.txt) · [退出码](artifacts/stevia-353-xscale-20261230/status.tsv)。

## 1. 固定尺度结论复核与输入版本

- 重放旧固定尺度原始目录（私有 `kernel/cache/build/stevia-353-20261229/anim-20261230`，30 个样本）到新临时目录，[anim-analyse.py](../scripts/stevia-353/anim-analyse.py) 输出的 `runs.tsv`、`serials.tsv`、`commits.tsv` 与 [旧产物](artifacts/stevia-353-anim-20261230/) 逐字节 `cmp` 一致；仍为 A 超时 15、断言 15，C 超时 0、断言 0。固定尺度结论沿用[原报告](stevia-353-anim-20261230.md)，本批未改写其样本。
- A = Stevia main `cd4d168b00187bdbc9cb702b6e3ee04ff9c53765`；C = A + [一行 `queue_draw`](../patches/stevia-353-queue-draw-20261229/queue-draw.patch)（补丁 SHA256 `55173760…`）。两臂二进制 SHA256：A `9c260d41…`、C `cdacaa47…`；Phoc `0f2b6bd8…`、`wlr-randr` `f3f7eaca…`、`scale` `5c4c017e…`；脚本与新输入完整哈希见 [inputs.txt](artifacts/stevia-353-xscale-20261230/inputs.txt)。
- 沿用同一隔离夹具、后端与布局：单输出 `HEADLESS-1`、`WLR_BACKENDS=headless`、pixman、固定 `[('xkb','us')]` 与 Terminal 布局、每轮独立私有 HOME/XDG_RUNTIME_DIR/D-Bus、无设备访问。
  - `#1050` fixture：mode `1920x1080`、phys `300x169`、起始 scale 2、目标 2.1；30 次读回一致为 `2.000000→2.101562→2.000000`。
  - `#1171` fixture：mode `1082x2340`、phys `70x151`、起始 scale 2.75、目标 1.25；30 次读回一致为 `2.750000→1.250000→2.750000`。
- 实际输出 scale 与提交生效 buffer scale 分开记录：Phoc output-management/head scale 依次为 1050 `2.00000000;2.10156250;2.00000000`、1171 `2.75000000;1.25000000;2.75000000`；对客户端广告的整数 `wl_output.scale` 为 1050 `2→3→2`、1171 `3→2→3`；`preferred_scale` 为 1050 `240→252→240`、1171 `330→150→330`；`preferred_buffer_scale` 为 1050 `2→3→2`、1171 `3→2→3`。崩溃的 pre/post 样本客户端在断连前只观察到目标值，返回序列仍由服务端日志、控制读回和重新启动的下一轮确认。

## 2. 复现命令

```bash
set -euo pipefail
s=phosh/stevia/scripts/stevia-353
w=$PWD/kernel/cache/build/stevia-353-20261229   # 复跑换新目录，先按 host/anim 报告准备 A/C/phoc/wlr-randr/click/rotate
xml=/opt/elden/arm64-sid/build-phoc-src0580/phoc/subprojects/wlroots-0.20.x/protocol/wlr-output-management-unstable-v1.xml
wayland-scanner client-header "$xml" "$w/output-management.h"
wayland-scanner private-code "$xml" "$w/output-mgmt.c"
cc -Wall -Werror -I"$w" "$s/rotate.c" "$w/output-mgmt.c" -o "$w/rotate" -lwayland-client
cc -Wall -Werror -I"$w" "$s/scale.c" "$w/output-mgmt.c" -o "$w/scale" -lwayland-client -lm
cc -Wall -Werror -I"$w" "$s/click.c" "$w/pointer.c" -o "$w/click" -lwayland-client

# 固定尺度旧结论重放（不要求原包，只要求私有原始目录仍在）
chk="$w/anim-recheck-20261231"; rm -rf "$chk"
python3 "$s/anim-analyse.py" "$w/anim-20261230" "$chk"
for f in runs.tsv serials.tsv commits.tsv; do
  cmp "$chk/$f" "phosh/stevia/reports/artifacts/stevia-353-anim-20261230/$f"
done

# 新跨 scale 动画交叠矩阵（60 组；负例使 run.py 非零，勿用 set -e 中断整批）
out="$w/xscale-20261230"; mkdir "$out"
status="$out/status.tsv"; printf 'arm\tcase\tsample\trc\n' > "$status"
for fx in 1050 1171; do
  for sc in vis remap pre post cfg2; do
    for n in 1 2 3; do
      for arm in A C; do
        ( timeout -k 8 120 python3 "$s/run.py" "$w" "$out/$arm-x$fx-$sc-$n" \
            "$arm" "x$fx-$sc" > "$out/$arm-x$fx-$sc-$n.log" 2>&1
          printf '%s\tx%s-%s\t%s\t%s\n' "$arm" "$fx" "$sc" "$n" "$?" >> "$status" ) &
      done
      wait
    done
  done
done

# 分析；含预期负例（协议错误/断连/超时），返回 1 时仍需核对已写出的 TSV
rc=0; python3 "$s/xscale_analyse.py" "$w/xscale-20261230" "$w/xscale-out" || rc=$?
```

本次实际原始目录为私有 `kernel/cache/build/stevia-353-20261229/xscale-20261230`；原始日志不随报告复制，报告只归档派生 TSV、状态与输入哈希。

## 3. 逐组结果

5 个场景沿用固定尺度交叠触发器：`vis` 常显对照；`remap` 重映射日志静默 ≥1 s 后触发（日志间隔实测 1050 1215.846–1225.188 ms、1171 1216.113–1218.600 ms）；`pre` remap 后、首非空 attach 前触发；`post` 首非空 attach 后触发；`cfg2` 尝试等第二次 configure，350 ms 超时回退。`vis` 组为 `stable-control`；`pre` 组实际日志交错为 `remap-trigger-before-attach-scalecfg-after`；`remap/post/cfg2` 均归入 `remap-scalecfg-after-first-attach`（固定 normal 重映射没有出现 350 ms 内第二次 configure，该场景未证实，只保留超时回退样本）。所有分组按 `actions.tsv` 字节边界与日志实际交错计算，不按 sleep 推断。

| fixture / 场景 | 实际日志组（每组样本数） | A 结果（3 样本） | C 结果（3 样本） |
|---|---|---|---|
| 1050 `vis` 常显 | `stable-control` 3 | serial 18 `914x242`，首提 `correct-image/attach 2742x726@3`，ack→首提 1034.760–1106.332 ms，Phoc `current/1038–1110 ms`；超时/断言 0/0，协议/断连 0/0，输入 3/3 | 同 serial 18，首提 `correct-image/attach 2742x726@3`，1068.880–1105.114 ms，`current/1072–1108 ms`；0/0，0/0，输入 3/3 |
| 1050 `remap` 静默 ≥1 s | `remap-scalecfg-after-first-attach` 3 | serial 21，首提 `correct-image/attach 2742x726@3`，1085.594–1115.183 ms，`current/1089–1118 ms`；0/0，0/0，输入 3/3 | 同 serial 21，首提 `correct-image/attach 2742x726@3`，1063.861–1097.635 ms，`current/1067–1101 ms`；0/0，0/0，输入 3/3 |
| 1050 `cfg2` 第二 configure 350 ms 回退 | `remap-scalecfg-after-first-attach` 3 | serial 21，首提 `correct-image/attach 2742x726@3`，1080.425–1100.325 ms，`current/1083–1103 ms`；0/0，0/0，输入 3/3 | 同 serial 21，首提 `correct-image/attach 2742x726@3`，1041.389–1110.400 ms，`current/1044–1113 ms`；0/0，0/0，输入 3/3 |
| 1050 `pre` 首 attach 前 | `remap-trigger-before-attach-scalecfg-after` 3 | serial 21 `914x242`，首提 `non-divisible/no-attach 1920x484@3`（无 attach、旧 buffer）于 ack 后 342.841–344.541 ms；协议错误+断连 3/3（`Buffer size (1920x484) is not divisible by scale (3)`），Phoc 待处理 serial 21 `timeout`，断言 0，输入 0/3 | 同 serial 21，首提 `non-divisible/no-attach 1920x484@3`，343.430–344.138 ms；协议错误+断连 3/3，同错误文本，`timeout`，断言 0，输入 0/3 |
| 1050 `post` 首 attach 后 | `remap-scalecfg-after-first-attach` 3 | serial 21，首提 `non-divisible/no-attach 1920x484@3`，334.330–338.760 ms；协议错误+断连 3/3，`timeout`，断言 0，输入 0/3 | 同 serial 21，首提 `non-divisible/no-attach 1920x484@3`，334.698–338.852 ms；协议错误+断连 3/3，`timeout`，断言 0，输入 0/3 |
| 1171 `vis` 常显 | `stable-control` 3 | serial 18 `865x266`，首提 `other-size/attach 1730x1068@2`（高度 534 对应紧接的 `865x534` serial 21，不是旧 scale 图），1081.814–1112.059 ms；serial 21 首正确图 `correct-image/attach 1730x1068@2` 于 ack 后 3723.703–3749.954 ms，Phoc `current/timeout`，超时+断言 3/3+3/3，协议/断连 0/0，输入 3/3 | 同 serial 18 首提 `other-size/attach 1730x1068@2`，1071.483–1110.755 ms；serial 21 正确图于 ack 后 103.660–108.903 ms，`current/1192–1230 ms`，超时/断言 0/0，协议/断连 0/0，输入 3/3 |
| 1171 `remap` 静默 ≥1 s | `remap-scalecfg-after-first-attach` 3 | serial 18/21/24 序列同型；首提 `other-size/attach 1730x1068@2`，1081.237–1101.457 ms；serial 24 正确图 ack→提交 3735.350–3751.532 ms，`current/timeout`，超时+断言 3/3+3/3，协议/断连 0/0，输入 3/3 | 首提 `other-size/attach 1730x1068@2`，1083.135–1138.711 ms；serial 24 正确图 ack→提交 101.839–108.436 ms，`current/1205–1256 ms`，超时/断言 0/0，协议/断连 0/0，输入 3/3 |
| 1171 `cfg2` 350 ms 回退 | `remap-scalecfg-after-first-attach` 3 | 首提 `other-size/attach 1730x1068@2`，1029.398–1124.342 ms；serial 24 正确图 ack→提交 3712.835–3806.434 ms，`current/timeout`，超时+断言 3/3+3/3，协议/断连 0/0，输入 3/3 | 首提 `other-size/attach 1730x1068@2`，1074.908–1117.111 ms；serial 24 正确图 ack→提交 100.996–102.081 ms，`current/1191–1235 ms`，超时/断言 0/0，协议/断连 0/0，输入 3/3 |
| 1171 `pre` 首 attach 前 | `remap-trigger-before-attach-scalecfg-after` 3 | serial 21 `865x266`，首提 `non-divisible/no-attach 1179x798@2`（旧 buffer、无 attach）于 ack 后 341.721–345.269 ms；协议错误+断连 3/3（`Buffer size (1179x798) is not divisible by scale (2)`），`timeout`，断言 0，输入 0/3 | 同 serial 21，首提 `non-divisible/no-attach 1179x798@2`，345.448–345.570 ms；协议错误+断连 3/3，同错误文本，`timeout`，断言 0，输入 0/3 |
| 1171 `post` 首 attach 后 | `remap-scalecfg-after-first-attach` 3 | serial 21，首提 `non-divisible/no-attach 1179x798@2`，337.767–339.601 ms；协议错误+断连 3/3，`timeout`，断言 0，输入 0/3 | 同 serial 21，首提 `non-divisible/no-attach 1179x798@2`，337.856–338.417 ms；协议错误+断连 3/3，`timeout`，断言 0，输入 0/3 |

## 4. 逐 commit / serial 口径与关键证据

- [commits.tsv](artifacts/stevia-353-xscale-20261230/commits.tsv) 共 3473 个主面 commit：每个 commit 一行，含 `attach`、`attach_buf`、`buffer`/`buffer_w`/`buffer_h`、`buffer_scale`、`logical`、`divisible`、`effective`（提交生效 buffer `宽x高@scale`）、`output_scale_wl`、`serial`、`class`、`scale_alert`、`phoc_current`/`phoc_end`/`phoc_note`，以及该样本的 `protocol_error`/`protocol_error_text`/`disconnect`/`timeouts`/`assertions`/`input_strings`/`input_ok`。共 24 条 `scale_alert=1`，全部是上表 pre/post 的首个致命无 attach 提交（1920x484@3 与 1179x798@2 各 12 条），A/C 各 12 条对称；3197 条携带非空 buffer 的 commit 中，除这 24 条外 3173 条均 `divisible=1`。
- [serials.tsv](artifacts/stevia-353-xscale-20261230/serials.tsv) 共 300 个 configure/serial 行：含 `cfg_w/cfg_h`、`cfg_output_scale_wl`、`cfg_preferred_scale`、`cfg_preferred_buffer_scale`、`before`、`before_scale`、`pending_scale`、`margin`、`ack_time`、`first_commit_after_cfg*`、`first_commit_after_ack*`（attach、effective、class）、`first_matching_attach*`、`phoc_pending`/`phoc_current`/`phoc_end`/`phoc_note`。A 的 1171 常显/remap/cfg2 中 serial 21/24 记录 `phoc_current=current` 但 `phoc_end=timeout`，随后出现 `assertion 'self->pending_layer_configures > 0' failed`（共 9 次断言、33 次 Timeout，其中 24 次来自已断连样本的残留 pending，9 次来自 A 1171 的延迟提交）；C 的对应行无 `timeout`/断言。pre 样本中 serial 19 被后续 pending serial 21 取代，日志没有单独 `ack'ed current`/finish，按可见日志记 `superseded-by-21`；serial 21 在客户端断连前无 `layer-surface ack'ed serial 21` 行，最终 3000 ms 超时，服务端内部状态未证实。
- 1171 目标 scale 下均观察到两段 configure：先 `865x266`，随后 `865x534`；首提 `1730x1068@2` 相对前者为 `other-size/attach`，但正好匹配后者，A/C 同样出现，不判为旧 scale/错方向抢交。1050 的 `914x242` 目标下首提即 `2742x726@3 correct-image/attach`。
- 输入：除 pre/post 断连的 24 个样本外，其余 36/36 样本在触发后 4 s 的观察窗内收到一次 `commit_string(" ")`；24 个断连样本在 `input` 之前已退出（`input_ok=0`），未把缺失输入伪记为通过。
- Phoc 协议错误/断连：只有 pre/post 的 24 个样本出现 `wl_display#1.error(wl_surface#44, 2, "Buffer size (... ) is not divisible by scale (...)")` 与客户端 `Error 71 (Protocol error)` 退出 `osk rc=1`；错误信息与 `commits.tsv` 中 `scale_alert=1` 的旧 buffer 尺寸逐项对应。其余 36 个样本协议错误 0、断连 0。

## 5. 未证实项与边界

- 仅隔离主机 headless pixman 夹具，**未上机**、**未部署**；没有实体面板呈现、真实输入法/物理按键链路、功耗或帧延迟结论。
- 只跑两种固定的 scale 序列（2→2.1→2、2.75→1.25→2.75）与固定 normal 重映射；`cfg2` 的第二 configure 在 350 ms 窗口内未证实存在，实际是超时回退样本，不能冒充第二 configure 交叠。
- `pre/post` 负例是 A/C 共有的致命负例，不是 C 独有回归；本批没有观察到 C 独有旧图抢交、断连或超时/输入丢失，但不能据此声称跨 scale 动画切换安全或可投递。若要在设备上测试跨 scale 动画切换，须先把该共享负例作为独立问题处理，当前**不放行设备**，也不扩大 !353 的承诺。
- 单个 Phoc 事务内 serial 被后续 pending 取代时，服务端内部状态（是否仍保留旧 pending configure、ack'ed 计数）只有可见日志可依据，内部状态未证实；pre 样本断连时 serial 21 的 Phoc finish 未产生，仅见 3000 ms 超时。
- 跨 scale 与旋转同时发生的组合、双屏/遮挡/撤屏、其他后端或 fractional scale 取值均未测试；B 未上机。
