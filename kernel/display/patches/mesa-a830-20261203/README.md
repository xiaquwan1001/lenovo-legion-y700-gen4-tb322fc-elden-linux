# patches-userland/mesa-a830-20261203 — T70 备料件：A830v1 chip-id 回移（26.3.1 → 26.1.6）

日期：2026-12-03　任务行：`TASKS/next/T70.md`
上游化/构建账：`archive/20261219-reports-old/mesa-a830-chipid-build-20261129.md`、`archive/20261219-reports-old/vk198-736-persist-20261129.md` §1

## 为什么入仓

本件此前**只存在于宿主 cache 克隆** `~/elden-cache/src/Y700-elden-linux/mesa-26.1.6/a830-chip-id.patch`，
2026-12-03 该 clone 曾整目录消失、已重 clone ⇒ 单点件必须进仓，否则 cache 再丢就要重新查表重写。

## 文件

| 文件 | sha256 | 一句话用途 |
|---|---|---|
| `a830-chip-id.patch` | `b5a2ae8b863e3d5cd18a24e725812c6e24ab1b99b69cba0f56508dc27cb79736` | 给 `src/freedreno/common/freedreno_devices.py` 的 A8XX `add_gpus` 表加一行 `GPUId(chip_id=0xffff44050001, name="Adreno (TM) 830v1")` |

## 上游状态：26.3.1 已含，本件只是回移

- **26.3.1-1 已有该行**：`reports/artifacts/mesa-a830-chipid-20261129/fd-26.3.1-1.py:1549`（上游源码，非 Debian 补丁）。
- **26.2.7 无**（`fd-26.2.7-1.py` 命中 0 次）、**在机的 26.1.6 无** ⇒ 26.1/26.2 均已 EOL，EOL 分支不收新 chip-id。
- ⇒ 不需要任何 Mesa 上游 MR/cherry-pick：要么把这一行回移进 26.1.6 本地件（本件），要么整包 backport 26.3.1（glibc/trixie 可行性未核）。

## 应用与判据（源不在仓内，需现取）

26.1.6 源码树不入仓。主机上现成原件（构建期留下的 orig tarball）：

```sh
mkdir -p /tmp/mesa-orig && cd /tmp/mesa-orig
tar -xf /home/xuqianhui/y700-elden/build/mesa-a830-26.1.6/mesa_26.1.6.orig.tar.xz \
        mesa-26.1.6/src/freedreno/common/freedreno_devices.py
```

已清理时的现取命令（2026-12-03 实测两件均 200）：

```sh
cd /tmp/mesa-orig
curl -LO https://deb.debian.org/debian/pool/main/m/mesa/mesa_26.1.6.orig.tar.xz
curl -LO https://deb.debian.org/debian/pool/main/m/mesa/mesa_26.1.6-1~bpo13+1.debian.tar.xz
tar -xf mesa_26.1.6.orig.tar.xz mesa-26.1.6/src/freedreno/common/freedreno_devices.py
```

判据：

```sh
# ① 仓内件与 cache 件同物（应两行 sha 相同）
sha256sum patches-userland/mesa-a830-20261203/a830-chip-id.patch \
          ~/elden-cache/src/Y700-elden-linux/mesa-26.1.6/a830-chip-id.patch

# ② 能落到 26.1.6 源（pristine 头里只有 0xffff44050000 与 0x44050001）
cd /tmp/mesa-orig/mesa-26.1.6
git apply --check -p1 /home/xuqianhui/y700-elden/patches-userland/mesa-a830-20261203/a830-chip-id.patch   # rc=0

# ③ 产物判据：libgallium 里 0x0000ffff44050001 出现 1 次（小端 8 字节数值）
python3 -c "d=open('/home/xuqianhui/y700-elden/out/mesa-a830-26.1.6/libgallium-26.1.6.so','rb').read(); \
            print(d.count(bytes.fromhex('01000544ffff0000')))"                                             # 1
strings -a /home/xuqianhui/y700-elden/out/mesa-a830-26.1.6/libgallium-26.1.6.so | grep -c '830v1'           # 1（turnip 同 1）
```

③ 的形态说明：表是按 C 结构体编进二进制的（生成头 `build-patched/src/freedreno/common/freedreno_devices.h:117`
= `{ {0, 0xffff44050001}, "Adreno (TM) 830v1", &__info28 }`），所以十六进制串在 `.so` 里**没有 ASCII 形态**
（`0x0000ffff44050001` / `0xffff44050001` 文本命中均为 0）；判据只能按数值字节计数。阴性对照（`patch -R` 重链后
`grep -c 830v1` = 0）见 `archive/20261219-reports-old/mesa-a830-chipid-build-20261129.md` §对照。

产物 sha（构建期 manifest，`out/mesa-a830-26.1.6/manifest.txt`）：
`libgallium-26.1.6.so` = `e9d629bb…`、`libvulkan_freedreno.so` = `a723c69b…`；
2026-11-30 又因 EGL 平台缺失重编过一版（`8c22510e…`，成对换 `libEGL_mesa`，见 `archive/20261219-reports-old/mesa-egl-rebuild-20261130.md`、PITFALLS #786）。

## 回滚口径：`dpkg-divert` + `apt-mark hold`（PITFALLS #654）

```sh
# 换装（apt 升级不覆盖）
dpkg-divert --add --rename --divert /usr/lib/aarch64-linux-gnu/dri/libgallium-26.1.6.so.orig \
  /usr/lib/aarch64-linux-gnu/dri/libgallium-26.1.6.so
cp libgallium-26.1.6.so /usr/lib/aarch64-linux-gnu/dri/libgallium-26.1.6.so
apt-mark hold mesa libgl1-mesa-dri mesa-vulkan-drivers

# 回滚
mv /usr/lib/aarch64-linux-gnu/dri/libgallium-26.1.6.so.orig /usr/lib/aarch64-linux-gnu/dri/libgallium-26.1.6.so
dpkg-divert --remove --rename /usr/lib/aarch64-linux-gnu/dri/libgallium-26.1.6.so
apt-mark unhold mesa libgl1-mesa-dri mesa-vulkan-drivers
```

- 换装前备份现役 3 个 `.so` + sha（`.bak-26.1.6-stock`），回滚后 sha 必须等于备份值。
- 逃生门：设备上预置 `/etc/elden-soft-render`（触发 `LIBGL_ALWAYS_SOFTWARE=1`），坏 Mesa 时 5000/5001 两内核都能软渲染起桌面。
- 自编件必把 Debian 版本号写进源码根 `VERSION`（PITFALLS #781），否则 `SONAME`/`.gnu.version_d` 不符，桌面绿而 cell 起不来。

## 边界

未重新编译、未上机（本件是**已上机件**的源码侧原件，上机读数见 `TASKS/next/T70.md` 抬头与 `archive/20261219-reports-old/vk199-5001-persist-20261129.md`）；
不适用 `checkpatch`（用户态补丁）。本目录只做「原件归档」，不含构建脚本。
