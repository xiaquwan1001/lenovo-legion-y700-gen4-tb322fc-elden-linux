# Stevia 撤屏后 input_surface 生命周期与退出断言（主机隔离复核，2026-12-31）

**60/60 样本有效（5 组 × A/C × 3 × 官方/仅加日志诊断版）：所有组实际建面次数均为 1、对象代次均为 1；normal-exit 与健康失去总线名 12/12 退出码 0、不重建；撤屏三组 18/18 在撤屏瞬间不崩，但留下悬空 `self->input_surface`：withdraw/withdraw-zero 在 stop 收到 SIGTERM 后断言（`osk -6`，closed→断言 7.94–10.05 s），withdraw-name 在 D-Bus 失去总线名时断言（`osk -6`，closed→断言 4.06–4.11 s）。withdraw 后剩余输出 WL-2 仍在并转到 90°，点击命令 12/12 成功但 OSK 收到 0 次 `commit_string`。A/C 结果 30/30 一致；Phoc 超时/断言 0/60。仅隔离主机，未上机、未部署；未评估修正，失败样本保留。**

产物：[逐样本](artifacts/stevia-353-lifecycle-20261231/runs.tsv) · [生命周期事件](artifacts/stevia-353-lifecycle-20261231/events.tsv) · [聚合表](artifacts/stevia-353-lifecycle-20261231/summary.tsv) · [退出/执行码](artifacts/stevia-353-lifecycle-20261231/status.tsv) · [输入哈希](artifacts/stevia-353-lifecycle-20261231/inputs.txt) · [代表性日志摘录](artifacts/stevia-353-lifecycle-20261231/samples.txt) · [仅加日志补丁 A](artifacts/stevia-353-lifecycle-20261231/logging-only-A.patch) / [C](artifacts/stevia-353-lifecycle-20261231/logging-only-C.patch)。原始日志留在私有 `kernel/cache/build/stevia-353-20261229/lifecycle-20261231`。

## 1. 输入版本、口径与固定条件

- A = Stevia main `cd4d168b00187bdbc9cb702b6e3ee04ff9c53765`；C = A + [一行 `queue_draw`](../patches/stevia-353-queue-draw-20261229/queue-draw.patch)（SHA256 `55173760…`）。官方二进制 SHA256：A `9c260d41…`、C `cdacaa47…`。另用仅增加 `g_debug` 指针与条件日志的诊断版 A `e8b527c5…` / C `05566b0c…`（补丁见上图；30/30 与官方版关键结果逐项一致），用于记录 weak-notify 对象身份、`maybe_create_input_surface` 条件与清空时点。
- 夹具沿用单轮独立私有 HOME/XDG_RUNTIME_DIR/D-Bus、无设备访问、`WLR_RENDERER=pixman`。`withdraw/withdraw-zero/withdraw-name` 复用 frontcross 的双输出嵌套 Phoc：`WL-1`(scale 2，OSK 所在) 与 `WL-2`(scale 1.25，x=640)，先 `wlrctl focus WL-1` 置前，静置 4 s 后关闭 `WL-1`；撤前无 Phoc 超时。`normal-exit/busname` 用单输出 `HEADLESS-1`(1904x3040，scale 3.2)。`busname/withdraw-name` 以 `--allow-replacement` 启动 OSK，由私有会话内的同名持有脚本抢走 `sm.puri.OSK0`。
- 官方版与诊断版均带 `--trace-lifecycle`；`runs.tsv` 中 `run_rc` 是 `run.py` 返回码（撤屏失败样本会因清理断言非零），`osk_rc` 取 `exit.txt` 的 OSK/qemu 退出码。

## 2. 复现命令

