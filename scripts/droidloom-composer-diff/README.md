# droidloom composer 指令流差分工具（第三十一轮 lane A 固化）

判据与结论：`reports/droidloom-composer-instruction-diff-r31-20261206.md`。

**这些脚本在 `out/droidloom-composer-abi-20261206/` 下就地运行**（两件 `.so` 是 `out/` 里未跟踪的现场取证件）：

```sh
EVID=out/droidloom-composer-abi-20261206
mkdir -p $EVID/fdiff && cp scripts/droidloom-composer-diff/*.sh $EVID/fdiff/
cd $EVID && ./fdiff/run.sh      # 全符号面 + 调用集合 + 三个重点函数，约 5 s
```

依赖：`aarch64-linux-gnu-{nm,objdump,readelf}`、python3。归一化口径（去地址/字节，保留全部立即数，分支压成符号名）见 `extract2.sh` 头注。
