# gmobile 0.7.5 + elden 面板条目 上机（2026-11-29，父代理）

**一句话结论：设备 `libgmobile.so.0` 已从「自编 0.3.1 + elden 条目」换成「自编 0.7.5 + elden 条目」，运行时 lookup 命中（`Lenovo Legion Y700 Gen4` / `border-radius=80` / 1904×3040 / cutouts 0），桌面起得来、`systemctl --failed` 空、屏正常出帧。**

## 0. 结论数字

| 项 | 值 | 证据 |
|---|---|---|
| 件 | `build/sync-gmobile-20261129/_b-cross/src/libgmobile.so.0`，85,392 B，sha256 `1e425ddd88c17f459b5167ca22c2611c070b0e9370a895deb77dd18baf5a7b79` | §1 |
| 设备安装后 | `/usr/lib/aarch64-linux-gnu/libgmobile.so.0` sha256 逐字相同 | `ssh elden-root sha256sum …` |
| SONAME / 导出符号 | `libgmobile.so.0` 不变；导出符号 **29 → 33（只增 4、零删除）** | §2 |
| panel lookup | `panel: name=Lenovo Legion Y700 Gen4 radius=80 1904x3040 cutouts=0`，rc=0 | §3 |
| gresource | `gresource list` 含 `/mobi/phosh/gmobile/devices/display-panels/lenovo,elden.json` | §1 |
| 会话 | `greetd` active、`phoc`/`phosh`/`phosh-osk-stub` 进程在、`systemctl --failed` 空 | §4 |
| 出帧 | `grim` 1,213,999 B（> 60 KB 门限），sha256 `a235ba76…` | §4 |
| 回滚件 | `/root/gmobile-backup-20261129/libgmobile.so.0-t34custom`（`5e631b75…`）+ 原有 `.bak-20261128` / `.dpkg-dist` | §1 |

## 1. 构建（主机侧）

在 lane K 已交叉编好的 0.7.5 树上只做两件事（不重跑 meson setup）：

```sh
cd build/sync-gmobile-20261129
cp ../../patches-userland/gmobile-elden-20261128/lenovo,elden.json data/devices/display-panels/
# data/gmobile.gresources.xml 在 purism,librem5.json 之后加一行：
#   <file preprocess="json-stripblanks">devices/display-panels/lenovo,elden.json</file>
build-slot take y700-elden:gmobile075-panel --jobs 6
ninja -C _b-cross -j4      # rc=0，[7/7] Linking target src/libgmobile.so.0
build-slot drop <id>
```

核实条目真的进了 gresource（不是只放文件）：

```sh
strings -a _b-cross/src/libgmobile.so.0 | grep -c 'Legion Y700'      # 1
ssh elden-root 'gresource list /usr/lib/aarch64-linux-gnu/libgmobile.so.0 | grep elden'
# /mobi/phosh/gmobile/devices/display-panels/lenovo,elden.json
```

> 注：0.7.5 的 gresource 前缀是 `/mobi/phosh/...`（0.3.1 是 `/sm/puri/...`）——与 T60 记的 schema 改名同源，**读 gresource 的判据要按版本换前缀**。

## 2. ABI 核对（替换前做的，重点）

`archive/20261219-reports-old/phosh-059-alignment-feasibility-20261129.md` §3 说「soversion 仍为 0、ABI 只增不改，可原位替换」。父代理独立复核（不采信自报）：

```sh
aarch64-linux-gnu-nm -D --defined-only /tmp/gm-old-031.so | awk '{print $3}' | sort -u > sym-old.txt   # 29 个
aarch64-linux-gnu-nm -D --defined-only …/libgmobile.so.0  | awk '{print $3}' | sort -u > sym-new.txt   # 33 个
comm -23 sym-old.txt sym-new.txt    # 空 ⇒ 零删除
comm -13 sym-old.txt sym-new.txt | wc -l   # 4 个新增
```

反汇编进一步确认两个易被误判为「签名变了」的函数实际**没变**（旧件 `gm_device_info_new` 同样把 x0 当 `compatibles` 属性传、`gm_device_tree_get_compatibles` 同样是双参 `(sysroot_root, GError**)`）：
`aarch64-linux-gnu-objdump -d --start-address=0x7830 --stop-address=0x7868 /tmp/gm-old-031.so`。
⇒ `phoc`/`phosh` 0.46 的 `gm_device_info_new ((const char * const *)compatibles)` 调用在新件上语义一致。

**工具事实（给以后写探针的人）**：`gmobile.h` 要求 `-DGMOBILE_USE_UNSTABLE_API`；`gm_device_info_new(NULL)` 也能工作（回落到读 `/proc/device-tree`），这也是 T34 报告里那个「无参 `./t`」探针能通过的原因，别据此认为签名是 0 参。

## 3. 运行时 lookup 判据（新写的小探针）

```sh
# 主机交叉编（sysroot = out/sysroot-sid-arm64）
ELDEN_AARCH64_SYSROOT=$SR build/tools/cc-aarch64-trixie.sh -DGMOBILE_USE_UNSTABLE_API \
  -I build/sync-gmobile-20261129/src -I build/sync-gmobile-20261129/_b-cross \
  -I $SR/usr/include/glib-2.0 -I $SR/usr/lib/aarch64-linux-gnu/glib-2.0/include \
  -I $SR/usr/include/json-glib-1.0 /tmp/gmprobe.c -o /tmp/gmprobe \
  build/sync-gmobile-20261129/_b-cross/src/libgmobile.so.0 -lgio-2.0 -lgobject-2.0 -lglib-2.0 -ljson-glib-1.0
scp /tmp/gmprobe elden-root:/tmp/ && ssh elden-root '/tmp/gmprobe'
```
输出（设备上）：`compat: lenovo,elden` / `compat: qcom,sm8750` / `panel: name=Lenovo Legion Y700 Gen4 radius=80 1904x3040 cutouts=0`，rc=0。

## 4. 上机与回归

```sh
ssh elden-root 'install -m 0644 /tmp/libgmobile-075-elden.so /usr/lib/aarch64-linux-gnu/libgmobile.so.0
                ldconfig; systemctl restart greetd; sleep 12; systemctl --failed --no-legend'
ssh elden 'elden-wake; grim /tmp/shot-075.png'
```
- `systemctl --failed` = 空；`greetd` active；`phoc 238537` / `gnome-session-binary` / `phosh 238610` / `phosh-osk-stub 238856` 全在。
- journal 本轮窗口无 `segfault`/coredump（`/var/lib/systemd/coredump` 空）。
- `grim` 1.21 MB 正常出帧（PITFALLS #735 判据：> 60 KB）。
- 圆角 80 px 在 `scale=3` 下仍落在 phosh 默认 9 逻辑 px 内边距内 ⇒ **顶栏像素零变化是正确结果**（推导见 `archive/20261219-reports-old/gmobile-t34-build-deploy-20261128.md` §4，不重做 A/B）。

## 5. 残留

1. `libgmobile-common` 仍是 0.3.1-1（`hi`）。0.7.5 的静/动态资源都在库内 gresource（`gresource list` 已证），本轮未见缺件；若日后 phosh 0.59 报 schema/资源缺失，再按 sid 包补 `libgmobile-common 0.7.5`。
2. 顶栏/圆角的**视觉**判据仍等价于「零变化」，不是新验证；真要「看得见圆角避让」需改 phosh 的 `MIN_PADDING` 推导（属上游议题，不在本机打补丁）。
3. `libgmobile-common`/`libgmobile0` 的 `apt-mark hold` 与 `dpkg-divert` 仍在位（PITFALLS #654），下次重建/升级要重打。
