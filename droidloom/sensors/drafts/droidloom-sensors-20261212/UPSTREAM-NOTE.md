# 待投草稿 —— droidloom 新 issue：cell 内没有传感器通道（sensors HAL / broker 端点 / supervisor 白名单）

> 状态：**已投（2026-12-12T10:40:32Z）→ droidloom issue #121** https://github.com/denialwm/droidloom/issues/121 （台账 `SENT.md`，回读仅差尾部空行）。以下正文即所投版本。发前只需核：① `gh search issues -R denialwm/droidloom 'sensor'` 仍为 0 结果（本轮实测 0）；
> ② 正文不含机型名 / 不含本机私有路径；③ AI 披露行在位。
> 口径：`.pi/AGENT-OPS.md` §7（外发默认允许、发完立刻报备）+ 技能 `upstream-kernel-style` 的通用部分（短、只写直接相关）。
> 起点读数 = `reports/droidloom-cam-sensor-feasibility-r87-20261212.md` §1.2/§1.3/§2.2、
> `reports/droidloom-sensors-project-r89-20261212.md` §1。

---

**Title:** Sensors never reach the cell: no sensors HAL in the image, and no `sensors` endpoint in the device broker

**Body:**

I wanted accelerometer/light/proximity inside the cell and found the gap is on both sides, with the host side already working.

What the cell reports (base 0.1.0-61, `aosp_cf_arm64_only_phone`, sdk 37), `adb shell dumpsys sensorservice`:

```
No Sensors on the device
devInitCheck : -19
```

`android.frameworks.sensorservice.ISensorManager/default` is registered and `sensorservice` is running, so the framework side is up; there is no `/vendor/bin/hw/*sensors*` binary, no `*sensors*.xml` VINTF fragment, no init `.rc`, and `service list` has no `android.hardware.sensors.*`.

On the host side the data exists and needs no kernel work: `net.hadess.SensorProxy` on the system bus exposes `ClaimAccelerometer`/`ClaimLight`/`ClaimProximity` with `HasAccelerometer`, `HasAmbientLight` and `HasProximity` all true, and values arrive after a claim. There is no gyroscope on that interface.

The broker has no endpoint for it: `runtime/droidloom-devices/src/main.rs` enumerates `Haptics, Camera, Fingerprint, Credential, Location, Brightness`, and the supervisor's socket allowlist in `runtime/droidloom-supervisor/src/development.rs` has no `"sensors"` entry. `android_file_overrides` cannot help either, because targets must already exist in the mounted partition, so a HAL cannot be introduced from `cell.json` — it has to be built into the image, like the camera provider and vibrator services are.

So, two questions:

1. Is a sensors channel (a `sensors` endpoint plus an AIDL `ISensors` HAL fed by `iio-sensor-proxy`) something you would take upstream, or is it deliberately out of scope like the other dedicated brokers?
2. If it is in scope, would you prefer one PR with the broker endpoint, the protocol kinds, the socket unit, the supervisor entry and the contract text, or the endpoint first and the HAL separately?

I am happy to send the endpoint patch: it is self-contained and testable without touching the image (the endpoint just reports no sensor when the host has none).

Note: I investigated this with AI assistance; the readings above are mine and reproducible.

---

## 投递方式（确认后执行）

```sh
cd /home/xuqianhui/y700-elden
# 1) 查重（应为 0 结果）
timeout -k 20 120 gh search issues -R denialwm/droidloom 'sensor' --limit 20
# 2) 取草稿正文（本文件两条 `---` 之间；去掉 Title 行由 gh 传 --title）
timeout -k 20 120 gh issue create -R denialwm/droidloom \
  --title 'Sensors never reach the cell: no sensors HAL in the image, and no `sensors` endpoint in the device broker' \
  --body-file <(sed -n '/^---$/,/^---$/p' patches-userland/droidloom-sensors-20261212/UPSTREAM-NOTE.md | sed '1d;$d' | sed '1,2d')
# 3) 回读 MID/URL + 写 SENT.md 与本轮报告（发完立刻报备）
```
