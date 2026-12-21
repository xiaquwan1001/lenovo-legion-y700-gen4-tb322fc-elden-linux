# G4-a 出件：`cursor-capture`（带光标截屏，替代 grim）

> lane G4 / `reports/todo-sweep-20261212.md` §1 G4-a（T127 缺件）。主机侧出件，**未上机**：
> 真合成器（phoc）的那一条断言没有任何执行证据，本文件不写「已完成功能」，只写「出件 + 门读数」。

## 0 结论

| 件 | 结果 | 判据（可复算命令） |
|---|---|---|
| `tools/cursor-capture.c`（1103 行）+ `scripts/build-cursor-capture.sh` | ✅ 出件，host x86-64 编过并自检 | `bash scripts/build-cursor-capture.sh` ⇒ `selftest: PASS (25 passed, 0 failed)` |
| `--selftest`（W2 的 gate） | ✅ 25 项 **全 PASS**，含负例「无 PAINT_CURSORS ⇒ 显式报错且不落图」 | `./tools/cursor-capture --selftest; echo rc=$?` ⇒ `rc=0` |
| aarch64 交叉件 | ✅ 编过（**未上机**） | `bash scripts/build-cursor-capture.sh --cross` ⇒ `out/tools-r79/cursor-capture`，sha256 `45f92872f6d0c3421d7f4beedd4e8ed8aa3472a05f0aa6e3cb21f877f29ccf61` |
| grim 对照（同一帧 cursor 区域） | ⚠ **未上机**（无设备窗）；主机侧两侧都不可用，读数见 §3 | — |

## 1 实现要点（为什么不是「grim 加个开关」）

- 协议 = `ext_image_copy_capture_v1` + `ext_image_capture_source_v1`（wayland-protocols
  `staging/`，本机 1.47 在机；phoc 侧 = wlroots 0.20.2 的 `wlr_ext_image_copy_capture_*`），
  `create_session(..., PAINT_CURSORS)` 让合成器把光标**合成进抓帧**（`reports/input-sim-feasibility-r77-20261211.md` §3.3）。
- **硬规则 = 不静默出无光标图**（本件的立项理由就是 grim 拍不到光标；出个无光标图等于把判据退回原状）：
  - 默认请求 `PAINT_CURSORS`，只有显式 `--no-cursors` 才发空 option mask；
  - 合成器报 `invalid_option`（拒绝该 option）或根本没有本协议 ⇒ 非零退出 + 不落盘；
  - 约束不可满足（零尺寸源、无可读 shm format、无 done 事件）同样硬报错。
- 输出 = PNG（zlib，RGBA，filter 0）或 PAM/P7（无依赖，`--selftest` 用它逐像素核对）；
  `--format` 可显式指定，`.pam` 后缀自动切 PAM。
- `transform` = `(transpose, flip_x, flip_y)` 单一拼写，`--selftest` 验群性质
  （8 种 `wl_output_transform` 每种都能被其中一种还原）而不是抄一张反向表。
- 退出码：`2` 用法 / `3` 连不上 display / `4` 缺协议 / `5` PAINT_CURSORS 被拒 /
  `6` 约束不可用 / `7` 抓帧失败 / `8` 写盘失败。

## 2 `--selftest` 读数（25/25）

`--selftest` 不连合成器：每个 stub 只替换「合成器的一个回答」，被测函数与生产路径同一份。

必需负例（W2 要求）：`negative: missing PAINT_CURSORS fails loudly (rc=5, names the option)`、
`negative: no image file is written when cursors cannot be painted`、
`negative: compositor invalid_option => rc=5, names PAINT_CURSORS`。

其余：option 决策 2 项、约束 4 项、transform 4 项、PNG 5 项（写/签名/IHDR/IDAT inflate 逐字节
回读）、PAM 5 项（含 2×1「光标块」像素保真）、用法 2 项。

**未覆盖（显式写在这里，不用「人工看一眼」冒充）**：合成器是否真的把光标画进了帧
（`PAINT_CURSORS` 的投递面）+ `transform` 语义是否与 phoc 的 DSI 输出（`Transform 270`）一致
+ 设备侧 `wl_shm` 格式/尺寸实际读数 ⇒ 全部 **未上机**。`--selftest` 结尾自带这行提示。

## 3 主机侧真跑（不是设备，仅证明「缺协议时大声失败」）

```
$ ./tools/cursor-capture -o /tmp/cc-g4a.png ; echo rc=$?
cursor-capture: compositor lacks: ext_image_copy_capture_manager_v1 ext_output_image_capture_source_manager_v1
(ext-image-copy-capture is wlroots/phoc; mutter/GNOME does not implement it) — use grim for cursor-less frames
rc=4                       # 无图落盘（ls: No such file）
$ grim /tmp/grim-g4a.png ; echo rc=$?
compositor doesn't support wlr-screencopy-unstable-v1
rc=1                       # 本机 = mutter/GNOME ⇒ grim 也不可用
```

⇒ 主机 compat 面**两侧都不可用**（mutter 既无 wlr-screencopy 也无 ext-image-copy-capture），
`grim` 对照必须在平板（phoc）上做 ⇒ **未上机**。

## 4 上机清单（下一设备窗，只读+一次载件）

1. 装件（只放 `/usr/local/bin`，`#654` 纪律）：`scripts/device-ctl put out/tools-r79/cursor-capture /usr/local/bin/cursor-capture --mode 755`。
2. 真光标对照：`wlrctl pointer move X Y` 后
   `su - xuqianhui1001 -c 'XDG_RUNTIME_DIR=/run/user/1001 cursor-capture -o /tmp/c1.png'`
   与 `grim /tmp/g0.png` 同帧比较 ⇒ 期望 `c1` 在光标位置有非背景块、`g0` 没有。
3. `transform` 语义：设备 `wlr-randr` 报 `Transform 270` ⇒ 比较 `c1.png` 的宽高与 `grim` 输出
   （二者应同为屏幕方向的 3040×1902）；不一致则本件的 `(transpose,flip)` 表要按 phoc 口径调。
4. 负例复证（设备也能跑）：在 phoc 上强行 `--no-cursors` 抓一帧 ⇒ 光标块应消失（说明差异可归因于 option）。

## 5 边界

- **未改** `scripts/ux-capture.sh`（r78 已换指针源，本 lane 不碰）。
- **未写** `versions/local-bins.tsv`（上机装件后再由父会话登记）。
- 协议 xml 不在仓内：构建脚本从**在机** wayland-protocols 取（`WP_DATADIR` 可覆盖），
  生成码落 `out/gen/cursor-capture/`（可再生，不入库）。
- `ext-image-capture-source-v1.xml` 引用了 `ext_foreign_toplevel_handle_v1_interface` ⇒
  构建脚本额外生成 `ext-foreign-toplevel-list-v1`（只为解符号，不用其接口）。
