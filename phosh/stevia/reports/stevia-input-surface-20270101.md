# Stevia：撤屏后先释放旧输入法，再重建输入面（宿主，2027-01-01）

**原夹具 60 轮：撤屏断言由原码 18/18 降至补丁 0/18，剩余屏旋转后点击的有效提交由 0/6 增至 6/6。补丁版 30/30 运行器和 OSK 均退出 0，正常退出和健康失名 12/12 只建一次。另做 8 轮失名和零输出组合，8/8 退出 0、无误建。** 仅隔离宿主 QEMU 用户态，未上机、未部署。

[候选补丁](../patches/stevia-input-surface-20270101/input-surface.patch) · [检查器](../scripts/stevia-353/check-input-surface.py) · [本次原码](artifacts/stevia-input-surface-20270101/baseline.tsv) · [本次补丁](artifacts/stevia-input-surface-20270101/fix.tsv) · [加测](artifacts/stevia-input-surface-20270101/aux.tsv) · [试跑及反例](artifacts/stevia-input-surface-20270101/pilot.tsv) · [带原行号的日志摘录](artifacts/stevia-input-surface-20270101/samples.txt) · [工具链、输入和二进制 SHA256](artifacts/stevia-input-surface-20270101/inputs.txt)。

## 为什么不能只清空指针

[前一轮生命周期追踪](stevia-353-lifecycle-20261231.md)已用 weak 对象身份确认：合成器关闭承载输出，`layer_surface_closed` 销毁 GTK 窗口；原 `on_input_surface_gone` 仍留着非空旧地址，`maybe_create_input_surface` 首个判断就返回。之后 stop 或失名再将它传给 `dispose_input_surface`，命中 `POS_IS_INPUT_SURFACE` 断言。此次两臂原码各 9 次撤屏均复现。

- **被否决的一行版**（P，A 上仅在 weak 回调的 `g_debug` 前加 `self->input_surface = NULL;`）：三种撤屏各试 1 次。虽然剩余屏有第二个面，3/3 都在旧 IM 释放之前就请求新 IM，客户端收到 `unavailable()`。如 `one/official/A-withdraw-1`：新 IM #59 请求 04:14:49.845847、不可用 04:14:50.203938，旧 #47 直到 04:14:50.220189 才发 `destroy()`。旋转后点击命令成功但无提交；零输出时又申请第三个面，收到第三次 `closed` 后进程 -11（未取栈，不推断具体崩溃指令）。因此只清指针不能恢复输入，也没有保护零输出路径。
- **候选只改 `src/pos-app.c`（+27/−5）**：weak 回调立即置空，不引用或 unref 正在销毁的对象；用 `g_idle_add_once` 延后一次尝试。`pos_input_surface_finalize` 才释放 IM，`pos_input_method_finalize` 才发送协议 destroy；不能在 weak 回调内同步申请下一个。待执行的 source ID 阻止重入，回调先复位 ID，App finalize 撤销未执行项；不靠固定延时。
- **重建条件**：保留 Wayland ready、已有面检查，另要求有输出且 `pos_osk_dbus_has_name()` 为真（只有 DBus 对象不等于持名）。订阅已有 `notify::outputs`，给零输出后恢复留重试入口，不轮询。失名时可能已无面，故无面不调用 dispose；正常销毁仍先取消 weak 通知，断言未删。相比原码意外地永久不建，也不同于一行版在 weak 回调内同步尝试。`Input surface gone, recreating` 仅代表收到 weak 通知，不能当作实际创建。

## 逐组对照

A = Stevia 0.59.0 `cd4d168b00187bdbc9cb702b6e3ee04ff9c53765` 的既有导出；C = A + [queue_draw](../patches/stevia-353-queue-draw-20261229/queue-draw.patch)。私有副本 `diff -r` 仅此一行差异，原 `pos-app.c` 两臂同 `e4719e0b…`，补丁后同 `e23f6d34…`。两臂原码和候选均从源码交叉编译，未注入额外诊断。每格 A/C 各 3 次，`rc` 是 `run.py / OSK`；建面数同时核对创建日志与 `get_layer_surface(..., "osk")`。未点击的组不算输入成功。

