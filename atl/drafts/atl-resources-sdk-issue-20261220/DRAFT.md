Issue title: api-impl: should RESOURCES_SDK_INT follow targetSdkVersion so -vNN resource qualifiers match?

Status: DRAFT — not sent (prep only; pending independent review and send gate).

---PASTE-BEGIN---
`Build.VERSION` sets `RESOURCES_SDK_INT` = `SDK_INT`, from the APK's `minSdkVersion` (src/api-impl/android/os/Build.java:134-153). `AssetManager` passes it as the config `sdkVersion` (AssetManager.java:130 -> android_content_res_AssetManager.c:139-145), so `-vNN` entries only match when `minSdkVersion >= NN`; `drawable-v24` resources never match at minSdk 21.

The warning at Build.java:144 about forcing `RESOURCES_SDK_INT` != `SDK_INT` is why I'm asking before sending a patch.

Measured with `views_widgets_samples_flower_finder` (minSdk 21, targetSdk 30; `resource 0x7f07009a drawable/rose -> (v24) res/drawable-v24/rose.png`):

- before: `Resources$NotFoundException: Resource ID #0x7f07009a` x8, `Fatal signal 6 (SIGABRT)`, window 1 colour.
- with `RESOURCES_SDK_INT = max(minSdk, targetSdkVersion)` (SDK_INT unchanged): no exceptions, window 619 colours, ran to the 60 s timeout.

Is deriving `RESOURCES_SDK_INT` from `targetSdkVersion` (a new `EarlyPackageParser.parseTargetSdkInt()`) the intended direction, or is another source (e.g. platform SDK constant) preferred? I can send a patch once direction is clear.

Assisted-by: pi coding agent (LLM); reviewed and edited by the author.
---PASTE-END---
