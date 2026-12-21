# phoc 0.59 上机包准备（bundle + 部署/回滚脚本，2026-11-29 lane）

> 本轮**不上机**。产物：`out/phoc059-bundle/`（7 件运行库 + 主件）、`scripts/phoc-059-deploy.sh`（dry-run 默认 / `--apply` / `--rollback`）、本报告。
> 输入基线：`archive/20261219-reports-old/phosh-059-alignment-feasibility-20261129.md` §1/§0（phoc 0.59 = 静态嵌 wlroots 0.20.2，件 2,176,032 B，GLIBC_2.38，NEEDED 37 缺 0）、`archive/20261219-reports-old/phoc-u3u4-device-window-20261129.md`（在役 sha `500e32cd…`）、`archive/20261219-reports-old/upstream-patch-rebase-matrix-20261129.md`（A/B/C 分类）。

## 1. 结论先行（4 句）

1. **在役补丁面与 phoc 0.59 共存 = 可行**：5 件补丁在 `build/sync-phoc-20261129`（v0.59.0, `caebbe4`）上 `git apply` 逐件全过、**叠打 5 件连击也全过**（见 §2 矩阵）；唯一 FAIL = syncobj（已知，纯空白上下文，按 C 类处理，§2.2）。
2. **设备侧私有携带 sid 运行库方案成立**：phoc 0.59 对旧库的全部风险点收敛在 6 个 soname（libdrm/libxkbcommon/libwayland-\*）+ pixman；7 件已收进 `out/phoc059-bundle/lib/`（§3），走 `/usr/bin/phoc` wrapper + `LD_LIBRARY_PATH=/usr/local/lib/phoc059`，**不改全局系统库**，phosh/其他件不受影响。
3. **没有发现「必须用新版系统库」的硬面**：6 件 sid 库全部私有携带即可（依赖闭包只引 libc/libffi/ld-linux，trixie 在版即有）；pixman 0.46.2 用 lane K 自编件（`build/sync-phoc-20261129/_opt/pixman`）。
4. **一个必须知道的事实**：bundle 里的主件 `phoc-0.59.0`（sha `35155a11…`）是 **lane K 的 pristine 件，不含我方 5 补丁**——本轮任务边界只做 `git apply --check` 级共存验证，未重编。上机前须用 §2 矩阵的 5 补丁在 0.59 树重编一版（一轮 build-slot，估 <10 min），否则会**丢边缘手势/U3U4/honor-any-mode/versiongate**。

## 2. 补丁 × 0.59 共存实测（`git apply --check` 级，跑完 `git checkout -- .`，已复核 clean）

树 = `build/sync-phoc-20261129`（v0.59.0，HEAD `caebbe4`）。命令口径：`git apply --check -v`；连击 = 逐件真 `git apply` 后 `git checkout -- .` 还原并清掉补丁新增的未跟踪件。

### 2.1 逐件矩阵

| # | 补丁 | 在役来源 | 0.59 `git apply --check` | 说明 |
|---|---|---|---|---|
| 1 | `patches/phoc-edge-swipe-20261128/0001-cursor-Add-an-edge-swipe-back-gesture.patch` | 在役树 commit `791b562`（= 此补丁） | **OK** | 注意用 **upstream 面变体**；`patches/phoc-046-edge-swipe-20261128/` 的 0.46 变体 FAIL（上下文含 0.46 独有 include 块，预期内，不用它） |
| 2 | `patches-userland/phoc-gesture-20261129/0001-…Log-drag-offsets…` | 在役件含 | **OK** | 插桩，可留可去 |
| 3 | `patches-userland/phoc-gesture-20261129/0002-…Compensate-for-offset…`（上游 !828 回移） | 在役件含 | **OK** | |
| 4 | `patches-userland/upstream/phoc-output-honor-any-mode.patch` | overrides.tsv 登记 | **OK** | `patches-userland/0001-phoc-honor-any-mode.patch` 另一形态也 OK |
| 5 | `patches/phoc-osk-versiongate-20261111/0001-input-method-relay-activate-osk-on-enable.patch` | overrides.tsv 登记 | **OK** | |
| — | `patches/phoc-syncobj-20261111/0001-desktop-advertise-linux-drm-syncobj-v1.patch` | overrides.tsv 登记 | **FAIL** | 见 §2.2 |

**连击验证**：1→2→3→4→5 顺序真 apply，5/5 成功；改到 `src/{cursor,input-method-relay,layer-shell-effects,output}.c`、`src/meson.build`，新增 `src/gesture-edge-swipe.{c,h}`；随后 `git checkout -- .` + 删除未跟踪新件，`git status` 复核 clean。**故「phoc 0.59 + 我方在役补丁面」编译可行性成立**（未编译，边界见 §6）。

