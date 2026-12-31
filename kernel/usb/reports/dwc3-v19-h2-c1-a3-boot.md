# H2-C1 A3.1：区分三类启动参数，固定模块清单来源

**3/3 份本地镜像分类与 4/4 组主机单测通过，A2 清单 7/7、模块包内容 1516/1516 复核通过；本批真机 0 轮，未部署。** [旧回放](artifacts/dwc3-v19-h2-c1-a2-20261231/replay-cmdline.txt)把所有非原版都打印成 `ignore-serial`，但 [A2 实测参数](artifacts/dwc3-v19-h2-c1-a2-20261231/nosplash1/ram-cmdline.txt)和 `2559695e…` 镜像均是 `nosplash`。这是旧标签与事实不符，不是新跑了一轮 F1。保留历史文件不改。

[检查器](../scripts/hs-mux-h2-a1-check.py)保留原始 v2 镜像哈希、参数窗外全等及窗口内精确字节检查。默认可回放原版或单加 `plymouth.ignore-serial-consoles`；`nosplash` 需显式选择。显式指定的参数必须实际存在；实测参数只容许平台元数据追加，拒绝额外的 console、启动动画开关和未知实验项。[编排器](../scripts/hs-mux-h2-lab.sh)对 C1 的 `H2_PACK` 只按完整内容选择仓内可信清单，校验使用仓内原件，不允许替换任一摘要；B 不接受外部清单替换。

[原始](artifacts/dwc3-v19-h2-c1-20261229/pack.txt)与 [A2](artifacts/dwc3-v19-h2-c1-a2-20261231/pack.txt) 的基础 boot、kernel、ramdisk、DTB 均同哈希，`modules-h2.tar.gz`（154709d2… / afb9bffb…）及 `h2.sha256`（78eb82c1… / e372dbae…）不同。A2 包内逐项流式核验 1513 个 `.ko` 和 3 个索引，均与 A2 清单一致；[A1](artifacts/dwc3-v19-h2-c1-a1-causal-20261230/a1-f1-pulse1/reuse.txt)及 [A2](artifacts/dwc3-v19-h2-c1-a2-20261231/nosplash1/reuse.txt)也各有同 UTS 的 1516 项设备复核。原包与原逐项清单不在当前构建目录，不能断言两包逐文件相同或只是压缩方式变化；清单不能交叉拼用。

## 复跑（仓根，均不启动设备编排）

```sh
set -e
unset H2_PACK H2_CMD_TOKEN
s=kernel/usb/scripts
python3 "$s/hs-mux-h2-a3-boot-test.py"
python3 "$s/hs-mux-h2-c1-test.py"
bash "$s/hs-mux-h2-live-test.sh"
bash -n "$s/hs-mux-h2-lab.sh"
(cd "$s" && shellcheck -x hs-mux-h2-lab.sh hs-mux-h2-manual-readback.sh)

# 以下需要本地 A2 与 ignore-serial 镜像，不随仓库分发。
c=$s/hs-mux-h2-a1-check.py
b=device/out/dwc3-h2-c1-a2
a=kernel/usb/reports/artifacts/dwc3-v19-h2-c1-a2-20261231
p=$(H2_PACK=$b/pack.txt python3 "$c" --c1-pack)
(cd "$b" && sha256sum -c "$p")
python3 "$c" --ram-image "$b/boot-h2.img" "$b/boot-h2.img"
python3 "$c" --ram-image "$b/boot-h2.img" device/out/h2-c1-rebuild/boot-h2-ignore.img
H2_CMD_TOKEN=nosplash python3 "$c" --ram-image "$b/boot-h2.img" "$b/boot-h2-nosplash.img" "$a/nosplash1/ram-cmdline.txt"
```

三行应依次为 `original 23cbf666…`、`ignore-serial adb16780…`、`nosplash 2559695e…`。另有 C1 10/10、live-test、语法与 ShellCheck 通过。上述回放不改变 [F0/F1 因果判据](dwc3-v19-h2-c1-a1-causal-plan-20261230.md#4-判据)。
