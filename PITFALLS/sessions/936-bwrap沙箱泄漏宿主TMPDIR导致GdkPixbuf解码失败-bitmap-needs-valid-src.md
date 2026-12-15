# #936 bwrap 沙箱泄漏宿主 `TMPDIR` ⇒ GdkPixbuf 解码失败 ⇒ `<bitmap> needs a valid 'src'`

- **场景**：ATL `scripts/atl-sandbox.sh`（bwrap）跑 `com.leocardz.multitouch.test_19`，稳定 `4-framework / system_service`（SIGABRT），而同一 APK 同一前缀在 `atl-run.sh`（无 bwrap）下是 `ran_ok`。
- **根因**：bwrap 只 bind 了 per-apk `SB_TMP` 到 `/tmp`，但宿主环境 `TMPDIR=~/.cache/pi-tmp` 被继承进沙箱且该路径未 bind ⇒ GdkPixbuf 解码失败（`Gdk-CRITICAL: gdk_texture_new_for_pixbuf ... GDK_IS_PIXBUF`）⇒ `<bitmap> needs a valid 'src' attribute` ⇒ 异常传到 JNI `GetMethodID` ⇒ SIGABRT。
- **修法**：bwrap argv 显式 `--setenv TMPDIR /tmp`（沙箱内 `/tmp` 即 `SB_TMP`）。A/B：修前 `4-framework/system_service service=4 signal=1` → 修后 `5-window/ran_ok`（窗口 `Multitouch Test`）；修后 `scripts/atl-sandbox.sh --self-test` 17/0、`scripts/atl-sandbox-tmpdir.sh --self-test` 5/0。
- **判据/口径**：沙箱夹具必须自洽 pin 住 `TMPDIR`/`HOME`/`XDG_*`，不继承宿主临时目录；变量隔离 8 变体（`ctrl` 败 / `tmpdir` 通 / `bind-home` 通 / `xdg` 败）见 `reports/atl-func-r104-20261215.md`。
