# r119 lane A · T136-BOTTOM-BLACK-FIX 回执

## 1. 结论

**PASS** — T136 旋转过渡「底部三分之一全黑」已定因到源码行并修复、上机验证通过。

- **根因**：r117 补丁的 `phoc_output_snapshot_scene()` 用 `wlr_output_transformed_resolution()` 的结果作为快照渲染的 damage
  （注释错写 layout coordinates）；而 `phoc_renderer_render_output()` / `render_texture()` 的 damage 契约是 **输出原生 buffer 坐标**
  （= 快照 buffer 尺寸 `w x h = wlr_output->width x wlr_output->height` = 1904×3040）。transform=90/270 时该函数交换宽高
  （wlroots `types/output/output.c:456-465`）⇒ damage=3040×1904，与 buffer 求交后只覆盖顶部 1904 行；底部
  `3040-1904 = 1136` 行 = **37.37% ≈ 底部 1/3** 既不 clear 也不绘制任何 surface（新 dmabuf 零值）⇒ 纯黑。
  任何包含 90/270 的旋转，其 old（commit 前的旧 transform）或 new（commit 后的新 transform）快照必带此黑带；
  target=normal 时黑带正落在竖屏**底部约 1/3**（用户原话）。
- **修法**：`patches-userland/phoc-rotation-anim-r119-20261216/`（相对 r117 仅 1 处语义改动：删 `wlr_output_transformed_resolution`
  与 `lw/lh`，`pixman_region32_init_rect(&damage, 0, 0, w, h)` + 更正注释）。
- **修前 FAIL 读数**（v2 `2533c1f2…`，亮色测试壁纸，`grim -s 0.25 -t ppm`）：
  90→normal 竖屏过渡帧 `t1-01` 底部 1/3 黑像素 **100.0%**（整带纯黑 37.2% 帧高；稳态 3.0%）；
  90→270 横屏 `x270-01` 右侧 37.4% 条带 **99.0%**（整带纯黑列 37.2%）；270→180 竖屏 `x180-01` 顶部 37.4% 条带 **100.0%**。
- **修后 PASS 读数**（r119 `cc4052b7…`）：12 次旋转（90/270/90/180/normal ×2 + normal→90→normal）捕获 9 张过渡帧（12 次旋转中 a3/b2/b3 未命中淡出窗），
  **全部底部 1/3 黑像素 0.0%、四条 37.4% 边带（上/下/左/右）0.0%、整带纯黑 detector 0.0%**；
  90→normal 定向过渡帧 `c2-01` 底部 1/3 黑像素 **0.0%**（对照修前 100.0%）。
- **稳定性**：4 min 验证（10 次旋转 + 20 s 静置 + 2×60 s 观察）+ 定向 2 转 + 末次 greetd 重启：
  `hc=0 rec=0 gres=0`、`Timeout(3000ms)` 6→6、`Atomic commit failed` 281→281（末次 greetd 重启后设备现态 453 = 启动爆发 +171，非新增故障）、`Assertion`=0、`core.phoc.*` 2→2、
  `phoc=1 phosh=1`、`failed=0`、`greetd=active`。
- **在役**：`/usr/bin/phoc` = `cc4052b782ef6a6e5c9ef3a62fe97bf05b30e8f1f404ea73ba7e86de2cba5117`（r119，divert+hold 在位）。
- **未证实/诚实项**：r117 遗留的「旧帧方向侧向/倒置」（面板原生冻结帧）未改设计，仅修黑块，需用户目视确认；
  `normal→90` 的修前纯黑后段帧未抓（采样只命中早段淡出，同 bug 同一代码路径）；`180↔normal` 两侧皆 even 结构上无黑带；
  设备在本轮前被前序活动重启（`/tmp` 清空 → 回滚件改置 `/root/`），基线 `Timeout(3000ms)`=6（4 条前序会话 + 2 条修前旋转）。
  临时亮色测试壁纸 gsettings 已还原为 emerald 主题。

## 2. 产物

- 补丁：`patches-userland/phoc-rotation-anim-r119-20261216/0001-output-rotation-animation-render-pass.patch`
  （sha256 `649969c2f7e5d55a7d077be530967e6facaf48174497025c27b15ebc4edc7afa`，11667 B）、
  `delta-vs-r117-0001.patch`（`0b3f4e77…`）、`README.md`
- 报告：`reports/t136-rot-anim-bottom-black-r119-20261216.md`
- 构建/件：`out/t136-rot-anim-r119-20261216/phoc-src/`、`phoc-r119-anim`（`cc4052b7…`，843464 B）、
  `logs/build.log`（715 targets，`RESULT: PASS`，0 新告警）