| 原夹具组 | 原码（每组均只建 1 次） | 补丁（每组均 6/6 rc 0/0，断言 0） | 最后输出 / 输入 |
|---|---|---|---|
| normal-exit | 6/6 rc 0/0 | 建 1，weak 0，SIGTERM 后释放 | HEADLESS-1 normal |
| busname | 6/6 rc 0/0 | 建 1，weak 0，失名释放，持名者仍在时 SIGTERM | HEADLESS-1 normal |
| withdraw | 6/6 rc 1/−6，SIGTERM 后断言 | 建 2，weak 1，旧 IM destroy 后新 IM activate | WL-2 90°；原码和补丁各点击 6 次，提交 0 → 6 |
| withdraw-zero | 6/6 rc 1/−6，SIGTERM 后断言 | 建 2，weak 2；第二个面在 WL-2，第二次关屏后建 0 | 0 输出，观察约 4 s |
| withdraw-name | 6/6 rc 1/−6，失名时断言 | 失名前建 2、weak 1；失名期间 0；重新得名才建第三次（A 3/3、C 2/3） | WL-2 normal |

- **输入链**：撤屏三组 18/18 第二个 `wl_surface` 有可映射到 WL-2 的 `enter`，不按指针地址去重（地址可复用）。`withdraw` 在 `steps.tsv` 的 `input` 到 `input-done` 两侧独立字节窗检查。例 `fix/official/A-withdraw-1`：#47.destroy → #55 请求、activate → surface #59 进入 #44（WL-2），旋转配置 1216×242，指针按下/释放，客户端 `zwp_input_method_v2#55.commit_string("v")`，Phoc 收到并向 `zwp_text_input_v3#21` 转发同一字符。6/6 每侧恰一次；不等同于真实应用落字或屏幕观感。
- **区分重新得名**：原 [run.py](../scripts/stevia-353/run.py) 的 `withdraw-name` 在标记 stop 后按 ExitStack 逆序先停抢名 helper 再停 OSK。5/6 在 SIGTERM 处理前记录 `Has DBus name: 0 → 1`，第三次创建晚于 1；C 第 3 次没有回到 1，建面总数 2。第三次没等到客户端激活，不能算该代输入通过。`busname` 显式先停 OSK，故没有这个窗口。
- **独立加测**：仅在临时副本应用 [夹具差异](artifacts/stevia-input-surface-20270101/extra-fixture.diff)，不混入主矩阵。A/C 各 2 轮 × 2 组：撤屏后保持抢名至 OSK 退出，4/4 总计 2 面；最后输出关闭后再抢名、释放并确认重新得名，4/4 仍总计 2 面，重获后另等 2 s。验证空指针失名不 dispose、无输出即使有名也不建。
- **协议边界**：主矩阵及加测 Phoc `Timeout (3000ms)`、断言均 0。候选主矩阵 30/30 客户端未收到 `unavailable`；服务端首次 stop 标记前 0，整个日志 17 次均在清理窗（normal-exit 6、withdraw 6、withdraw-name 5），与一行版重建中途失败分开。`exit.txt` 的辅助进程由夹具结束（Phoc/parent/helper −15、foot 230），不是 OSK 退出码。仍有动画未按时完成警告（原码 30 行、补丁 48 行，建面次数不同），以及隔离环境缺 SessionManager、logind、字典、GStreamer 扫描器等警告；不据此声称动画、性能或整个桌面无回归。
- **试跑不并入统计**：`pilot.tsv` 的 `one` 对应上述一行版，`defer` 是 A 同源码候选 D 的 3 轮预验。另 `scratch` 为最初给进程树设置 `ulimit -f 65536` 的 3 轮无效试验：foot −25，启动未等到 Terminal，`triggered=0`，撤屏未发生；去掉此限制后用新目录重跑。所有组均禁 core。

## 复跑（仓根 Bash，已有本机只读缓存与 sid sysroot）

沿用私有 HOME、XDG_RUNTIME_DIR、独立会话总线和无效系统总线地址，内外 Phoc 用 pixman，`POS_DEBUG=force-show`，foot + 虚拟指针。单屏 1904×3040、scale 3.2；嵌套双屏 WL-1 scale 2 置前，WL-2 scale 1.25，稳定 4 s 后关闭 WL-1。缓存和 /opt 不写，所有输出在 `mktemp` 下，退出清理。原始日志不持久化，留上述逐样本 TSV 和摘录（临时路径替为 `$tmp`）。下列是合并后的等价命令，检查器打印 TSV；`official` 是旧解析器约定的目录名，不表示未打补丁。

