> **RETIRED 2026-12-06（T110 #3）**：理由 = 实验阴性；上游替代 = 无（实验阴性，判据 = `reports/limbus-keys3-20261205.md` §3）。文件保留作证据，勿再上机。

# T57 单键实验：`ro.build.fingerprint` 第 1 段（brand `Lenovo`→`google`）（2026-12-05，阴性，已回滚）

一次性实验补丁，用于把 AppSealing `Root_Detection` 的判据定位到单个属性键。基线 =
`build/droidloom-54-src` HEAD `bb527c6` + 既有 7 文件本地补丁集 + R1 mounts 补丁
（`patches/local/droidloom-r1-mounts-20261130/`，在役二进制已含）；补丁打在该基线上，
打完 `development.rs` sha256 = `456450d8…`。

## 判据结果 = 阴性

`.hkr` 仍 `Root_Detection=1` / `ErrCode=20059`（`hackingDetectedTimeFromLaunch=80`），
`E AppSealing: Kill Process [20059]` 计数 2，launch 后 3.89 s `pidof` 空（首个 kill 行 +0.52 s）。
详见 `reports/limbus-keys3-20261205.md` §3。

## 内容

| 文件 | 说明 |
|---|---|
| `0001-fingerprint-brand.patch` | 单 hunk / 8 行（`bind_product_properties()` 末尾追加一行 prop） |
| `README.md` | 本文件 |

追加的一行：`ro.build.fingerprint=google/aosp_cf_arm64_only_phone/droidloom:17/CP2A.260605.016/15885347:user/release-keys`
—— 只有第 1 段（brand）变了，第 2/3 段与在役值逐字符相同。

## 机制（为什么能只改一段）

cell 的 `/product/etc/build.prop` 是 supervisor 生成的 bind 源（`spec.runtime_dir/android-product.prop`）。
在生成文件末尾显式定义 `ro.build.fingerprint` 后，init 的 `property_derive_build_fingerprint()`
走「已设则跳过」早退，不再用 `ro.product.brand/name/device` 重算 ⇒ 第 2/3 段保持不变。
**本轮实测确认该早退存在**（滤噪后 getprop 稳定 diff 只有 `ro.build.fingerprint` 一个键，2 行）。

## 应用 / 回退 / 编译

```sh
cd build/droidloom-54-src
# 基线：R1 mounts 已在（development.rs = 536c1287…）；否则先 patch -p1 < patches/local/droidloom-r1-mounts-20261130/0001-r1-mounts-cleanup.patch
patch -p1 < /home/xuqianhui/y700-elden/patches-userland/droidloom-single-key-fingerprint-brand-20261205/0001-fingerprint-brand.patch
# 编译（env 同 scripts/build-droidloom-userland-crates.sh，trixie arm64 sysroot；**注意 cp -a 后必须 touch，否则 cargo 不重编**）
cargo build --release --locked --target aarch64-unknown-linux-gnu -p droidloom-supervisor -j6
# 回退：cp 回 R1 基线（source 见 out/limbus-keys3-20261205/src/development.rs.r1）
```

产物 sha256 = `6114fc1345ab99be8c458b2df7580595c111ba215e3353fccde9d80838c93134`（3 164 960 B）；
设备侧必须换 `/usr/bin/droidloom-supervisor`（cell 入口真身，PITFALLS #798）。
回滚目标（在役件）= `0f175d5c15cdaa06cc3798eac432ee5758e9946244c2dceda38cf5381bd3ff76`（3 164 608 B）。
