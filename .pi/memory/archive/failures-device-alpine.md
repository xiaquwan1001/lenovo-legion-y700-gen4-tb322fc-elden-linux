# failures-device.md — Alpine 期条目归档（2026-12-03 迁出，11 条）

> **为什么归档**：设备根自 2026-10-26 起由 Alpine 换到 Debian/Mobian（用户决定，`INDEX.md` §2 末「宿主 rootfs 方向（Alpine → Debian/Mobian，2026-10-26 用户定）」一行），2026-12-02 桌面栈切 Debian forky 上机（`INDEX.md` §0 T88）。`failures-device.md` 首条「设备根现态（2026-12-03 实测）」= `/etc/os-release` Debian GNU/Linux forky/sid、PID1 = systemd、`pgrep` = procps-ng 4.0.7。⇒ 下列条目的**主线口径**（apk / openrc / rc-service / runlevels / busybox ash / Alpine 包名）在现根上不再成立：不是被同事实的更新条目改写，而是发行版前提整体消失。
> **归档纪律**：正文**逐字保留**（含原有 `— Failed:` 尾巴），每条后追加一行 `> 归档附注（2026-12-03）` 修正失效指针并给出现根对应面；不确定的写成「待核」。活文件 `failures-device.md` 每条只留一行指针 `→ archive/failures-device-alpine.md`。
> **回查旧文**：本次迁移前全文 = `git show 5145df3c4d:.pi/memory/failures-device.md`（迁出块逐字可比）。
> **命名**：仓根 `archive/` 的习惯是 `<YYYY-MM-DD>-<topic>/` 目录（`archive/` 下 12 个日期目录），但本批 gate 只允许写 `.pi/memory/**`，故按任务书落在 `.pi/memory/archive/failures-device-alpine.md`（扁平名，指针行短）。
> **不迁的**：带 Alpine 字样但主线仍有效的条（POSIX sh 纪律 / `pgrep -x` 判据 / depmod WARNING / Wireplumber 占 fd / libcamera 主机交叉编 / APKINDEX 网络层）留在活文件，判据部分与发行版无关。

