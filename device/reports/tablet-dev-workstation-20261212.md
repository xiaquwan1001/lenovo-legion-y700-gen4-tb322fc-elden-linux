# 平板当 dev 工作站：部署读数（2026-12-12 00:0x CST）

> 背景：主机 2026-12-11（周六）24:00 侧断电，把 `Median` / `PiliPlus` / `pi-hub` 三条线的一部分自主作业迁到平板。
> 本文只记**实测过的数字**；每条都能被下面那条命令复核。设备 = 本机平板 TB322FC（`ssh root@192.168.7.1`，USB-NCM）。

## 0. 一句话结论

平板已成为**能自己跑 pi agent 的 aarch64 Debian 工作站**：Flutter 3.50.2（arm64 dart-sdk 实测可执行）、
JDK 21、Node 24.22 + pi 1.9.1 + pi-hub 0.28.0（systemd user 单元 + linger，开机自启，`0.0.0.0:6768`），
模型走**公网 USTC 直连**（不依赖主机的 litellm）。Android SDK 正在装，`aapt2` 架构面有已知风险（§5）。

## 1. 网络面（判据：谁可达、谁不可达）

| 目标 | 平板直连 | 经主机代理 `192.168.7.9:7890` |
|---|---|---|
| `mirrors.ustc.edu.cn` | 200 | — |
| `pub.dev` | 200 | — |
| `api.llm.ustc.edu.cn/v1/models` | 200 | — |
| `github.com` | 不通 | 200 |
| `dl.google.com` | 不通（超时） | 200（~170 KB/s） |
| `maven.aliyun.com` | 206 | — |
| `repo.maven.apache.org` | 206 | — |

⇒ 主机断电后：**USTC 源 / pub / npm / api.llm / aliyun maven 仍然可用**；`github` 与 `dl.google.com` 不可用。
绕法已落盘：`/root/.gradle/init.gradle`（Google Maven + Maven Central + pluginPortal → aliyun 四个镜像）。

## 2. 已装件（版本都是命令回读值）

| 件 | 版本 | 位置 | 判据命令 |
|---|---|---|---|
| Flutter SDK | 3.50.2（engine 4d35714800b9266b6693a58e1225ecd7e9e45ed7） | `/opt/flutter-sdks/3.50.2` | `flutter --version` |
| dart | SDK 自带（**arm64**） | 同上 `bin/cache/dart-sdk` | `file bin/cache/dart-sdk/bin/dart` → aarch64 |
| OpenJDK | 21.0.13.1+2-1（apt，headless） | `/usr/lib/jvm/java-21-openjdk-arm64` | `java -version` |
| Node | v24.22.0（npm 11.19.1） | `/opt/node-v24.22.0-linux-arm64` → `/opt/node` | `node -v` |
| pi | 1.9.1 | `/opt/pi/node_modules/@earendil-works/pi-coding-agent` | `pi --version` |
| pi-hub | 0.28.0（`pi-hub-server`） | npm -g → `/opt/node/bin/pi-hub` | `pi-hub --version` |
| Android cmdline-tools | 19.0 | `/opt/android-sdk/cmdline-tools/latest` | `sdkmanager --version` |
| 统一环境 | `/etc/profile.d/elden-dev.sh` | — | PATH/ANDROID_HOME/USTC_KEY_1 |

坑（已修）：**直接 `rsync` 主机 `~/flutter/sdks/3.50.2` 过来不能用** —— 里面 `bin/cache/dart-sdk` 是 x86_64，
平板执行报「可执行文件格式错误」。修法 = 删 `bin/cache/dart-sdk` 与 `*.stamp` 后重跑 `flutter`，
让 SDK 自己按 arch 下载（`FLUTTER_STORAGE_BASE_URL=https://storage.flutter-io.cn`，实测可下）。
`flutter doctor`（无 Android SDK 时）: Linux toolchain ✓ / Connected device ✓ / Network resources ✓。

## 3. 模型面：公网 USTC 直连（不依赖主机 litellm）

- 提供方写进 `/root/.pi/agent/models.json`：`ustc-direct`，`baseUrl=https://api.llm.ustc.edu.cn/v1`，
  `api=openai-completions`，`apiKey=$USTC_KEY_1`，`compat.supportsDeveloperRole=false`。
