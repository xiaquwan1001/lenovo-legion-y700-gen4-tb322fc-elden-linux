# droidloom「旋转后合成空间不跟随」补丁（2026-11-30，叶级执行回执）

> 任务：给 0.1.0-54 的 `denial.rs` 打「合成空间跟随最新 configure」补丁，
> 编 aarch64 件、上机 A/B。**上机未做**（见 §2 决策），结论行：
> **补丁就位、抽取单测全绿、上机验证待 Soong 环境**（不许写「已修复」）。

## 0. 结论

| 项 | 状态 |
|---|---|
| 补丁（denial.rs，1 文件 +23/−6） | **PASS**，落 `patches/local/droidloom-local-20261130/` |
| 单测（抽取式 scratch crate） | **PASS**：3 passed, 0 failed（含新正例 + 阴性用例） |
| `cargo test -p droidloom-composer-aidl` | **不可行**：该 crate 是 Soong-only（`Android.bp:597`，无 Cargo.toml，依赖 AIDL 生成 crate + libbinder_rs + libEGL），workspace 无此成员 |
| aarch64 件 + 上机 A/B | **未做**（父代理裁决 b)：本机无 Soong 树，D24 已裁 AOSP 重编出列；接受「补丁+单测+未上机」边界） |
| R3（`transform_changed` / window-policy）评估 | 见 §4（只评估，未改） |

## 1. 补丁内容

`graphics/droidloom-composer-aidl/src/denial.rs`：

1. `pin_android_display_extent()`：`extent.get_or_insert((w,h))` →
   `*extent = Some((w,h))`（0 尺寸校验原样保留）⇒ 合成除数跟随最近一次
   configure，与 `service.rs:962-982`（`getDisplayAttribute` = latest_configure）
   和 `:697-720`（每次 configure 变化 `refresh()` 重发 hotplug）对齐。
2. 字段注释 :1135-1139 反转为「跟随最新 configure」语义。
3. 单测 :1206 `…remains_the_hotplug_size`（编码错误假设）反转为
   `…follows_the_latest_configure`（480x800 → 1264x2684 断言取后者）；
   新增阴性用例 `…survives_size_jitter_and_serial_regression`：
   3040x1904 → 1904x3040 → 3040x1904 → 634x634 → 1902x1902 全部 Ok、
   extent = 最后一次（序列回退/抖动不炸、不误报）。

产物：
- `patches/local/droidloom-local-20261130/0001-composer-follow-latest-configure.patch`
  （sha256 `a29b71b5f618cefbdf6694b47899bff4f4a5603ded616ea870c403f90141b752`）
- `patches/local/droidloom-local-20261130/mr-draft-0001-composer-follow-latest-configure.patch`
  （format-patch 体例：`composer: …` + `Fixes: #79` + `Signed-off-by` + `Assisted-by: AI`，
  sha256 `0f32d3fce4ae754baa5b4290410c066880835b8252e544544f6e8c77df73f17e`，**未发送**）
- `patches/local/droidloom-local-20261130/README.md`（改了什么/为什么/退役条件/回滚）

未顺手改：`gles.rs` 归一化、协议字段、`main.rs` `transform_changed`、`packaging/`。

## 2. 单测与构建（如实口径）

- scratch harness `/tmp/dl54-pin-test`：从补丁后 `denial.rs` **逐字 sed 抽取**
  `fn pin_android_display_extent`（16 行）+ `#[cfg(test)] mod tests`，仅 std，
  `DenialSinkError` 用同形 stub（`Graphics(String)`）。
  - 一致性：抽取片段 sha256 = 源文件对应片段 sha256 = `3eb2aec3dc4b3e35f7bbdf7a3e3496bb06445f03a6651b44928f0e679d6644e7`。
  - `cargo test`：**3 passed; 0 failed; 0 ignored**（follows_the_latest_configure、
    survives_size_jitter_and_serial_regression、rejects_empty_configures）。
- **此 harness 不是 `cargo test -p droidloom-composer-aidl` 的等价物**：
  它只覆盖被改的纯函数与测试模块，不覆盖 crate 其余部分（binder/AIDL/EGL 面）。
- `build-slot`/`mem-slot`：未取用（无 aarch64 编译发生，无需 drop）。
- 构建途径排除项：全盘无 `android_hardware_graphics_composer3*` 生成物、无
  AOSP/Soong 树、无 `aidl` 工具链；`tools/droidloom-soong-core-smoke` 是冒烟
  测试不是 Soong。D24（TASKS/dim/D24.md）已裁决 AOSP/Android 镜像重编出列。

## 3. 未上机验证（显式声明）

- 设备现役件未替换、未备份目录、未 restart cell —— 本 lane 全程未做任何设备写。
- A/B 判据（拉伸消失 + 阴性对照复现拉伸）**留待 Soong 构建环境产出 aarch64 件后执行**，
  流程照 `archive/20261219-reports-old/droidloom-rotation-20261130.md` §4.2（横屏起 App → grim →
  `wlr-randr --transform normal` → 等 3 s → grim；`dumpsys window displays` 第 3 行 +
  `journalctl … grep "composition targets"` 两组读数；阴性对照换回备份件须复现拉伸）。

## 4. R3 / R2 评估（只评估，未改）

- `main.rs:2497 transform_changed()` 空实现 + `:685-720 update_task_refresh`
  仅 refresh 变化才重发 ⇒ 旋转后已开窗口不重配（R2，表 B 实测无新 configure）。
  本补丁**不修**这个：旋转后旧窗口仍停在旧方向尺寸（但不再被错误除数拉伸整屏）。
- R3：`window-policy-v1.json` = `windowed 1904x3040` + desktop 会话不走
  `fit_output` ⇒ 横屏下新开 App 被钳成方块。**未改设备配置**（按边界）。
  `droidloomctl window-mode fit-output` 属用户配置写，对「已开窗口」与
  「合成空间」两现象均无效，只影响之后新开窗口的钳制尺寸；未实测确认。

## 5. 用户侧 workaround（明文，来自上一 lane 实测）

旋转后画面比例不对时（只修「合成空间」那条，≈40 s，中断前台 App）：

```sh
sudo -u xuqianhui1001 XDG_RUNTIME_DIR=/run/user/1001 systemctl --user restart droidloom.service
```

**不要**用 `droidloomctl restart`（pkexec exit 127，实测见 rotation 报告 §2 表 D）。
重开 App 修 R2 的该窗口；`fit-output` 只影响 R3 的新窗口尺寸。

## 6. 回滚命令

```sh
cd ~/y700-elden/build/droidloom-54-src
git checkout -- graphics/droidloom-composer-aidl/src/denial.rs
rm -rf ~/y700-elden/patches/local/droidloom-local-20261130/
```

设备侧：本 lane 无设备写，无需回滚。

## 7. 现场核对

- `build/droidloom-54-src` git status：本 lane 仅新增 `denial.rs` 的修改
  （` M graphics/droidloom-composer-aidl/src/denial.rs`）；同树其余 6 个
  modified 文件 + 1 个 .orig 为 54 rebuild 期遗留（非本 lane 产生，未动）。
- 未提交 git、未发上游、未调 grow_loop。
- `df -h`：无设备写，不适用。
