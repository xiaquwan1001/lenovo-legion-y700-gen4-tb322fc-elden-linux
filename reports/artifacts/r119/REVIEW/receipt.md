# r119 独立复核 · REVIEW 回执（reviewer，只读）

## 1. 结论

**PASS（OK with notes；3 条 P2 记账更正，不阻塞）** — lane A（T136-BOTTOM-BLACK-FIX）的根因、补丁、构建、上机像素读数、稳定性门指标、
越界检查均经独立复核成立；2 处文档数字需更正（不影响门槛）：① 修后实抓过渡帧 **9 张**（非 10 张）；② 报告 §5「末次重启后」`Atomic commit failed`
应为 **453**（非 281；21:56 greetd 重启启动爆发 +171）。完整报告 = `reports/review-r119-20261216.md`。

## 2. 产物（复核者落盘）

- `reports/review-r119-20261216.md`（本轮回执与逐项证据）
- `reports/artifacts/r119/REVIEW/receipt.md`（本文件）
- 复核过程只在 `/tmp/r119-verify-src`、`/tmp/r119-patchdiff.txt` 建临时件；未改产出方文件、未改代码、未 commit/push。

## 3. 关键数字（复核实测）

| 项 | 复核读数 | 与回执 |
|---|---|---|
| `git apply --check`（`/tmp/t136-phoc-src`） | rc=0 | 一致 ✓ |
| 补丁 sha256 / delta sha256 | `649969c2…c7afa` / `0b3f4e77…abb8e`；`diff -u r117 r119` == delta | 一致 ✓ |
| 相对 r117 语义改动 | 1 处（删 `lw,lh` + `transformed_resolution` → `pixman_region32_init_rect(&damage,0,0,w,h)` + 注释） | 一致 ✓ |
| 构建树 == 基座+补丁 | `diff -rq src` 零差异 | ✓ |
| wlroots 0.20.2 事实 | `output.c:454-465` 奇数 transform 交换宽高；`output.c:307-310/:490-507` mode/swapchain=1904×3040；`wlr_damage_ring.c:88-105` damage 裁到 buffer；`gles2/pass.c:79-92` 空交 return | 根因成立 ✓ |
| 几何 | `1−1904/3040 = 37.37%` | ✓ |
| 构建 | 715 targets，`RESULT: PASS`，`warning:` 计数 0，843464 B | ✓ |
| `phoc-r119-anim` sha256 | `cc4052b782ef6a6e5c9ef3a62fe97bf05b30e8f1f404ea73ba7e86de2cba5117`，rpath `$ORIGIN:/opt/elden-phoc-059` | ✓ |
| 备份 sha16 | r117-v2 `2533c1f2…` / r113-freeze `8e8b7219…` / r96-baseline `ac514cf3…` | ✓ |
| 修前底部 1/3 黑像素（90→normal `t1-01`） | **100.0%**（bot37=99.0，整带纯黑行 37.2%；稳态 `t1-02` 3.0%） | 一致 ✓ |
| 修前其余方向 | `x270-01` right37=99.0/cols 37.2%；`x180-01` top37=100.0/rows 37.2%；`x90-01` 4.3%（无带） | 一致 ✓ |
| 修前过渡帧数 / 旋转数 | **4 张 / 5 次** | 一致 ✓ |
| 修后过渡帧（12 轮全量重算） | **9 张**（a1-01,a2-01,a4-01,a5-01,b1-01,b4-01,b5-01,c1-01,c2-01）；b3/四边 37.4% 带/band **全部 0.0%** | 读数一致 ✓；**张数 10→9（P2-1）** |
| 修后 `c2-01`（90→normal） | diff 23.3%，b3=0.0% | 一致 ✓ |
| a3/b2/b3 轮 | 组内逐帧 diff-vs-steady ≤0.37%，确未捕获过渡帧 | 与报告「未捕获」一致 ✓ |
| 存档 PNG | 8 张均在 `reports/artifacts/t136-r119-20261216/`，读数逐张复现（3 张修前 37.2% 带、5 张修后 0.0%） | ✓ |
| 阈值 / 阴性对照 | b3≤10% / 边带≤10% / band<20%；修前同口径 100.0%/37.2%，稳态亮壁纸 0.0% | ✓ |
| 设备 `/usr/bin/phoc` sha | `cc4052b782ef6a6e5c9ef3a62fe97bf05b30e8f1f404ea73ba7e86de2cba5117`（843464 B） | 一致 ✓ |
| `greetd` / `failed` / `phoc` / `phosh` | active / 0 / 1 / 1 | 一致 ✓ |
| `dmesg` hc / rec；journal gres / Assertion | 0 / 0；0 / 0 | 一致 ✓ |
| `Timeout (3000ms)` / `core.phoc.*` | 6 / 2（19:48 遗留） | 一致 ✓ |
| divert + hold | `elden-phoc-059-override` 在位；`apt-mark showhold`=`phoc` | 一致 ✓ |
| 设备回滚件 | `/root/phoc-r119-anim`=cc4052b7…、`phoc-r117-v2`=2533c1f2…、`phoc-r113-freeze`=8e8b7219…、`phoc-current-r96`=ac514cf3…、`phoc-install-r119.sh`=894a87a5… | 一致 ✓ |
| `Atomic commit failed` | 设备现态 **453**（21:56 重启爆发 +171，21:58:48 +1） | **与 §5「末次重启后 281」不符（P2-2）** |
| `wlr-randr` Transform | normal | ✓ |
| 越界 | lane 写面仅 4 处（patches r119/、out t136-r119/、report、artifacts/{r119,t136-r119}）；TASKS/INDEX/PITFALLS/versions 改动 mtime 22:03:37–22:04:40 属父会话收口；peer 文件内容无关；未 commit/push | ✓ |