- 模型 id 用**上游真名**（主机侧的 `ustc-dsf` 是 litellm 别名，直连会 403 `key_model_access_denied`）：
  `deepseek-flash`、`deepseek-flash-2`、`glm-5.3-flash`、`qwen3.8-flash-next`（`GET /v1/models` 回读一致）。
- 密钥只落 `/etc/pi-ustc.key`（0600）与 `/root/.config/pi-hub/hub.env`（0600），**不进仓库、不进记忆文件**。
- `pi --list-models | grep ustc-direct` → 4 条可见；`/root/.pi/agent/settings.json` 默认
  `ustc-direct/deepseek-flash`。
- **预算口径**（`GET https://api.llm.ustc.edu.cn/key/info` 回读）：`budget_limits` = 3h/$30 + 12h/$70，
  24h `max_budget` $100；部署时刻 **12h 档已用 $70.02 ⇒ 全部 6 把 key 都 422 `budget_exceeded`**，
  `reset_at = 2026-12-12T00:00:00+08:00`。⇒ 平板自主作业的**唯一外部硬约束 = 这个 12h/3h 预算窗口**。

## 4. pi-hub 面

- `pi-hub install --host 0.0.0.0 --port 6768` → `/root/.config/systemd/user/pi-hub.service`（0644）；
  `loginctl enable-linger root` = yes ⇒ 断电重启后自动起。
- `pi-hub status --doctor`：`pi version: 1.9.1` / `write guard: owner pointer` / `models: 4 available (ustc-direct)`；
  唯一 WARN = 会话目录未生成（`/root/.pi/agent/sessions` MISSING，首跑 pi 后自生）。
- 判据：`curl -o /dev/null -w '%{http_code}' http://127.0.0.1:6768/v1/health` → **401**（未带令牌 = 通）；
  主机侧 `curl http://192.168.7.1:6768/v1/health` → **401**；`ss -ltnp` → `0.0.0.0:6768`。
- `pi-hub install` 会**重写** `~/.config/pi-hub/hub.env`，`USTC_KEY_1` 是装完再追加的（顺序别弄反）。

## 5. 代码与 Android 面

- 三个仓已整树落到平板 `/root/work/`（rsync -az，主机侧 git 均 clean）：
  `Median`（136M，main）、`PiliPlus`（160M，main）、`pi-hub-suite`（354M，master）。
- **Median 不是 Flutter 项目**：`app/build.gradle` = Kotlin + `com.android.application`，`compileSdk 36`，
  AGP 8.10.1 默认 build-tools，Gradle wrapper `8.13`。⇒ 它要的是 **Android SDK + JDK**，不是 Flutter。
  PiliPlus 才是 Flutter（`.fvmrc` = 3.50.2，与已装版本一致）。
- Android SDK 组件安装中（`platform-tools` / `platforms;android-36` / `build-tools;35.0.0`）；
  **已知风险**：Google 的 build-tools 里 `aapt2` 只有 x86_64 版，arm64 上 AGP 8.x 的资源编译可能直接失败；
  Debian 只提供 `aapt`（v1）与 `android-libaapt`，没有 aapt2。装完以 `file build-tools/*/aapt2` 定论。

## 6. 复核命令（一条一段）

```sh
ssh root@192.168.7.1 '. /etc/profile.d/elden-dev.sh; flutter --version | head -3; dart --version; node -v; pi --version; pi-hub --version | head -1; java -version 2>&1|head -1'
ssh root@192.168.7.1 'pi-hub status --doctor'
ssh root@192.168.7.1 'curl -s -o /dev/null -w "%{http_code}\n" http://127.0.0.1:6768/v1/health'
ssh root@192.168.7.1 'K=$(cat /etc/pi-ustc.key); curl -s https://api.llm.ustc.edu.cn/key/info -H "Authorization: Bearer $K" | python3 -c "import sys,json;i=json.load(sys.stdin)[\"info\"];print(i[\"spend\"],i[\"budget_reset_at\"],i[\"budget_limits_usage\"])"'
```
