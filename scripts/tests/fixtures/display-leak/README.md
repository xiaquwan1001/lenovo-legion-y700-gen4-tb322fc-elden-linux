# display-leak 夹具（check-doctor §45 / `scripts/doctor/45-user-display-leak.py`）

一对**夹具脚本**，用来证明 §45 的 B 层（静态扫描）真的有判别力：同一条 ATL 命令，
一份裸跑（必须判**红**）、一份套 `vscreen`（必须判**绿**）。口径来自 PITFALLS #833
（子代理侦察探针裸跑 `android-translation-layer`，继承 `WAYLAND_DISPLAY=wayland-0` / `DISPLAY=:0`
⇒ 窗口弹到用户 `:0` 桌面并抢焦点）。

| 文件 | 期望判决 | 它在测什么 |
|---|---|---|
| `fixture-bare.sh` | **红**（B2 裸跑建窗命令） | `$VAR/bin/android-translation-layer` 这条命令位形状 + 同行 ±3 行无隔离手段 |
| `fixture-wrapped.sh` | **绿**（B3 已隔离） | `vscreen exec <profile> -- env -u WAYLAND_DISPLAY -u DISPLAY …` 这条正确形状 |

## 怎么用

```sh
scripts/doctor/45-user-display-leak.py --selftest      # 反作弊自己造同形状的临时样本（红/绿两态都实测）
scripts/doctor/45-user-display-leak.py --static        # 真扫描：本目录在允许清单里，不会被当成现场
```

**这两份夹具不会被真扫描判定**：`scripts/tests/fixtures/display-leak/` 在 §45 的 `ALLOW`
允许清单里（理由 = 夹具里的裸跑命令是**造出来的反例**，只该被 `--selftest` 读到；
把它当现场 = 每次 doctor 都自己红，门会被关掉）。反过来说，把裸跑形状从这份夹具里删掉，
`--selftest` 的「③裸跑必红」仍会红（自检用 `/tmp` 临时样本，不依赖本目录）⇒ 本目录的作用是
**给复核方一份能直接 `cat` 的正/反例**，不是自检的唯一语料。

## 别在这里加东西

- 别加第三份「变体夹具」来放宽判据（新增形态请改 `45-user-display-leak.py` 的常量 + 自检断言，
  两处一起改，口径只有一份）。
- 别在本目录里写"真会跑的"建窗脚本：这里的 `.sh` 只是文本，**不要执行**。