```bash
set -euo pipefail
s=phosh/stevia/scripts/stevia-353
w=$PWD/kernel/cache/build/stevia-353-20261229   # 已有 A/C、root、foot、click（准备见 host/anim 报告）

# 可选：重建仅加日志的诊断版（不改动 A/C 原树）；官方矩阵可省去 trace 一列
rm -rf "$w/life-trace"; mkdir "$w/life-trace"
cp -a "$w/A" "$w/life-trace/A"; cp -a "$w/C" "$w/life-trace/C"
patch --batch --fuzz=0 -p1 -d "$w/life-trace/A" < phosh/stevia/reports/artifacts/stevia-353-lifecycle-20261231/logging-only-A.patch
patch --batch --fuzz=0 -p1 -d "$w/life-trace/C" < phosh/stevia/reports/artifacts/stevia-353-lifecycle-20261231/logging-only-C.patch
for arm in A C; do
  env -i PATH=/usr/bin:/bin LANG=C.UTF-8 HOME="$w/home" XDG_DATA_DIRS=/opt/elden/arm64-sid/usr/share:/usr/share \
    meson setup "$w/life-trace/build-$arm" "$w/life-trace/$arm" --cross-file "$w/cross.ini" --wrap-mode=nofallback -Dtests=false
  env -i PATH=/usr/bin:/bin LANG=C.UTF-8 HOME="$w/home" XDG_DATA_DIRS=/opt/elden/arm64-sid/usr/share:/usr/share \
    ninja -C "$w/life-trace/build-$arm" -j 8 src/phosh-osk-stevia
done

# 60 组：5 组 × A/C × 3 × {official,trace}；负例使 run.py 返回非零，勿用 set -e 中断
out=$w/lifecycle-repro-20261231; rm -rf "$out"; mkdir -p "$out/official" "$out/trace"
status="$out/status.tsv"; printf 'variant\tarm\tcase\tsample\trc\n' > "$status"
for n in 1 2 3; do
  for c in normal-exit busname withdraw withdraw-zero withdraw-name; do
    for arm in A C; do
      for variant in official trace; do
        bin=""
        [[ $variant == trace ]] && bin="--osk-bin $w/life-trace/build-$arm/src/phosh-osk-stevia"
        ( timeout -k 8 90 python3 "$s/run.py" "$w" "$out/$variant/$arm-$c-$n" \
            "$arm" "$c" --trace-lifecycle $bin > "$out/$variant/$arm-$c-$n.log" 2>&1
          printf '%s\t%s\t%s\t%s\t%s\n' "$variant" "$arm" "$c" "$n" "$?" >> "$status" ) &
      done
    done
    wait
  done
done
python3 "$s/life-analyse.py" "$out" phosh/stevia/reports/artifacts/stevia-353-lifecycle-repro
```

## 3. 逐组结果（官方版 A/C 各 3、诊断版 A/C 各 3，共 12 样本/组）

| 组 | 操作 | 建面次数 / 代次 | weak-notify | 结果（运行/OSK rc） | 剩余输出 | 关键时序 |
|---|---|---|---:|---|---|---|
| `normal-exit` | 单输出稳定后 SIGTERM | 1 / 1 | 0 | 12/12 `run_rc=0`、`osk_rc=0`；无断言、无重建 | `HEADLESS-1` normal | `dispose_input_surface` 时 `is_input_surface=1`，正常销毁/释放 |
| `busname` | 健康单输出抢走总线名，再 SIGTERM | 1 / 1 | 0 | 12/12 `0/0`；失去名后不重建，无断言 | `HEADLESS-1` normal | `Has DBus name: 0`→dispose(有效)→destroy/finalize→清空，诊断版 name-loss→清空 51–60 ms |
| `withdraw` | frontcross 置前后关 `WL-1`，转 `WL-2` 并点击 | 1 / 1 | 1（same=1） | 12/12 `run_rc=1`、`osk_rc=-6`；断言在 stop 后；无重建 | `WL-2` transform 90° | closed→weak 42.828–50.431 ms；click 成功但 `commit_string` 0/12；closed→stop 断言 9879.199–10046.395 ms |
| `withdraw-zero` | 撤 `WL-1` 后再关 `WL-2`（零输出） | 1 / 1 | 1（same=1） | 12/12 `run_rc=1`、`osk_rc=-6`；零输出期间不重建，断言在 stop 后 | none | closed→weak 40.527–89.108 ms；closed→stop 断言 7940.527–8076.268 ms |
| `withdraw-name` | 撤 `WL-1` 后抢走 `sm.puri.OSK0` | 1 / 1 | 1（same=1） | 12/12 `run_rc=1`、`osk_rc=-6`；断言发生在失去总线名时，早于 stop | `WL-2` normal | closed→weak 43.648–60.502 ms；closed→name-loss 断言 4064.987–4106.083 ms |

