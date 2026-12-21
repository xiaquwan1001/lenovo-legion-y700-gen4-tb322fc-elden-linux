// 本地 shim：AOSP android17 不再把 hardware_legacy/power.h 放在 system/core/libsystem。
// 探针 HAL 的传感器全部非 wake-up ⇒ 不求真 wake lock，这里做成 no-op（记账到 stderr）。
#pragma once

#ifdef __cplusplus
extern "C" {
#endif

#define PARTIAL_WAKE_LOCK 0x00000001

static inline int acquire_wake_lock(int lock __attribute__((unused)),
                                    const char* id __attribute__((unused))) {
    return 0;
}

static inline int release_wake_lock(const char* id __attribute__((unused))) { return 0; }

#ifdef __cplusplus
}
#endif