- 备份：`out/t136-rot-anim-r119-20261216/backup/{phoc-r117-v2(2533c1f2…), phoc-r113-freeze(8e8b7219…), phoc-r96-baseline(ac514cf3…)}`
- 帧数据：`out/t136-rot-anim-r119-20261216/frames-prefix-{p0,t1,x}/`（修前）、`frames-post/`、`frames-post-extra/`（修后）
- 存图/归档：`reports/artifacts/t136-r119-20261216/`（8 张过渡帧 PNG + `device-verify.log` + `build-r119.log`）
- 设备侧脚本/件：`out/.../device-verify.sh`、`device-cap-round.sh`、`device-cap-stagger.sh`；设备
  `/root/phoc-r119-anim`、`/root/phoc-r117-v2`、`/root/phoc-r113-freeze`、`/root/phoc-install-r119.sh`、`/root/phoc-current-r96`
- 回执：本文件

## 3. 关键数字

| 项 | 修前（v2 `2533c1f2…`） | 修后（r119 `cc4052b7…`） |
|---|---|---|
| 90→normal 竖屏过渡帧底部 1/3 黑像素 | **100.0%**（`t1-01`, 158×253; 稳态 3.0%） | **0.0%**（`c2-01`, 158×253; 稳态 0.0%） |
| 整带纯黑（37.4% 帧幅） | 37.2%（bottom/top/right 各方向） | 0.0%（全部 9 张过渡帧） |
| 四边 37.4% 条带黑像素 | 99–100%（对应边） | 0.0% / 0.0% / 0.0% / 0.0% |
| `band` detector（修前阴性对照） | 触发 37.2% | 0.0% |
| 过渡帧数 / 旋转数 | 4 张 / 5 次 | **9 张 / 12 次**（12 次旋转中 a3/b2/b3 未命中淡出窗） |
| 阈值（b3 ≤10%，边带 ≤10%，band <20%） | FAIL | PASS（余量 10 pp） |
| 构建 | — | PASS，715 targets，0 新告警，843464 B |
| 稳定性（~8 min 跨度 + 末次重启） | — | `hc=0 rec=0 gres=0` Δ0，`to` 6→6，`ab` 281→281（末次重启后 453 = 启动爆发 +171），`Assertion`=0，cores 2→2，`phoc=1 phosh=1 failed=0` |
| 上机件 sha256 | `2533c1f225b33b5270b5d4d0b8647784efc4b748daaceaded117143c184b6bf8` | **`cc4052b782ef6a6e5c9ef3a62fe97bf05b30e8f1f404ea73ba7e86de2cba5117`** |

回滚命令（异常时）：`ssh root@192.168.7.1 'sh /root/phoc-install-r119.sh --install /root/phoc-r117-v2; systemctl stop greetd; sleep 3; systemctl start greetd'`
（仍异常把 `/root/phoc-r117-v2` 换成 `/root/phoc-r113-freeze`）。

## 4. 复现

```sh
# A. 补丁检查 + chroot aarch64 构建（0 新告警）
cd /tmp/t136-phoc-src && git apply --check \
  /home/xuqianhui/y700-elden/patches-userland/phoc-rotation-anim-r119-20261216/0001-output-rotation-animation-render-pass.patch
sudo -n /usr/local/sbin/elden-chroot-build \
  /home/xuqianhui/y700-elden/out/t136-rot-anim-r119-20261216/phoc-src \
  --name t136-rotation-anim-r119 \
  --subprojects-from /opt/elden/arm64-sid/build-phoc-src0580/phoc -- \
  -Dbuildtype=release -Dembed-wlroots=enabled -Dgtk_doc=false -Dman=false \
  -Dwlroots:renderers=gles2 -Dtests=false -Dxwayland=disabled

# B. 上机（scripts/device-lock.sh -w 3600 整 turn 持锁）
scp out/t136-rot-anim-r119-20261216/backup/phoc-r117-v2 root@192.168.7.1:/root/phoc-r117-v2
scp out/t136-rot-anim-r119-20261216/backup/phoc-r113-freeze root@192.168.7.1:/root/phoc-r113-freeze
scp scripts/phoc-install.sh root@192.168.7.1:/root/phoc-install-r119.sh
scp out/t136-rot-anim-r119-20261216/phoc-r119-anim root@192.168.7.1:/root/phoc-r119-anim
ssh root@192.168.7.1 'sh /root/phoc-install-r119.sh --install /root/phoc-r119-anim;
  systemctl stop greetd; sleep 3; systemctl start greetd'
scp out/t136-rot-anim-r119-20261216/device-verify.sh root@192.168.7.1:/tmp/r119-verify.sh
ssh root@192.168.7.1 'sh /tmp/r119-verify.sh'   # 内含回滚门；每轮 14 帧 grim -s 0.25 -t ppm

# C. 过渡帧机判（亮色壁纸时底部 1/3 / 四边 37.4% 条带 <8/255 黑占比）
python3 - <<'PY'
from PIL import Image; import numpy as np
a=np.asarray(Image.open('frame.ppm').convert('RGB')); m=a.max(axis=2); h,w=m.shape; blk=m<8
print('b3', blk[int(h*2/3):].mean()*100, 'top37', blk[:int(h*0.374)].mean()*100,
      'bot37', blk[int(h*0.626):].mean()*100, 'left37', blk[:,:int(w*0.374)].mean()*100,
      'right37', blk[:,int(w*0.626):].mean()*100)
PY
```
