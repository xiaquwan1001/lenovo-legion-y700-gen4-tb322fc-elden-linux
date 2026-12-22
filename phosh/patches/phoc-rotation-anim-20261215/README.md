# phoc 旋转黑屏修复（r113，2026-12-15）

报告：`reports/phoc-rotation-transition-r113-20261215.md`
基座：`/tmp/r96-phoc-src` = phoc 0.59.0 + r93/r95c/r96 本地补丁（在役 r96 sha `ac514cf3…`）。
上游参考：alex-kish/begonia-droidian `patches/phoc/0001,0003,0004`（Apache/GPL 同源 GPL-3.0-or-later，改写适配 wlroots 0.20 / phoc 0.59）。

## 已部署（freeze 档，安全）

| patch | 作用 | 文件 |
|---|---|---|
| 0001 | MODE/SCALE/TRANSFORM 触发布局事务时**冻结上一帧**而不是 raise 黑色 OutputShield；`PHOC_MODESET_SHIELD=1` 恢复旧行为 | `0001-output-freeze-last-frame-instead-of-black-shield.patch` |
| 0002 | 修复 layout-transaction 等待永不 ack 的 configure（未 map surface 不进事务、unmap/destroy 退出、generation 丢弃超时后的 stale ack） | `0002-layout-transaction-dont-wait-for-configures-that-never-ack.patch` |
| 0003 | 折叠的 drag layer surface 在尺寸变化（旋转）时立刻跟到新 folded margin | `0003-layer-shell-effects-keep-folded-drag-surfaces-folded.patch` |

产物：`out/phoc-rotation-anim-20261215/phoc-r113-freeze`，
sha256 `8e8b72197b32d3acb9f4586d61eaa88d8d083532c0765bad25320d884ecb3c95`
（843,240 B，RUNPATH `$ORIGIN:/opt/elden-phoc-059`），已在机 `/usr/bin/phoc`。

构建（免密入口）：

```sh
sudo -n /usr/local/sbin/<chroot-build-wrapper> /tmp/t136-phoc-src --name t136-rotation-freeze \
  --subprojects-from /opt/elden/arm64-sid/build-phoc-src0580/phoc -- \
  -Dbuildtype=release -Dembed-wlroots=enabled -Dgtk_doc=false -Dman=false \
  -Dwlroots:renderers=gles2 -Dtests=false -Dxwayland=disabled
```

## 未部署（动画档 WIP，勿带进构建）

`out/phoc-rotation-anim-20261215/wip/0004-output-animate-rotation-transition.wip.patch`
（自研 GLES2 旋转快照 + 旋转 + 交叉淡入，视觉可用但会触发 DPU/Adreno GPU hangcheck → `recover_worker`，已回滚；详见报告 §4）。

## 回滚

- 回 r96 基线：`sh /root/phoc-install.sh --install /root/phoc-current-r96`（sha `ac514cf35644baa4…`）+ `systemctl stop greetd; sleep 3; systemctl start greetd`
- 回发行版原件：`sh /root/phoc-install.sh --uninstall` + 同一 stop/start。
- 注：`/etc/systemd/system/greetd.service.d`、`/usr/local/sbin/elden-session-user` 无持久改动；设备上临时测试脚本已删。
