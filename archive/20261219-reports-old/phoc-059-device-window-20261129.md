# phoc 0.59 上机窗口（2026-11-29 15:0x）— **单件替换不成立，已回滚；结论 = 必须与 phosh 0.59 同批**

**一句话：phoc 0.59（带 5 枚在役补丁，sha `61507bfa…`）单独替换 `/usr/bin/phoc` 不可行——它能在命令行手动起来、正常 modeset 到 165 Hz，但在 greetd 会话里 20 s 内进程就没了；`phosh 0.46` 与 `phoc 0.59` 相处不来，桌面栈必须整批升。已按脚本自动回滚，设备回到 phoc 0.46 在役态。**

## 0. 现态（收尾时实测）

| 项 | 值 |
|---|---|
| `/usr/bin/phoc` | `500e32cd3724837b…`（0.46 + edge-swipe + U3/U4 + !828，回滚后） |
| phoc 进程 | 在（`ps -eo comm \| grep -cx phoc` = 1） |
| greetd | active；`systemctl --failed` 空 |
| cell | `Android is ready`（`package.json` = `release: 54`） |
| 私有目录 | `/usr/local/lib/phoc059/`（0.59 主件 + 6 个私有库）仍在，**不进 PATH、不影响系统**，要清理就 `rm -rf /usr/local/lib/phoc059` |
| 备份 | `/root/phoc-backup-phoc059/phoc-500e32cd…` |

## 1. 这轮踩到并已解决的两件事（都值得留档）

### 1.1 私有 bundle 库不能用「按 sid 编出来」的那份：`libpixman` 要 `GLIBC_2.43`

第一版 bundle 里 `libpixman-1.so.0`（本地编的 pixman 0.46.2）在设备上直接起不来：

```
/usr/local/lib/phoc059/phoc: /lib/aarch64-linux-gnu/libm.so.6: version `GLIBC_2.43' not found
                              (required by /usr/local/lib/phoc059/libpixman-1.so.0)
```

- 现象判据：`objdump -T` 只剩 **一个** 符号带新版本：`sqrtf@GLIBC_2.43`。
- 成因：交叉工具链的 `LIBRARY_PATH` 里 `/usr/aarch64-linux-gnu/lib`（宿主 Ubuntu 的 glibc **2.43**）排在 sysroot 前面 ⇒ `-lm` 链到了宿主 libm，尽管头文件走的是 trixie sysroot（2.41）。`zcat` 验证：trixie `libm.so.6` 的 `sqrtf` 只有 `GLIBC_2.17`，sid 的才有 `GLIBC_2.43`。
- **实测结论：phoc 0.59 根本不需要 pixman 0.46 的运行时**。把 bundle 里的 pixman 拿掉、让它用系统 0.44：`phoc --version` 正常；再逐符号核对 `nm -D` 的 36 个 `pixman_*` 未定义符号，**trixie 0.44 全部提供**（零缺失）。
- 口径：**bundle 里只放"系统真的没有或版本不够、且 phoc 真用到的库"**；能用系统库就不要背（pixman 就属这一类）。附带教训：以后任何随包库都要先跑 `objdump -T | grep GLIBC_ | sort -V | tail -1` 对 2.41 上界。

### 1.2 换 `/usr/bin/phoc` 不能原地写（Text file busy）

现役 phoc 正在执行，`cat > /usr/bin/phoc` 报 `Text file busy`（第一版脚本就这样）。修法 = 写 `/usr/bin/phoc.new` 再 `mv -f` 原子替换（脚本已改）。

## 2. 单件替换为什么不成立（核心结论）

- 手动以用户身份起（greetd 停掉）：`phoc -v -S -C /usr/share/phosh/phoc.ini` **能起**——DRM 后端、DSI-1、165 Hz modeset、`Enabling shell mode` 全打印出来；只在退出时有一条 `Atomic commit failed`（关闭阶段的正常噪声）。
- 走 greetd（`phosh-session` → `phoc … -E "gnome-session --session=phosh"`）：journal 里能看到 `Running compositor on wayland display 'wayland-0'`，但 20 s 内 phoc 进程消失、`greetd` 报 `greeter exited without creating a session`。
- 差别在于**它要带的 shell 是 phosh 0.46**：phoc 0.59 与 0.46 之间的私有协议/配置面不兼容（`phosh 0.46` 是给 phoc 0.46 写的；phoc 0.59 的 `output-cutouts`/layer-shell/gesture 面都变过，我们的 U3/U4 补丁本身就是按 0.59 重落地的）。⇒ **phoc 0.59 必须与 phosh 0.59 同批上**，这也是 T60 里 B 案（分层升）第 3/4 级本该相邻的原因。
- 唯一没排掉的可能：greetd 下 `WLR_BACKENDS=drm,libinput` 这条路径与手动不同的 libinput/seat 差异。下轮整批升级时如果仍然失败，就按这条单变量查（判据：`journalctl -t phoc` 里有无 `libinput`/`seat` 报错）。

## 3. 下轮整批升级的命令顺序（物料已就绪，见各报告）

```sh
# 1) 先垫依赖（离线校验已 283/283 通过）
sh scripts/phosh059-stage-check.sh                       # 期望 missing: 0
scp -r out/phosh059-stage/* elden-root:/root/p059/
# 2) 装 schemas 51 → gsd 49.1 → xdg-desktop-portal-phosh 0.59 → phosh-common 0.59 → phosh 0.59
#    （逐件 dpkg -i；phosh 的 phoc 依赖已按方案②改成 phoc (>= 0.46)）
# 3) phoc 0.59：sh /root/phoc059-bundle/phoc-059-deploy.sh --apply
# 4) stevia 0.59：sh /root/stevia-059/deploy.sh --apply（同批要改 schema 名引用）
# 5) 判据：桌面起 + grim>60KB + cell ready + --failed 空 + C1–C9
```

## 4. 残留

1. `/usr/local/lib/phoc059/`（私有目录）保留作下轮直接复用；设备上**没有**任何全局库被替换。
2. 本轮删掉的 pixman 留在 `out/phoc059-bundle/deferred/libpixman-1.so.0`（留作「怎么编会踩 GLIBC 2.43」的反例）。
3. 报告链：bundle 结构 = `archive/20261219-reports-old/phoc-059-device-bundle-20261129.md`；补丁重编 = `archive/20261219-reports-old/phoc-059-patched-rebuild-20261129.md`；本文件 = 上机实测与结论。