## 4. 复现

```sh
cd /home/xuqianhui/y700-elden
# 1) 补丁 / delta / 语义改动
cd /tmp/t136-phoc-src && git apply --check \
  /home/xuqianhui/y700-elden/patches-userland/phoc-rotation-anim-r119-20261216/0001-output-rotation-animation-render-pass.patch
diff -u patches-userland/phoc-rotation-anim-r117-20261216/0001-*.patch \
        patches-userland/phoc-rotation-anim-r119-20261216/0001-*.patch   # == delta-vs-r117-0001.patch
# 2) 构建树 == 基座+补丁
cp -a /tmp/t136-phoc-src /tmp/r119-verify-src && cd /tmp/r119-verify-src && git apply <r119 patch>
diff -rq /tmp/r119-verify-src/src out/t136-rot-anim-r119-20261216/phoc-src/src   # 无输出
# 3) wlroots 事实
w=/opt/elden/arm64-sid/build-phoc-src0580/phoc/subprojects/wlroots-0.20.x
sed -n '454,465p' $w/types/output/output.c; sed -n '85,105p' $w/types/wlr_damage_ring.c; sed -n '78,95p' $w/render/gles2/pass.c
# 4) 像素独立重算（b3 / 四边 37.4% 带 / 整带纯黑 band）
python3 - <<'PY'
import numpy as np, glob
from PIL import Image
def m(p):
    a=np.asarray(Image.open(p).convert('RGB')); x=a.max(axis=2); h,w=x.shape; b=x<8
    return dict(shape=(w,h), b3=b[int(h*2/3):].mean()*100, t37=b[:int(h*0.374)].mean()*100,
      bo37=b[int(h*0.626):].mean()*100, l37=b[:,:int(w*0.374)].mean()*100, r37=b[:,int(w*0.626):].mean()*100,
      rows=(b.mean(axis=1)>0.98).mean()*100, cols=(b.mean(axis=0)>0.98).mean()*100)
for p in ['out/t136-rot-anim-r119-20261216/frames-prefix-t1/t1-01.ppm',
          'out/t136-rot-anim-r119-20261216/frames-post/a1-01.ppm',
          'out/t136-rot-anim-r119-20261216/frames-post-extra/c2-01.ppm']:
    print(p, m(p))
PY
# 5) 设备只读（先持锁，禁写）
scripts/device-lock.sh -w 300 ssh root@192.168.7.1 'sha256sum /usr/bin/phoc; systemctl is-active greetd;
  systemctl --failed --no-legend | wc -l; ps -eo comm | grep -cx phoc; dmesg | grep -c "hangcheck detected gpu lockup";
  dmesg | grep -c recover_worker; journalctl -b --no-pager _COMM=phoc | grep -c "Timeout (3000ms)";
  journalctl -b --no-pager _COMM=phoc | grep -c "Atomic commit failed"; apt-mark showhold; dpkg-divert --list | grep phoc'
# 6) 越界
git status --porcelain; git log --oneline -3
```
