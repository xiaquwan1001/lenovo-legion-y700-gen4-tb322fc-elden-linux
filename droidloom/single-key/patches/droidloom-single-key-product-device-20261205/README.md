> **RETIRED 2026-12-06（T110 #4）**：理由 = 实验阴性；上游替代 = 无（实验阴性，判据 = `reports/limbus-keys3-20261205.md` §5）。文件保留作证据，勿再上机。

# T57 单键实验：`ro.product.device`（`droidloom`→`TB322FC`）（2026-12-05，阴性，已回滚）

一次性实验补丁。基线与回退路径同 `patches-userland/droidloom-single-key-fingerprint-brand-20261205/README.md`
（`bb527c6` + 本地补丁集 + R1 mounts；打完 `development.rs` sha256 = `52ba3b7a…`）。

## 判据结果 = 阴性

`.hkr` 仍 `Root_Detection=1` / `ErrCode=20059`（`hackingDetectedTimeFromLaunch=79`），
`Kill Process [20059]` 计数 2，launch 后 4.02 s `pidof` 空（首个 kill 行 +0.56 s）。
`resolve-activity` 仍解析到 `com.ProjectMoon.LimbusCompany/.LimbusCompanyActivity`
（2026-11-29 六键实验那次 PM 不可解析的副作用没有复现在本键上）。详见 `reports/limbus-keys3-20261205.md` §5。

## 内容

| 文件 | 说明 |
|---|---|
| `0001-product-device.patch` | 单 hunk / 7 行（`bind_product_properties()` 末尾追加一行 prop） |
| `README.md` | 本文件 |

追加的一行：`ro.product.device=TB322FC`（值取 2026-11-29 六键实验的同一口径）。

## 变量隔离（源级 1 行，派生 2 键）

实测滤噪后 3 个可见键变化：`ro.product.device`（源）+ `ro.build.product` 与
`ro.build.fingerprint` 第 3 段（init 的 `ro.product.<partition>.device` 派生与
`property_derive_build_fingerprint()` 同一行改动带来的结果，无法单独抑制）。
`ro.product.product.device`（`vsoc_arm64_only`）未变。

## 应用 / 编译

```sh
cd build/droidloom-54-src
patch -p1 < /home/xuqianhui/y700-elden/patches-userland/droidloom-single-key-product-device-20261205/0001-product-device.patch
cargo build --release --locked --target aarch64-unknown-linux-gnu -p droidloom-supervisor -j6
```

产物 sha256 = `5e6264ce8e733d44a6969a44698a2d2b4f9ce36d663bfac4821c4eb1bddf613a`（3 164 880 B）；
回滚目标 = `0f175d5c…`（在役件）。
