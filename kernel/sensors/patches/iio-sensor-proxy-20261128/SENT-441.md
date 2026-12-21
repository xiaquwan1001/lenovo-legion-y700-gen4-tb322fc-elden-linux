# SENT — iio-sensor-proxy #441 回帖（2026-12-21）

- 目标：`https://gitlab.freedesktop.org/hadess/iio-sensor-proxy/-/issues/441`（GitLab project 5287, issue iid 441）
- 状态：**已发出**（2026-12-21T09:13:28Z）：`POST /api/v4/projects/5287/issues/441/notes` → **HTTP 201**，note id `3870789`（author `xuqianhui`）；发前 receipt 有效（ttl 09:52:26Z，draft sha256 `929bf9c7…` 与文件一致）。前次 401 = 请求头重复/工具配置问题，非 token 只读；token 实际含 `api` + `write_repository` 且能写。
- **最终判定：已重复，不再外发（2026-12-21）**：用户申请后 fork 已建（`xuqianhui/iio-sensor-proxy` project id `29553`，`projects_limit=100`），但核查已有方案后决定**不开 MR、也不再发 #441 新评论**：
  - #441 正文 h4rm00n/Duskward 补丁 = 1 文件 4 hunks / **+21/-4**，与我们的最小修法功能等价（数组前建 + Claim/Release 判空 + open 后为已有 claim 启轮询；`git apply --check` 对 master 通过）；
  - MR !415（janbrummer）= 1 文件 7 hunks / **+40/-35**，把 `setup_sensors()` 移到 D-Bus 之前，是维护者 Dylan 2026-10-18 明确偏好的方向（已 approved，12-07 有 OnePlus 6T 实测跟帖）；
  - 我们的 `v2/0002`（1 文件 3 hunks / +19/-3，叠在历史 0001 上）无独立差异；历史 0001/ALS 0002–0003/v2 0001 均属夹带其他主题，不投。
- 早期 MR 被限档案（已过时）：`projects_limit:0` 时 `POST /projects/5287/fork` 曾 HTTP 409 `Limit reached`；用户申请后已恢复（现 fork 在）。
- 草稿：`reply-441-20261221.md`（9 行 / 1178 字符）
- 门禁：`upstream-gate check --channel gitlab --kind issue --repo hadess/iio-sensor-proxy --issue 441 ...` ⇒ **rc=0 / FAIL=0 WARN=4 SKIP=0**；receipt `artifacts/20261221T1355Z-gitlab-issue-reply.json`
- 证据：`artifacts/probe-441.json`、`artifacts/dedup-441.json`（命中 #441/#437，attach:#441）、`artifacts/flood-441.json`
- 附注：研究建议只挂 #441（不污染 hexagonrpc PR #31）；hexagonrpc PR #31 的 7eeb885 真机验证回帖已单独发出（见该 PR SENT.md）。
- **原文核对（2026-12-21，用户 web 拉取）**：下方正文 = issue #441 原文（Duskward：Summary / Root cause / Fix / Verification / Patch）+ Sicelo 维护者回复（提议加 SSH key 解除 MR Limit）；已与本仓 `reply-441-20261221.md` 引用的行号（`drv-ssc-{accel,light,compass}.c` 87/117/129、71/95/105、71/98/108）逐条核对一致；原文所述缺陷类 = 启动期 delayed 数组/device 为 NULL 时 `Claim()` 重入 → 与我们在机看到的 `ssc_sensor_proximity_open_sync` 自旋/SEGV 相容（不是同一提交的逐行归因）。



SSC backend: Claim() during startup discovery crashes/hangs daemon (NULL delayed array / device)
Open Issue created 5 days ago by Duskward
Open
Issue
SSC backend: Claim() during startup discovery crashes/hangs daemon (NULL delayed array / device)
Summary

With the SSC backend (-Dssc-support=enabled), a D-Bus Claim() arriving during startup sensor discovery crashes or hangs the daemon when the claimed sensor type's driver has not been opened yet.
Root cause

name_acquired_handler() creates sensor_startup_dbus_invocations_delayed[i] and calls the (blocking) driver_open() in the SAME per-type loop. For SSC sensors driver_open() blocks in a synchronous libssc wait that pumps the GMainContext, so a Claim() for a later, not-yet-processed type can be dispatched re-entrantly mid-discovery.

In handle_generic_method_call(), driver_type_exists() is already true for that type (set by find_sensors()), but both sensor_startup_dbus_invocations_delayed[type] and DEVICE_FOR_TYPE(type) are still NULL:

    g_ptr_array_add (NULL, ...) -> assertion 'rarray' failed, invocation NOT queued.
    driver_set_polling (NULL, TRUE) -> assertion 'sensor_device' failed.

