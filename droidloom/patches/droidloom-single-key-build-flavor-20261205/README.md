> **RETIRED 2026-12-06（T110 #5）**：理由 = 实验阴性；上游替代 = 无（实验阴性，判据 = `reports/limbus-keys3-20261205.md` §4）。文件保留作证据，勿再上机。

# T57 单键实验：`ro.build.flavor`（`aosp_cf_arm64_only_phone-user`→`TB322FC-user`）（2026-12-05，阴性，已回滚）

一次性实验补丁。基线与回退路径同 `patches-userland/droidloom-single-key-fingerprint-brand-20261205/README.md`
（`bb527c6` + 本地补丁集 + R1 mounts；打完 `development.rs` sha256 = `e1467084…`）。

## 判据结果 = 阴性

`.hkr` 仍 `Root_Detection=1` / `ErrCode=20059`（`hackingDetectedTimeFromLaunch=49`），
`Kill Process [20059]` 计数 2，launch 后 3.66 s `pidof` 空（首个 kill 行 +0.54 s）。
详见 `reports/limbus-keys3-20261205.md` §4。

## 内容

| 文件 | 说明 |
|---|---|
| `0001-build-flavor.patch` | 单 hunk / 7 行（`bind_product_properties()` 末尾追加一行 prop） |
| `README.md` | 本文件 |

追加的一行：`ro.build.flavor=TB322FC-user`（值取 2026-11-29 六键实验的同一口径）。

## 变量隔离

product prop 由 Android 最后加载，追加行覆盖 image 的 `ro.build.flavor`。
实测滤噪后只有 `ro.build.flavor` 一个键变化（2 行 diff），`ro.build.description` / `ro.product.*` 未动。

## 应用 / 编译

```sh
cd build/droidloom-54-src
patch -p1 < /home/xuqianhui/y700-elden/patches-userland/droidloom-single-key-build-flavor-20261205/0001-build-flavor.patch
cargo build --release --locked --target aarch64-unknown-linux-gnu -p droidloom-supervisor -j6
```

产物 sha256 = `3096ea0199a640818bcfd1f02e9fb1ddf790dfb98f372d3f31f6faedcfa52da7`（3 164 904 B）；
回滚目标 = `0f175d5c…`（在役件）。
