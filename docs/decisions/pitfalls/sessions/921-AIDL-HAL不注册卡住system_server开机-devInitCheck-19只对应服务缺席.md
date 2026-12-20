# #921 AIDL HAL 不注册会卡住 system_server 开机；`devInitCheck :-19` 只对应服务缺席

**现象（2026-12-13 r94，G2 传感器探针的 N1 阴性对照，上机两次对照）**

- **第一次（不注册）**：HAL 在 `main()` 里先连宿主桩，拿不到列表就 `return 1` ⇒ 服务始终不 `addService`。
  结果 cell **永远 booting**：`init: process with updatable components 'vendor.sensors-droidloom' exited 4 times before boot completed`、
  `zygote ... exited 4 times`、logcat 里 `libbinder.ServiceManagerCppClient: Waited one second for android.hardware.sensors.ISensors/default` 循环，
  `droidloomctl status` 报 `Android boot phase: waiting for Android to complete boot`，`10.177.0.2:5555` **No route to host**（cell 网络没配起来）。
- **第二次（先注册、`initialize()` 里拉不到就返回 EX_ILLEGAL_ARGUMENT）**：boot 正常完成、`No Sensors on the device`、0 事件、
  **`devInitCheck : 0`**（不是 T131 写的 `-19`）。

**根因（android17-release 源码，已核）**

- `frameworks/native/services/sensorservice/AidlSensorHalWrapper.cpp:142`：`mSensors->initialize(...)` 的返回值**被丢弃**（没有 SDK 侧的失败分支）。
- 同一文件 `connect()`：`AServiceManager_waitForService(name)`——**无超时**；`mSensors == nullptr` 才 `LOG_ALWAYS_FATAL`。
  ⇒ 只要 VINTF/rc 里声明了这个 HAL 而它不注册，`waitForService` 就挡住 system_server 的开机路径。
- `devInitCheck = -19`（`NO_INIT`）只对应 `mHalWrapper == nullptr`（服务不存在）这一条分支 ⇒ **“停后端 ⇒ HAL 不注册 ⇒ 回 -19”这个判据形状在当前 framework 上自相矛盾**：
  要 -19 就得让服务不存在 ⇒ 卡开机；要让开机正常就得注册 ⇒ `initialize` 的失败被忽略 ⇒ 只能得到“空列表 + 0”。

**判据该怎么写（本轮定的新口径，已回写 `TASKS/next/T131.md`）**

- N1 绿 = 停后端 + 重启 cell 后：`dumpsys sensorservice | head -3` 显示 `No Sensors on the device` / `Total 0 h/w sensors`、
  `Recent Sensor events` 不增长、**宿主侧推送计数不增**；`devInitCheck` 保持 0 **不算红**。
- 若确实需要“服务不存在”这一档：先确认用的是 `AServiceManager_isDeclared` 为假的**未声明**形态（基线就是这样，`-19` 正常出现），
  不要用“声明了但故意不注册”的方式制造。

**通用教训**：凡 AIDL HAL 探针，**先注册再在 initialize() 里做可用性判定**；判据里凡出现“某 HAL 必须缺席”的读数，先查框架侧是不是
`waitForService`（无超时）路径，再决定用“缺席”还是“空/报错”。

**指针**：`reports/sensors-r94-20261213.md` §5.3 · `patches-userland/droidloom-sensors-hal-20261213/src/hoststub_main.cpp`（第 98–106 行的注释即此结论）·
`TASKS/next/T131.md` 的 N1 行 · 同族 `#920`（同轮部署口径）
