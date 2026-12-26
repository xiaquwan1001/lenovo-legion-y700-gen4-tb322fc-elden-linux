> **RETIRED 2026-12-06（T110 #6）**：理由 = 实验阴性（键真生效，`.hkr` 仍 `Root_Detection=1`/`20059`）；上游替代 = 无（实验阴性，判据 = `reports/limbus-singlekey-bootimage-r30-20261206.md` §1–2）。文件保留作证据，勿再上机。

# T57 单键实验：`ro.bootimage.build.fingerprint` 的**存在性**（2026-12-06，NEGATIVE，已回滚）

一次性实验补丁。基线/回退路径同 `patches-userland/droidloom-single-key-build-flavor-20261205/README.md`
（`bb527c6` + 本地补丁集 + R1 mounts）。

## 判据结果 = 阴性

键**真生效**（`getprop ro.bootimage.build.fingerprint` 非空且 = `ro.build.fingerprint`，
`Lenovo/aosp_cf_arm64_only_phone/droidloom:17/CP2A.260605.016/15885347:user/release-keys`），
`.hkr` 仍 `Root_Detection=1` / `ErrCode=20059`（`hackingDetectedTimeFromLaunch=81`），
`Kill Process [20059]` 计数 3，launch 后 3.61 s `pidof` 空；阴性对照 20059 / 3.60 s。
详见 `reports/limbus-singlekey-bootimage-r30-20261206.md` §1–§2。

**前两笔 INVALID 的区分**（不要混记）：run1 = product prop 里没有 `ro.build.fingerprint=` 行，值取不到、键**未写入**
（INVALID-1）；run2 = `ro.product.name` 在 product prop 缺失，缺键不写（INVALID-1）；run3 = 键写入且生效（NEGATIVE）。

## 内容

| 文件 | 说明 |
|---|---|
| `0001-ro-bootimage-build-fingerprint.patch` | 单 hunk（`bind_product_properties()` 末尾 30 行） |
| `README.md` | 本文件 |

## 取值口径（本 image 实测）

Android init 的 `ro.build.fingerprint` 不是 build.prop 里的行，而是启动期用 8 个键拼出来的：
`brand/name/device:release/id/incremental:type/tags`。本 image 的 product prop 里
`ro.product.name` **不存在**（init 从 `ro.product.<partition>.name` 派生），因此补丁取
`ro.product.name`，缺失时回退 `ro.product.product.name`（product 分区名）；其余 7 键按原名直读。
任一键缺失 ⇒ 不写（不拼半截、不硬编码、不从 getprop 取值）。

## 应用 / 编译

```sh
cd build/droidloom-54-src
patch -p1 < /home/xuqianhui/y700-elden/patches-userland/droidloom-single-key-bootimage-20261206/0001-ro-bootimage-build-fingerprint.patch
OUT=$PWD/out/limbus-bootimage-r30-20261206 bash /home/xuqianhui/y700-elden/scripts/droidloom-supervisor-repro.sh --build
```

实测：`development.rs` sha256 = `dfeda290c1578f65cbed19c4bcb1e4b8e0c409d47d9de428f0ecaf84759b661f`；
产物 sha256 = `483f87d42f7036d71f1247a242a4265adbdcabcd908a607d19751d3e26ca9ab9`（3 170 320 B）。
（`--build` 末尾 `check()` 因 sha ≠ 在役 `0f175d5c…` 返回 1，属预期。）

## 部署与回滚

```sh
# 部署（需 root，且必须先备份在役件）
ssh elden-root 'cp -a /usr/bin/droidloom-supervisor /root/droidloom-bootimage-backup-20261206/'
scp out/limbus-bootimage-r30-20261206/build/droidloom-supervisor elden:/tmp/droidloom-supervisor-bootimage
ssh elden 'systemctl --user stop droidloom.service'
ssh elden-root 'install -m755 /tmp/droidloom-supervisor-bootimage /usr/bin/droidloom-supervisor'
ssh elden 'systemctl --user start droidloom.service'   # 等 droidloomctl status 出现 Android is ready
adb -s 10.177.0.2:5555 shell getprop ro.bootimage.build.fingerprint   # 必须等于 ro.build.fingerprint

# 回滚（回到在役 0f175d5c…）
ssh elden 'systemctl --user stop droidloom.service'
ssh elden-root 'install -m755 /root/droidloom-bootimage-backup-20261206/droidloom-supervisor /usr/bin/droidloom-supervisor'
ssh elden 'systemctl --user start droidloom.service'
ssh elden-root 'sha256sum /usr/bin/droidloom-supervisor'   # 0f175d5c15cdaa06cc3798eac432ee5758e9946244c2dceda38cf5381bd3ff76
```

整笔可复跑封装 = `out/limbus-bootimage-r30-20261206/drive.sh`（自带 trap 回滚与 16a/16b 自证）。