### 2.2 syncobj（C 类处理说明）

- 实测：`git apply --check` FAIL（hunk3@96 上下文空格 5→8）；`git apply --recount` FAIL；`patch -p1 --dry-run --fuzz=0` FAIL。
- 失败点唯一且是**纯空白**（`src/desktop.c:92-96` 结构体块字段同序同内容，仅对齐空格数变了，矩阵报告 §4.1 已定位，0 行代码差异）。
- **C 类处置**：0.59 树上不投原补丁；重编时用「`patch` 后手工落 1 行 / 重生成上下文」落地，或直接放弃（syncobj 是 0.58 期为 waydroid GPU 加速试的 advertise 件，wlroots 0.20.2 静态嵌入后该 listener 注册面已变，价值待重新评估）。**不阻塞本轮 bundle/脚本。**

## 3. 设备侧依赖 bundle（`out/phoc059-bundle/`）

方法：`readelf -d` 实测 pristine 0.59 件的 37 项 NEEDED，对照 trixie 在版版本，把 wlroots 0.20 新 API 依赖的「trixie 过旧」面收私有目录。**私有携带方案（LD_LIBRARY_PATH）成立，无需动全局系统库。**

```
out/phoc059-bundle/
├── phoc-0.59.0            # 2,176,032 B  sha256 35155a11f8922d2434aed815bbca39dd3bfa6325e8af3f574e611b576b349f6e
│                          # ⚠ pristine（无我方补丁），见 §1.4 / §6
└── lib/  (MANIFEST.sha256)
    ├── libdrm.so.2             134,120 B  sha 577b7f91…  ← sid libdrm2 2.4.134-3（trixie 2.4.12x < wlroots 要求 ≥2.4.129）
    ├── libxkbcommon.so.0       330,464 B  sha 5c0339c4…  ← sid 1.13.1-1
    ├── libwayland-client.so.0  134,760 B  sha 1fb2f904…  ← sid 1.26.0-1（trixie 1.23）
    ├── libwayland-server.so.0  134,984 B  sha 1f4891b0…  ← sid 1.26.0-1
    ├── libwayland-cursor.so.0   80,816 B  sha 19bc7894…  ← sid 1.26.0-1（phoc 直需为 client/server；cursor/egl 供 wrapper 环境内 phosh 面一致性）
    ├── libwayland-egl.so.1      67,584 B  sha 211eb0bf…  ← sid 1.26.0-1
    └── libpixman-1.so.0        987,912 B  sha 5d8fbb9a…  ← 0.46.2（lane K 自编，build/sync-phoc-20261129/_opt/pixman；trixie 0.44.0 < 要求 ≥0.46）
```

- 来源：`out/sysroot-sid-arm64/usr/lib/aarch64-linux-gnu`（sid 层 2.4.134 / 1.13.1 / 1.26.0，见 lane K 报告 §0）+ lane K 自编 pixman。
- **未随包的其余 NEEDED**（libinput/libseat/libdisplay-info2/libliftoff/liblcms2/libvulkan/libgbm/libEGL/libudev/xcb 系/glib 系/pango/cairo/libgnome-desktop-3）：trixie 在版满足（lane K 报告 §1 判据），用系统库。
- **分支方案（未触发）**：若上机冒烟发现某件必须全局新版（例如 wrapper 内 phosh 与 phoc 各持一份 libwayland 造成 socket 协议面不一致——理论上不会，wayland 库向后兼容），fallback = 单件 `dpkg -i` sid deb + `apt-mark hold`，逐件登记；本轮无证据需要。

## 4. 部署脚本 `scripts/phoc-059-deploy.sh`（`sh -n` 通过）

- **dry-run（默认）**：只打印动作 + 校验 bundle 在位，不写任何系统路径。
- **`--apply`**：备份 `/usr/bin/phoc`（sha 须 = `500e32cd…`，否则拒装）→ 7 件库装 `/usr/local/lib/phoc059/` + 主件装 `/usr/local/lib/phoc059/phoc` → `/usr/bin/phoc` 换成 `exec env LD_LIBRARY_PATH=…` wrapper → `systemctl restart greetd` → 判据（phoc 进程 / `grim` 截图 >60KB / `droidloomctl` ready / `wlr-randr` Scale=3.000000 / `lisgd-edge-swipe` active / `systemctl --failed` 空）→ **任一失败自动 `do_rollback` 后 exit 1**。
- **`--rollback`**：备份件（`$BACKUPDIR/phoc-500e32cd*`）`install` 回 `/usr/bin/phoc`（覆盖 wrapper）→ `restart greetd` → 进程判据；私有库目录保留不删（与系统隔离，手动 `rm -rf /usr/local/lib/phoc059` 才彻底清）。
- 会话用户自动探测（`ps` 里 phosh 属主 / `/run/user`），可用 `SESSION_USER=` 指定；bundle 路径 `BUNDLE=` 可指。

