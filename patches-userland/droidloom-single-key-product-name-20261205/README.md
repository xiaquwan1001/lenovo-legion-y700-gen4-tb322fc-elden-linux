> **RETIRED 2026-12-06（T110 #2）**：理由 = 实验阴性；上游替代 = 无（实验阴性，判据 = `reports/limbus-single-key-20261205.md`）。文件保留作证据，勿再上机。

# T57 单键实验：`ro.product.name=elden`（2026-12-05，阴性，已回滚）

一次性实验补丁。基线 = `build/droidloom-54-src` HEAD `bb527c6` + 既有 7 文件本地补丁集
（`development.rs` 换件前 sha256 `246aac33…`）+ R1 mounts 补丁
（`patches/local/droidloom-r1-mounts-20261130/`，**在役二进制已含**，本轮编译前重新打上以保持 delta 只有本补丁）。

## 判据结果 = 阴性

`ro.product.name` = `aosp_cf_arm64_only_phone` → `elden` 后，`.hkr` 仍 `Root_Detection=1` / `ErrCode=20059`，
launch 后 ~1 s 被杀。详见 `reports/limbus-single-key-20261205.md`。

## 内容

| 文件 | 说明 |
|---|---|
| `0001-ro-product-name-elden.patch` | 单 hunk / 7 行（`bind_product_properties()` 末尾追加一行 prop） |
| `README.md` | 本文件 |

## 应用 / 回退 / 编译

```sh
cd build/droidloom-54-src
patch -p1 < /home/xuqianhui/y700-elden/patches/local/droidloom-r1-mounts-20261130/0001-r1-mounts-cleanup.patch   # 先回到在役件源码状态
patch -p1 < <(sed 's|a/runtime|runtime|;s|b/runtime|runtime|' \
              /home/xuqianhui/y700-elden/patches-userland/droidloom-single-key-product-name-20261205/0001-ro-product-name-elden.patch)
# 编译（env 同 scripts/build-droidloom-userland-crates.sh，trixie arm64 sysroot）
cargo build --release --locked --target aarch64-unknown-linux-gnu -p droidloom-supervisor -j6
# 回退
cp -a /home/xuqianhui/y700-elden/patches/local/droidloom-r1-mounts-20261130/development.rs.orig \
      runtime/droidloom-supervisor/src/development.rs
```

产物 sha256：`adb0c7c9c71182ffcc43438fd9b8fcfa28aedc7d7b36416441ef727f1247a68a`（3 164 888 B）。
在役件（回滚目标）：`0f175d5c15cdaa06cc3798eac432ee5758e9946244c2dceda38cf5381bd3ff76`。

## 机制说明（为什么是追加一行，而不是改 image 里的值）

cell 的 `/product/etc/build.prop` 是 supervisor 生成的 bind 源（`spec.runtime_dir/android-product.prop`）。
该文件里**没有** `ro.product.name`（只有 `ro.product.product.name`），`ro.product.name` 是 init 用
`ro.product.<partition>.name` **派生**出来的。所以在生成文件末尾显式写 `ro.product.name` 即可让派生跳过，
且不改动 `ro.product.product.name`。副作用：init 的 `property_derive_build_fingerprint()` 会用
`ro.product.name` 重算 `ro.build.fingerprint` 第 2 段 —— 这是同一行的必然派生，无法单独抑制。
