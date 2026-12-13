# #918 root over ssh 读 `gsettings` 拿到的是 root 自己的空 dconf（不是用户的真值）

**现象（2026-12-13 r93）**：`ssh root@192.168.7.1 'gsettings get mobi.phosh.shell force-adaptive'` 返回
`@as []`，而文档记录用户会话里是 4 项（`['firefox-esr.desktop', …]`）⇒ 差一步就会判成「用户值被清空/回归」。

**真相**：`gsettings`/dconf 是按**用户**取库的；root 无会话、读的是 root 自己的（空）配置。
同一命令加 `su -l xuqianhui1001 -c` 后立刻得到 4 项；`strings ~xuqianhui1001/.config/dconf/user` 里也能见到这些 id。

**口径**：设备侧一切 `gsettings`/dconf/`systemctl --user`/`busctl --user` 读数，**必须**以会话用户身份取：
```sh
ssh root@192.168.7.1 'su -l xuqianhui1001 -c "gsettings get mobi.phosh.shell force-adaptive"'
# 需要给非登录进程带环境时（gsettings 不读 $XDG_RUNTIME_DIR 也行，但 systemctl/busctl 必须）：
#   su - xuqianhui1001 -c "XDG_RUNTIME_DIR=/run/user/1001 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1001/bus …"
```
- 反例：`su - xuqianhui1001 -c` 下的 `systemctl --user` 仍需 `XDG_RUNTIME_DIR`（否则报未定义）。
- 判据：拿到 `@as []`/`b false` 这类「空态」时，先换用户身份复读一次再下结论。
