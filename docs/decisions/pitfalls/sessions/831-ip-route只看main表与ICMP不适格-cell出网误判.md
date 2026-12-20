# #831 「cell 没有默认路由 / 出网 100% 丢包」是判据错：`ip route` 只看 main 表 + ICMP 不适格

**日期**：2026-12-03（T102 立项当天，父代理 + lane 交叉复核）
**类别**：判据可信度 / 容器网络取证

## 事实

`archive/20261219-reports-old/android-no-aosp-executable-route-20261203.md` 与父代理复核都按下面两条下了「droidloom cell 出网是坏的」的结论：

```sh
adb -s 10.177.0.2:5555 shell ip route
#  10.177.0.0/30 dev wlan0 proto kernel scope link src 10.177.0.2      ← 看着「只有 /30、没有 default」
adb -s 10.177.0.2:5555 shell ping -c1 -W2 223.5.5.5
#  1 packets transmitted, 0 received, 100% packet loss
```

实际 cell **出网是通的**：

```sh
adb -s 10.177.0.2:5555 shell ip route show table wlan0
#  default via 10.177.0.1 dev wlan0 proto static        ← 默认路由在这里
adb -s 10.177.0.2:5555 shell "toybox nc -w5 202.38.64.18 53 </dev/null"; echo $?   # 0
adb -s 10.177.0.2:5555 shell "toybox nc -w5 wifi.vivo.com.cn 80 </dev/null"; echo $? # 0
```

## 为什么

- **Android 的路由在 per-network 表**（`table wlan0` / `table rmnet*`），`ip route` 默认只读 **main 表**；
   `ip rule` 里 `from all lookup wlan0` 才是真实选路。⇒ 判「有没有默认路由」必须两表都读。
- **ICMP 不适格**：本网（校园）封校外 ICMP，`ping 223.5.5.5` 在**宿主侧**同一时刻也可能 100% loss
   （lane 与父代理复跑结论相反）⇒ 用它当网关/出网判据会**时红时绿**，不是证据。
- 本机更隐蔽的一层：cell 的 DNS 列表里就写着校内 resolver `202.38.64.18`，所以「域名能解析」也可能是**侥幸可用**，
   不能当「网络配置对」的证据。

## 判据口径（容器/网络类结论的必备三件）

- 路由：`ip route` **+** `ip route show table <net>`（必要时 `ip rule`）；
- 出网：至少一个 **TCP 探针**（`nc -w5 <校内IP> 53` / `<IP>:443`，后者不依赖 DNS）+ 一个「域名 + 端口」探针；
- 对照：同一探针在**宿主侧**跑一次，宿主也红 ⇒ 先怀疑网络/探针，不怀疑容器。

## 相关

- 11-26 的修复（`archive/20261219-reports-old/droidloom-cell-network-20261126.md` §8）本身是对的，但它的**判据**里也混了 ping；
  重 boot 后仍要验的是「`table wlan0` 的 default + TCP 探针」是否还在（`T102`）。
- 与 **#827**（`grim` 0 字节 = `DSI-1 Enabled: no`）、**#830**（截图看不出 DSI 打包错）同族：**判据读数本身要先证合格**。
