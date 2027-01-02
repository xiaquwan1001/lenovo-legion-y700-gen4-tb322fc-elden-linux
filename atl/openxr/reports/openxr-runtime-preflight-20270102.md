# ATL S5：OpenXR 独立前缀只读核查（2027-01-02）

**0/2 新样本，未部署。** `t-20261226-164342` 只核宿主 amd64。现有默认前缀有模拟返回标记，不能用于[真 runtime 验收](../../reports/route-plan-20261220-atl.md#L152-L160)。没有下载、构建、安装、启动服务或运行 APK；无设备操作。上次 [r139 两行](../../reports/artifacts/atl-sdk-guard-r139-20261228/matrix-full-16of16.tsv#L10-L11)均为 `3-native/native_symbol`、signal=1，不能据此认定安装 runtime 就会到出窗阶段。

## 先核实际消费者

- 本次未设 `ATL_PREFIX`、`ATL_ART_OUT`、`ATL_TEST_APKS`。按[沙箱选择顺序](../../runtime/scripts/atl-sandbox.sh#L55-L65)命中 `$HOME/.local/atl-wrap-20261205`。其 `lib/x86_64-linux-gnu/libandroid.so` SHA-256 为 `c2e5a3513675699592f07f0582934e17d07bcdb3ff7cf975cf312895433fcd41`，`strings -a` 命中 4 条 [`xr: FORGED `](../patches/atl-openxr-forge-20261213/0001-libandroid-forge-openxr-results-when-runtime-missing.patch) 前缀。是静态标记，不是运行时观测。`pkgroot` 下仅有一条指向不存在的 `libopenxr_loader.so.1` 的软链；[soname 映射](../../runtime/patches/atl-gap-r86-20261212/cfg/openxr-loader-soname-r86.cfg)与在盘配置逐字相同，也不等于有 runtime。
- `ldconfig -p` 中 OpenXR 0 行，未设 `XR_RUNTIME_JSON`，用户及系统的 XDG 配置、数据目录和 `/etc/openxr/1` 下均未见 `active_runtime*.json`；PATH 无 monado-service，同名进程 0。其他软件私带的 loader 不在[夹具库路径](../../runtime/scripts/atl-sandbox.sh#L670-L675)，不计作可用运行时。独立前缀还须让[隔离环境](../../runtime/scripts/atl-sandbox.sh#L108-L145)可读库和清单，验证运行时服务、图形扩展及无头会话；不能推定解包即可用。
- [r139 对照前缀](../../reports/atl-sdk-guard-r139-20261228.md#L15-L20)、默认 ART 的 `lib64` 和默认语料目录下两枚 OXR APK 均不在对应路径。即使有 runtime，[启动前检](../../runtime/scripts/atl-sandbox.sh#L278-L284)也缺输入；不拿其他前缀顶替。

## 只读估量，不是安装方案

按本地 Ubuntu resolute 索引，排除推荐包：APT 模拟新增 5、升级 0、删除 0。五包 `Size` 合计 **1,804,190 B**，`Installed-Size` 合计 **5,194 KiB**。工作区当时可用约 192 GiB；这里只估相对当前宿主的二进制增量，不含完整自包含依赖、ATL/ART、构建、缓存、日志或设备支持。标准 apt 归档目录五包均无，附加 `--no-download` 的模拟报缺归档；未更新索引。

| 包 | 候选版本 | 安装 KiB |
|---|---|---:|
| libopenxr-loader1 | 1.1.47~ds-2build1 | 410 |
| libopenxr1-monado | 25.0.0+dfsg-2build1 | 1144 |
| monado-service | 25.0.0+dfsg-2build1 | 3473 |
| libhidapi-libusb0 | 0.15.0-2 | 64 |
| libuvc0 | 0.0.7-4 | 103 |

```sh
ldconfig -p | grep -i openxr
LC_ALL=C apt-get -s --no-install-recommends -o Dir::Cache::pkgcache= -o Dir::Cache::srcpkgcache= install libopenxr-loader1 libopenxr1-monado monado-service
LC_ALL=C apt-cache show libopenxr-loader1 libopenxr1-monado monado-service libhidapi-libusb0 libuvc0 | grep -E '^(Package|Version|Installed-Size|Size):'
df -h device/out
```

先重认两 APK、ART 和无模拟返回的可追溯前缀。新增容积、取包、构建或安装仍须专项许可；不得改系统默认。仅在上述前提齐备后按原案同 profile 核两枚各自 `5-window`、`ran_ok`、`atl_rc=0`、无空实例自旋及异常日志增长。!375 干净退出不能代签。