### 回滚「一件到位」路径与风险

- **一件到位**：`install -m755 /root/phoc-backup-phoc059/phoc-500e32cd* /usr/bin/phoc && systemctl restart greetd`。备份目录独立于 wrapper/库目录，回滚不依赖任何新件存活。
- **核心风险 = phoc 挂了即无桌面**：回滚/救场只能 **ssh**（`ssh root@<设备> 'sh /tmp/phoc-059-deploy.sh --rollback'`）。因此上机窗前提：① sshd 独立于图形会话可用（现状成立，历次设备窗均如此）；② **先跑 `--apply` 前确认备份判据**（脚本 sha 不符即拒装，防把未知件当在役件备份）；③ 判据窗口 20 s 等待 + 6 项全查，假阴性回滚的代价是回到已知在役态，安全方向正确。
- 次要风险：wrapper 依赖 `/bin/sh` 与 `/usr/bin/env`（trixie 必有）；`/usr/bin/phoc.dpkg-dist`（divert 原件）本轮不动，dpkg 侧语义与 2026-11-29 设备窗一致。

## 5. 复现命令（验收入可跑）

```sh
# 补丁共存（只读验证，跑完还原）
cd build/sync-phoc-20261129
for p in patches/phoc-edge-swipe-20261128/0001-*.patch \
         ../patches-userland/phoc-gesture-20261129/000[12]-*.patch \
         ../patches-userland/upstream/phoc-output-honor-any-mode.patch \
         ../patches/phoc-osk-versiongate-20261111/0001-*.patch; do git apply --check -v "$p" && echo OK $p; done
git apply --check -v ../patches/phoc-syncobj-20261111/0001-*.patch   # 预期 FAIL（§2.2）
git status --porcelain -- src meson.build                            # 复核 clean

# bundle
cd out/phoc059-bundle/lib && sha256sum -c MANIFEST.sha256
# 脚本
sh -n scripts/phoc-059-deploy.sh
```

## 6. 未闭环 / 诚实边界

1. **bundle 主件 = pristine 0.59，不含我方 5 补丁**。上机前须：`build-slot take y700-elden:phoc059 --jobs 4` → 0.59 树叠 §2.1 的 5 件（syncobj 按 §2.2 处置）→ 交叉编 → 替换 `out/phoc059-bundle/phoc-0.59.0` → 重新 `readelf -d` 核 NEEDED（5 补丁不引新库，预期不变）→ drop slot。
2. 全部为静态判定（apply-check / readelf / sha）；**运行面零验证**（wlroots 0.20 对旧 phosh 0.46 的 phosh-private/层壳路径 = lane K 报告 §5 已列的必须冒烟项）。
3. 判据脚本里 `wlr-randr`/`grim` 走 `WAYLAND_DISPLAY=wayland-1` 假设；若设备 wayland socket 名不同，改脚本顶部或用 `ls /run/user/<uid>/wayland-*` 现查。
4. 本轮未做 build-slot take（未编译）。

## 7. 最终结论（本轮交付）

- **共存判定：可行**。5/5 在役补丁在 v0.59.0 干净落地（含连击），syncobj 已知 FAIL 按 C 类（纯空白、0 行代码，重编时手工落或弃）。
- **私有携带方案成立**，无需全局换库：`out/phoc059-bundle/lib/` 7 件（libdrm 2.4.134 / libxkbcommon 1.13.1 / libwayland-{client,server,cursor,egl} 1.26.0 / pixman 0.46.2），每件 soname+sha 见 §3。
- **`scripts/phoc-059-deploy.sh`**（绝对路径 `/home/xuqianhui/y700-elden/scripts/phoc-059-deploy.sh`）`sh -n` 通过；备份→装→判据→自动回滚链完整；回滚一件到位 = 备份件覆盖 `/usr/bin/phoc` + `restart greetd`，风险集中在「phoc 挂=无桌面、靠 ssh」。
- **Verify**：`sha256sum -c out/phoc059-bundle/lib/MANIFEST.sha256`；`sh -n scripts/phoc-059-deploy.sh`；`cd build/sync-phoc-20261129 && git status --porcelain -- src meson.build`（应空）。
- **下一步**：build-slot 一轮重编含补丁的 0.59 主件替换 bundle 件，再约设备窗跑 `--apply`。
