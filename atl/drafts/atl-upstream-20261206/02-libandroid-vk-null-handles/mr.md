<!-- 目标：gitlab.com/android_translation_layer/android_translation_layer，MR，目标分支 master
     标题：libandroid: refuse a Vulkan surface without native handles
     描述正文（可直接粘贴，`---` 之后不要贴）： -->

`bionic_vkCreateAndroidSurfaceKHR()` passes `native_window->x11_display` and
`->egl_window` (or the Wayland pair) to the driver without checking them. In the
default architecture `ANativeWindow_fromSurface()` does not create a sub-surface,
so both are NULL; `vkCreateXlibSurfaceKHR()` still returns `VK_SUCCESS`, and the
driver then dereferences the NULL display in
`vkGetPhysicalDeviceSurfaceCapabilitiesKHR()`, crashing inside
`XGetWindowAttributes()`.

Reproduced with `sample_unity_app` on the default path (no `ATL_DIRECT_EGL`):

```
signal 11 (SIGSEGV), code 1 (SEGV_MAPERR), fault addr 0x968
#00 XGetWindowAttributes+21
```

With the two checks below the call returns `VK_ERROR_INITIALIZATION_FAILED`
instead, the way the same function already refuses an unknown GDK backend, and
the app goes on to render its window (all five window stages reached, window
visible). The `ATL_DIRECT_EGL=1` path, which does create a sub-surface, is
unaffected; the samples that never touch `vkCreateAndroidSurfaceKHR` are
unaffected by construction.

Assisted-by: pi coding agent (LLM)

---
<!-- 发后核对（写进报告，不贴进 MR）：MR iid + lint pipeline；A/B 证据指针见 ../README.md -->
