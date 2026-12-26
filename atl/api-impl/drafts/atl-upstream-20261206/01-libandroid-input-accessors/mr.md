<!-- 目标：gitlab.com/android_translation_layer/android_translation_layer，MR，目标分支 master
     标题：libandroid: add AKeyEvent_getAction and AInputEvent_getDeviceId
     描述正文（可直接粘贴，`---` 之后不要贴）： -->

Adds two NDK input accessors that libandroid does not export.

`AKeyEvent_getAction()` and `AInputEvent_getDeviceId()` are declared by the NDK
headers and referenced by apps, but libandroid has neither, so
bionic_translation's linker stops at `cannot locate symbol "..."` (linker/linker.c:1875)
and then `failed to link libgame.so` (linker/linker.c:2929). The lookup is
`bionic_<sym>` first, then the symbol itself (linker/linker.c:1824, :1828), so
libandroid has to export every accessor an app references.

Measured on the upstream test APK `ndk_sample_endless_tunnel` at b87f0455f:

```
$ unzip -p ndk_sample_endless_tunnel.apk lib/x86_64/libgame.so > libgame.so
$ nm -D --undefined-only libgame.so | grep -E 'AKeyEvent_getAction|AInputEvent_getDeviceId'
                 U AInputEvent_getDeviceId
                 U AKeyEvent_getAction
```

Both are stubs, in the same spirit as the existing `AKeyEvent_getKeyCode()`:
ATL only synthesizes touch events (`make_touch_event`), so no key event reaches
`AKeyEvent_getAction()` and it reports `AKEY_EVENT_ACTION_DOWN` (0); input
devices are not tracked, so `AInputEvent_getDeviceId()` reports the virtual
device id 0 for a live event and -1 for NULL, matching the neighbours above it.

With both exported the APK links and reaches the window; the next failure is a
missing `libOpenSLES.so.1`, i.e. unrelated.

Two commits: the second applies on top of the first, both are independent
symbol additions.

Assisted-by: pi coding agent (LLM)

---
<!-- 发后核对（写进报告，不贴进 MR）
  · 页面读数：MR iid + pipeline lint job 状态（`.gitlab-ci.yml` 的 lint 只在 MR 上跑）
  · 若 CI 报 clang-format：用 CI 同版本二进制复跑
      /tmp/cfart/build/bin/clang-format -Werror --dry-run src/libandroid/input.c
    （本机已核 = CLEAN，见 ../README.md §门禁） -->