---
Alpine apk 坑：设备 /etc/apk/world 若残留「未安装」的包（如掉电中断的 epiphany），任何 apk add 都会去补它整条依赖树（实测 151 包）→ 先从 world 摘掉。设备侧 apk 走 USB+代理很慢（单次上百 MB 易超时）→ 大包一律走主机侧 qemu-aarch64 免 sudo 构建流程。
> 归档附注（2026-12-03）：`/etc/apk/world` 在现 Debian 根上不存在——现根对应面 = apt/dpkg（`dpkg -l`、`apt-mark showmanual`、`/etc/apt/sources.list.d/`，设备侧未复核）。「大包一律走主机侧免 sudo 构建」的手法与发行版无关，仍可照用。
---
Alpine 的 PAM 配置在 /usr/lib/pam.d/（base-auth/base-account/base-password/base-session），/etc/pam.d/ 下只有少数条目；greetd 的 /etc/pam.d/greetd 用 include base-*，但这些 base-* 其实来自 linux-pam 包把文件装到 /usr/lib/pam.d/——设备上缺的是 /etc/pam.d 侧的条目，不是 pam_elogind.so（/lib/security/pam_elogind.so 不存在，elogind 提供的是 /usr/lib/security/pam_elogind.so）。
> 归档附注（2026-12-03）：`/usr/lib/pam.d/` 与 `/etc/pam.d/` 分置是 Alpine 布局；现 Debian 根 PAM 走 `/etc/pam.d/` + `pam-auth-update` 管 `common-*`（设备侧未复核），`/lib/security/pam_elogind.so` 不存在这一说法随 elogind 一起作废（现根无 elogind）。
---
Alpine 的 openrc 包**不含 `/sbin/openrc-shutdown`**（只带 openrc/openrc-run/rc-service/rc-update/rc-sstat/service/start-stop-daemon/supervise-daemon/rc-sstat）；Alpine 关机链靠 /etc/inittab + busybox init 收信号，所以 G1-25 假关机只有换 PID1 到 busybox init（→ OpenRC）才能根治。
> 归档附注（2026-12-03）：`TASKS/G1.md` 已把 G1-25 标「换 systemd 根后此问题域已消失，仅存档」、G1-32（OpenRC 化）标「已被 Debian+systemd 根取代」；`/sbin/openrc-shutdown`、`/etc/inittab` 在现根均无。现根关机链判据 = `loginctl reboot` 干净重启 + `systemctl --failed` 空。
---
装 GNU 工具（coreutils/findutils/grep/sed/gawk）到 Alpine 设备会 **shadow busybox**（init 与 ssh 上下文同 PATH `/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin`，`/usr/bin` 排在 `/bin` 前）⇒ 每次装完必须实测重启能否起来（本次 ×2 通过，SSH ~30s 恢复、桌面/会话/服务全绿），不能只验证命令跑通。（2026-12-03 合并同事实条目：「装 GNU coreutils/findutils/grep/sed 后会 shadow busybox」；本条为 Alpine 期口径。）
> 归档附注（2026-12-03）：shadow 只在 busybox 当 init/applet 时成立；现根 PID1 = systemd、无 busybox 作 init（设备侧未复核）。「装完必须实测重启能否起来，不能只验证命令跑通」的纪律照旧有效，见 `failures-device.md` 首条现态条。
---
Alpine 侧 openrc 0.63.2 + 82 个 /etc/init.d 服务 + 全部 *-openrc 包已装齐，但 /etc/runlevels/* 全空、rc-update show 无输出、PID1 = 自研 /bin/sh /init ⇒ 三套服务管理并存、一套在跑。启用 OpenRC 后可解 8 类用户态 bug，无需换发行版。唯一结构性收益：/sbin/openrc-shutdown 不在 alpine 的 openrc 包里（openrc 包只带 openrc/rc-service/rc-update/openrc-run/start-stop-daemon/supervise-daemon），关机链需换 PID1 才能根治。
> 归档附注（2026-12-03）：`/etc/runlevels/*`、`rc-update`、82 个 `/etc/init.d` 服务全是 Alpine 期台账；现根服务管理 = systemd，验收口径见 `TASKS/G1.md` G1-32「现口径」列。
---
Alpine 相机前端 app 可从仓库装（community）：megapixels 2.1.0、snapshot 50.0（GNOME）、plasma-camera 2.1.1；`libcamera-gstreamer` 提供 libcamerasrc（需另装 gstreamer-tools 才有 gst-inspect-1.0）。`cam` 输出 ABGR8888 即软件 ISP 已完成去马赛克。
> 归档附注（2026-12-03）：仓库与包名（Alpine community 的 megapixels 2.1.0 / snapshot 50.0 / plasma-camera 2.1.1）随根变化；Debian 根上这几个包是否在库**未核**（待核 2026-12-03）。「`cam` 输出 ABGR8888 ⇒ 软 ISP 已完成去马赛克」的判据与发行版无关。
---
Alpine 3.24 无 /etc/bash.bashrc——bash 系统级启动文件只有 /etc/profile.d/*.sh（由 /etc/profile 的 for 循环 source）。关键行为差异：交互式 SSH（ssh user@host）触发 login shell → source /etc/profile → 执行 profile.d；非交互式命令执行（ssh user@host 'cmd' 或 ssh -T）不触发 login shell → profile.d 不执行。要让非 login SSH 也拿到环境，需写入 ~/.bashrc（交互式非 login）或 ~/.bash_profile（login），Alpine 默认两者都不存在需自建。
> 归档附注（2026-12-03）：现 Debian 根有 `/etc/bash.bashrc`（`/etc/profile.d/*.sh` 与 login/非 login 的 shell 语义不变），故「系统级 bash 启动文件只有 profile.d」这个前提只在 Alpine 成立。
---
本 Alpine (v3.24) 的 OpenSSH sshd 不支持 sshd_config.d/*.conf 中的 `UsePAM` 选项（报 Unsupported option UsePAM），且 restart 会因「already running」失败——需 HUP 信号（`kill -HUP $(pgrep sshd)`）而非 OpenRC restart。PermitUserEnvironment 单独可用。
> 归档附注（2026-12-03）：现根 sshd = Debian openssh-server，`sshd_config.d/*.conf` 与 `UsePAM` 均受支持（同构面在本机 Ubuntu 上核到该目录存在；**设备侧未复核**）。`kill -HUP $(pgrep sshd)` 代替 restart 的手法仍通用。
---
Alpine aarch64 设备侧无 `glmark2` 包（apk 报 no such package）。GPU 快测可用 `mesa-demos`（已装，9.0.0-r6）里的 `kmscube`（DRM 直驱，无需 Wayland/X11，SSH 下可跑）和 `es2gears`。`es2_info` 需要 display 环境（WAYLAND_DISPLAY 或 X11 $DISPLAY），纯 SSH 下报 `couldn't open display`。
> 归档附注（2026-12-03）：「apk 报 no such package」只是 Alpine 仓的事实；现根用 apt，`glmark2` 在 Debian 库里的可用性**未核**（待核 2026-12-03）。`kmscube` / `es2_info` 对 display 环境的依赖判据与发行版无关。
---
设备侧 apk 装包后报 `N errors; … in N packages` 但只列出已装条目、看不到具体失败——apk-tools 3.0.8 已无 `apk fix --dry-run`（报 unrecognized option 'dry-run'）；查错应看 /var/log/apk.log 尾部 + `apk audit`、`apk fix --simulate` 或逐包 reinstall（不带 dry-run 的 `apk fix`），并确认具体是哪两个包的 trigger 失败（Alpine 上常见是 busybox/desktop-file 类 trigger）。另：该「N errors」往往**不是本次操作造成**，而是累积自历史损坏包状态——本次 `apk add musl-locales musl-locales-lang` 报 '2 errors' 实为 10-11 就损坏的 fastfetch-bash-completion / fastfetch-zsh-completion，别被 surface 错误误导。（2026-12-03 合并同事实条目：「Alpine apk 的『N errors』输出不是本次操作造成的」。本条为 Alpine 期口径。）
> 归档附注（2026-12-03）：`/var/log/apk.log`、`apk audit`/`apk fix`、apk-tools 3.0.8 全是 Alpine 期；现根对应面 = `apt-get -f install`、`dpkg --audit`、`/var/log/apt/term.log`（设备侧未复核）。「surface 错误常来自历史损坏包状态、不是本次操作造成的」这条判断力照旧有效。
---
Alpine（musl）的包名与 glibc 发行版不同：`libyaml-dev` 不存在，要用 `yaml-dev`（提供 /usr/include/yaml.h 与 pkgconfig/yaml-0.1.pc），运行时是 `libyaml`/`py3-yaml`；`apk search -x libyaml` 才会列出 libfyaml 等相近名。libcamera/meson 的 `yaml-0.1` 依赖同理是 `yaml-dev`；Python 的 `py3-ply`/`py3-jinja2` 需单独装，否则 meson 配置阶段报 `ModuleNotFoundError: No module named 'ply'`。装包前先 `apk search`。交叉编 libcamera 只需从设备 sysroot 取 yaml-0.1。（2026-12-03 合并同事实条目：「Alpine 包名与 Debian 不同：libcamera/meson 的 yaml-0.1 依赖」。本条为 Alpine 期口径。） — Failed: 按 Debian/Ubuntu 名 apk add libyaml-dev 会 no such package
> 归档附注（2026-12-03）：musl/Alpine 包名映射只在 Alpine 根成立；现 Debian 根要的就是 `libyaml-dev`，且「交叉编 libcamera 用 Alpine rootfs 当 sysroot」的前提随根切换而作废（设备侧当前前缀未复核，见 `failures-device.md` 首条现态条）。
---
