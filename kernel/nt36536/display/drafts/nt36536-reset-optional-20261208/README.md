# nt36536 reset-gpios 可选化（lane H，第六十一轮）

一枚补丁，打在 **pristine `v7.3.6-base`** 的 `drivers/input/touchscreen/novatek-nvt-ts.c` 上：
`devm_gpiod_get(dev, "reset", …)` → `devm_gpiod_get_optional(dev, "reset", …)`。

- 补丁：`0001-Input-novatek-nvt-ts-Make-the-reset-GPIO-optional.patch`（1 文件 1 行）
- base：`v7.3.6-base` = `41f5cbb1b`（USTC mirror 的 linux-7.3.6）
- 查看：`reports/t86-reset-optional-r61-20261208.md`

## 为什么是「驱动 optional」而不是「改 DT」

1. **binding 本来就写可选**（`Documentation/devicetree/bindings/input/touchscreen/novatek,nvt-ts.yaml`）：
   `required:` 只有 `compatible/reg/interrupts`，`reset-gpios`/`vcc-supply`/`iovcc-supply` 都在
   `properties` 里但**不在** `required`。驱动强制取 `reset` 是**实现落后于文档**，不是给坏 DT 让路。
2. **这块板子没有可写的东西**（T86 取证，`archive/20261219-reports-old/t86-nt36536-reset-power-forensics-20261202.md`
   + `archive/20261219-reports-old/t86-nt36536-v3-20261203.md`）：live 基底 DT 与厂商 `dtbo_a` entry 51 的触屏节点属性全集里
   **没有** `reset-gpios`、**零** `vcc`/`iovcc` 引用；厂商 `nvt_36xxx.ko` 无 `gpio_set_value`/`regulator_*`
   符号。复位是带内寄存器复位（`0x7fff80←0x5a`、`0x1fb43e←0x69`）+ `drm_panel_follower` + `pinctrl_pm_select_*`。
   ⇒ 改 DT 那一侧（选项 A）**连一个合法 phandle 都编不出来**。
3. 同类先例：`goodix_berlin_core.c`、`edt-ft5x06.c` 都是 `devm_gpiod_get_optional("reset", …)`。

## 上游可接受性

- 语义最小：只是把「必须存在」改成「存在就用」；有 `reset-gpios` 的板子行为不变。
- 不需要额外的 `if (data->reset_gpio)` 守卫：gpiolib 的 `validate_desc()` 对 NULL 描述符直接返回 0
  （`drivers/gpio/gpiolib.c:380-384`，"If the desc is NULL it is an optional GPIO and calls should just bail out"），
  所以 `gpiod_set_value_cansleep(NULL, v)` 是显式的空操作。
- 供电（`vcc`/`iovcc`）**不动**：`devm_regulator_bulk_get()` 缺 supply 时拿 dummy regulator
  （真机日志实测 `supply vcc not found, using dummy regulator`），本来就不阻塞 probe；再改会引入新漂移。
- 与系列的关系：`patches/upstream/nt36536-ts-20261201-v5-20261202/0002` 在拆 core 时做过同一处改动
  （`+devm_gpiod_get_optional()`）。本枚是**同一语义的独立可投单元**，针对仍在树里的 i2c core
  （唯一 in-tree 用户省略 `reset-gpios` 时它一样 probe 不起），不依赖那个 7 枚系列是否被接受。

## 回滚

单行改动，反向 `git apply -R` 或用原行 `devm_gpiod_get(dev, "reset", GPIOD_OUT_LOW)` 覆盖即可；
不涉及 binding、DT、Kconfig、模块名，回滚后与 `v7.3.6-base` 逐字节一致。

## 门（读数见报告 §4）

| 门 | 命令 | 结果 |
|---|---|---|
| 风格 | `python3 scripts/msg-style-check.py patches/upstream/nt36536-reset-optional-20261208/` | `VERDICT: GREEN`，rc=0 |
| 落树 | `git am` @ `/tmp/t86-r61-am`（`v7.3.6-base`） | rc=0，`1 file changed, 1 insertion(+), 1 deletion(-)` |
| 编译 | `make ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- W=1 KCFLAGS=-Werror drivers/input/touchscreen/novatek-nvt-ts.o` | rc=0，`warning:` 0 条 |
| 上机 | 系列 SPI core 同语义 A/B（forced ⇒ `-2`；optional ⇒ probe 成功 + input 节点） | 见报告 §5 |

## 不投递

本轮**不外发、不 `git commit` 主仓、不 push**；也没有改仓内 DT。