```bash
set -euo pipefail
p=$PWD/phosh/stevia
s=$p/scripts/stevia-353
e=$p/reports/artifacts/stevia-input-surface-20270101
old=$PWD/kernel/cache/build/stevia-353-20261229
t=$(mktemp -d /tmp/stevia-gone.XXXXXXXX)
trap 'rm -rf -- "$t"' EXIT
cp -a "$old"/{A,C,root,foot,click,cross.ini,links} "$t/"
cd "$t"; mkdir home; ulimit -c 0
python3 - "$old" "$t" <<'PY'
from pathlib import Path
import sys
f = Path('cross.ini')
assert sys.argv[1] in f.read_text()
f.write_text(f.read_text().replace(sys.argv[1], sys.argv[2]))
PY
for arm in A C; do
  cp -a "$arm" "old-$arm"
  patch --batch --fuzz=0 -p1 -d "$arm" < "$p/patches/stevia-input-surface-20270101/input-surface.patch"
done
cp "$s"/{run.py,busname-hold.py} .
patch --batch --fuzz=0 -p1 < "$e/extra-fixture.diff"
clean=(env -i PATH=/usr/bin:/bin LANG=C.UTF-8 HOME="$t/home" XDG_DATA_DIRS=/opt/elden/arm64-sid/usr/share:/usr/share)
for arm in A C old-A old-C; do
  "${clean[@]}" meson setup build-$arm "$arm" --cross-file "$t/cross.ini" --wrap-mode=nodownload -Dtests=false
  "${clean[@]}" ninja -C build-$arm -j 8 src/phosh-osk-stevia data/gschemas.compiled
done
sample() {
  local variant=$1 arm=$2 c=$3 n=$4 bin=$2 runner=$s/run.py rc=0
  local raw=$t/$variant/official/$arm-$c-$n
  if [[ $variant == baseline ]]; then bin=old-$arm; fi
  if [[ $variant == aux ]]; then runner=$t/run.py; fi
  TMPDIR=$t/home env -u STEVIA_PRIVATE_BUS -u SYSROOT timeout -k 8 90 /usr/bin/python3 -B \
    "$runner" "$t" "$raw" "$arm" "$c" --trace-lifecycle \
    --osk-bin "$t/build-$bin/src/phosh-osk-stevia" > "$raw.log" 2>&1 || rc=$?
  printf 'official\t%s\t%s\t%s\t%s\n' "$arm" "$c" "$n" "$rc" >> "$variant/status.tsv"
}
for v in fix baseline aux; do
  mkdir -p "$v/official"
  printf 'variant\tarm\tcase\tsample\trc\n' > "$v/status.tsv"
  cases=(normal-exit busname withdraw withdraw-zero withdraw-name); rounds=3; opts=()
  if [[ $v == aux ]]; then cases=(withdraw-zero withdraw-name); rounds=2; opts=(--extra --samples 2); fi
  for ((n=1; n<=rounds; n++)); do
    for c in "${cases[@]}"; do
      for a in A C; do sample "$v" "$a" "$c" "$n" & done
      if [[ $v != aux && ( $c == busname || $c == withdraw-zero ) ]]; then wait; fi
    done
    wait
  done
  rc=0
  /usr/bin/python3 -B "$s/check-input-surface.py" "$v" "${opts[@]}" || rc=$?
  if [[ $v == baseline ]]; then test "$rc" = 1; else test "$rc" = 0; fi
done
```

[旧分析器](../scripts/stevia-353/life-analyse.py) 的 main 固定要求建面 1 次，不能直接用来判新行为；新检查器只复用逐组解析，另验矩阵完整性、事件顺序、第二面 enter、输入双端和退出。预期 `fix` 30/0（总数/不符数），`baseline` 30/18（退出 1，三撤屏组），`aux` 8/0。`order` 按 OSK 日志行序：`+/-` 得名/失名，N 创建、G 请求 IM、R 请求层角色、A 激活、C closed、W weak、D 销毁 IM、U 不可用、T 捕获退出信号、! 断言行（同一次断言会打印两行）。

**未证实**：零输出后实际重新插入、刚启动/动画中撤屏、快速连续撤插或不同合成器事件顺序、非 force-show 自动显隐、真实输入焦点、设备多屏及 !353 跨尺度动画。一次 idle 不是服务端同步屏障；本批只证明所测路径中的协议先后顺序。未上机、未部署、未外发。
