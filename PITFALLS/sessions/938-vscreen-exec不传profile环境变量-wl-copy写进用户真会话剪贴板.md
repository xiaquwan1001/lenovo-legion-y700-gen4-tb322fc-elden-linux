# #938 `vscreen exec` 不传 profile 的 `WAYLAND_DISPLAY`/`XDG_RUNTIME_DIR` ⇒ `wl-copy` 写进用户真会话剪贴板

- **场景**：r109 lane A 在 `vscreen exec lob-remake -- sh -c 'printf recon-token | wl-copy; …'` 里做剪贴板侦察，意图只碰无头 profile；结果 token 进了**用户真会话 `wayland-0` 的剪贴板**（`reports/artifacts/atl-r109-20261215/recon-wl-clipboard.log`）。
- **根因**：`vscreen exec` 不会把 profile 的 `WAYLAND_DISPLAY`/`XDG_RUNTIME_DIR` 注入命令环境 ⇒ `wl-copy` 回落到调用者继承的宿主会话变量（`wayland-0`）；`DISPLAY` 同理需显式给（`DISPLAY=:3 xclip -o` 才碰无头屏 XWayland）。
- **判据/口径**：`vscreen exec` 里跑任何 Wayland 客户端必须**显式设** `WAYLAND_DISPLAY`/`XDG_RUNTIME_DIR`（或先 `env | grep WAYLAND` 自证落点）；只读旁证用 `DISPLAY=:3 xclip -o`；任何"沙箱内"实验后核对有无副作用（剪贴板/通知/会话状态）。见 `reports/atl-func-r109-20261215.md` 边界节。