The invocation is neither queued nor answered, so the client times out (NoReply) and retries, re-entering the synchronous wait repeatedly -> the daemon spins (high CPU) or segfaults, and ignores SIGTERM.

Reproduced on Xiaomi Pad 6S Pro (sheng), Plasma Wayland: KWin claims accelerometer/light/proximity right after the bus name appears; ClaimProximity landing during compass discovery hits both assertions and hangs the daemon. Intermittent across boots (timing-dependent).
Fix

Make the existing delayed-invocation mechanism robust during startup:

    Create the delayed-invocation arrays for ALL types up front, before any blocking driver_open().
    In the Claim() path, only call driver_set_polling(TRUE) when the device is already open; otherwise queue the invocation and start polling once driver_open() completes.
    In name_acquired_handler(), after a device opens, start polling if a client already claimed it during startup, so the queued invocation gets its first reading and is answered.
    Guard driver_set_polling(FALSE) in client_release() against a NULL device.

No invocation is lost, so the client gets a reply and does not retry-storm.
Verification

Patched 3.9 built with -Dssc-support=enabled on sheng: 5 consecutive service restarts with KWin claiming during discovery all complete cleanly (responsive ~20s, 0 assertions, 0 SEGV, 0 ClaimAccelerometer NoReply).
Patch

(I tried to open an MR but my new account cannot create projects in the personal namespace on this instance — "Limit reached". Attaching the patch here instead; happy to send an MR once that is unlocked.)

--- a/src/iio-sensor-proxy.c
+++ b/src/iio-sensor-proxy.c
@@ -426,7 +426,9 @@
 	if (driver_type_exists (data, driver_type) &&
 	    g_hash_table_size (ht) == 0) {
 		SensorDevice *sensor_device = DEVICE_FOR_TYPE(driver_type);
-		driver_set_polling (sensor_device, FALSE);
+		/* The driver may still be opening during startup; nothing to stop yet. */
+		if (sensor_device != NULL)
+			driver_set_polling (sensor_device, FALSE);
 	}
 }
 
@@ -533,7 +535,11 @@
 				g_ptr_array_add (data->sensor_startup_dbus_invocations_delayed[driver_type],
 						 invocation);
 
-				driver_set_polling (sensor_device, TRUE);
+				/* The driver may still be opening (sensor_device == NULL) if this
+				 * Claim() arrived during startup discovery; polling is started
+				 * once driver_open() completes in name_acquired_handler(). */
+				if (sensor_device != NULL)
+					driver_set_polling (sensor_device, TRUE);
 			} else if (data->sensor_startup_dbus_invocations_delayed[driver_type]->len > 0 ||
 				   data->sensor_startup_dbus_event_delayed[driver_type]) {
 				/* Client added while the sensor is still starting up, add it to
@@ -762,11 +768,16 @@
 	g_signal_connect (G_OBJECT (data->client), "uevent",
 			  G_CALLBACK (sensor_changes), data);
 
+	/* Create the delayed-invocation arrays for every sensor type up front,
+	 * before any (possibly blocking) driver_open(): a Claim() may arrive while
+	 * an earlier driver is still opening, and must find a valid array even for
+	 * a type whose driver has not been opened yet. */
+	for (i = 0; i < NUM_SENSOR_TYPES; i++)
+		data->sensor_startup_dbus_invocations_delayed[i] = g_ptr_array_new ();
+
 	for (i = 0; i < NUM_SENSOR_TYPES; i++) {
 		SensorDevice *sensor_device;
 
-		data->sensor_startup_dbus_invocations_delayed[i] = g_ptr_array_new ();
-
 		if (!driver_type_exists (data, i))
 			continue;
 
@@ -779,6 +790,12 @@
 		}
 
 		DEVICE_FOR_TYPE(i) = sensor_device;
+
+		/* A client may have claimed this sensor while its driver was still
+		 * opening; that Claim() was delayed without starting polling. Start
+		 * polling now so the delayed invocation receives its first reading. */
+		if (g_hash_table_size (data->clients[i]) > 0)
+			driver_set_polling (sensor_device, TRUE);
 	}
 
 	if (!any_sensors_left (data))

Attributes
Assignee
None
Labels
None
Milestone
None
Dates

Start: None

Due: None
Time tracking
No estimate or time spent
2 Participants
Sicelo
Duskward
Activity

        Sicelo
        Sicelo
        @sicelo 5 days ago
        Maintainer

        Nice. There are quite a few solutions already proposed for this known issue.

        Forgot how to get around the MR limitation but I vaguely recall that adding an SSH key lifts it immediately. Perhaps give that a go.