- A/C 对比：每组每版本 3 对，30 对官方/诊断关键结果（`run_rc, osk_rc, creation_count, weak_present, closed_present, assert_present, assert_stage, remaining_outputs, remaining_transform, input_result, phoc_timeouts, phoc_assertions`）0 差异；A/C 也全部对称。`queue_draw` 与本问题无关。
- 输入实测仅 `withdraw` 触发：`click` 命令 12/12 返回成功并写入 `control.txt`，但 `input` 字节窗内 OSK 日志 `commit_string` 0/12；撤屏后没有输入面，故实际输入结果为空，不是“输入通过”。

## 4. 生命周期时序与 `maybe_create_input_surface` 条件

源码与诊断版日志一致（A/C 相同）：

1. 关闭承载输出后，Phoc 下发 `zwlr_layer_surface_v1#….closed()`；`layersurface.c:layer_surface_closed` 销毁 layer surface 并 `gtk_widget_destroy`。随后 `PosInputSurface` 先 destroy、再 finalize；注册在 `self->input_surface` 上的 `g_object_weak_ref` 回调 `on_input_surface_gone` 触发，日志 `Input surface gone, recreating`。诊断版 18/18 撤屏样本均记录 `weak_object == self->input_surface == 创建时对象地址`（`same=1`，代次 1）。
2. `on_input_surface_gone` 调用 `maybe_create_input_surface(self)`。诊断版记录的三个条件：`wayland_ready=1`、`osk_dbus` 非空、`has_name=1`，但 `self->input_surface` 仍等于已 finalize 的对象地址（非空）；因此函数在第一道 `if (self->input_surface) return;` 返回，**没有**第二次 `create_input_surface`，建面次数保持 1。启动时另有两次条件记录：`Has DBus name: 1` 时 `wayland_ready=0, self->input_surface=nil`（跳过）；Wayland ready 后 `wayland_ready=1, self->input_surface=nil` 创建第 1 代。
3. **清空时点**：源码只在 `on_has_dbus_name_changed(false)` 的 `dispose_input_surface(self)` 返回之后写 `self->input_surface = NULL`。健康 `busname` 诊断版可见 `Has DBus name: 0`→dispose(对象有效)→destroy/finalize→`Cleared self->input_surface`（name-loss 后 51–60 ms），随后不再重建；`normal-exit` 不清空，在进程 finalize 时正常销毁。撤屏三组均没有任何清空日志：withdraw/withdraw-zero 直到 stop 仍持有悬空指针；withdraw-name 在 `dispose_input_surface` 断言处中止，未执行到清空赋值。
4. **撤屏瞬间 vs stop**：withdraw 在 closed 后持续存活约 9.9–10.0 s，期间完成剩余输出旋转与点击，无 SIGABRT；只有 stop 发 SIGTERM 后出现 `Caught signal, shutting down...`，再进入 `dispose_input_surface`，诊断版显示 `is_input_surface=0` 并断言 `POS_IS_INPUT_SURFACE(self->input_surface)` → qemu 上报 signal 6。withdraw-zero 同样在 stop 后才断言（closed→断言 7.94–8.08 s）。withdraw-name 则无 SIGTERM，在失去总线名后约 4.06–4.11 s 直接走同一断言。根因是已 finalize 的 `self->input_surface` 指针未在 weak-notify 路径清空；当前“未重建”只是被该非空悬空指针意外挡住。

## 5. 负控与未证实项

- 负控通过：正常退出（normal-exit 12/12）、健康失去总线名（busname 12/12）、撤屏后剩余单输出/零输出期间均无错误重建（建面次数 1）。所有 60 样本 Phoc `Timeout (3000ms)` 0 次、Phoc 断言 0 次；撤前无超时。
- 保留负例：`withdraw`、`withdraw-zero`、`withdraw-name` 共 36/60 样本退出非零（OSK `-6`），均在 `events.tsv` 与 `runs.tsv` 保留，未删除。
- **未评估修正**：本批只做生命周期追踪，未改产品代码、未评估任何修正方案；上述失败样本保留。若后续修正，需另行证明剩余输出重建、输入有效、退出干净，且正常退出/失去总线名/零输出负控不误重建。
- **未证实**：仅在隔离主机 headless/pixman 夹具（A/C，B 未跑）；未上机、未部署，无实体面板、真实物理输入法或多屏硬件结论。健康失去总线名后重新抢回名称时是否会按 `has_name=1` 重建路径建面，本批未触发（未证实）。撤屏后除剩余输出旋转与点击外的其他触发路径（如再次 D-Bus SetVisible、重新显示动画与遮挡组合）未证实；与 !353 动画/遮挡缺帧、跨 scale 场景相互独立。
