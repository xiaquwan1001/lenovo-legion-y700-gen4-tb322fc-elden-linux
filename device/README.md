# device/ — 设备、刷写、设备侧脚本与证据

- `docs/`：设备口径与手册 —— `docs/DEVICE/`（设备/分区/槽位）、`docs/RESOURCES/`、`docs/RUNBOOK-BRINGUP/`（解锁到起桌面）、`docs/UPSTREAM-WATCH/`（上游跟进清单与退役棘轮）。
- `scripts/`：设备控制/刷写/构建/取证脚本（`device-ctl`、`device-job.sh`、`device-lock.sh`、`slot-switch.sh`、`linux-gpt-apply.sh`、`env-build.sh`、`build-boot.sh`、`qemu-full-chain-smoke.sh`、`device-regression.sh`…）。
- `pitfalls/`：踩坑条目（`sessions/`）；查询 `device/scripts/pitfall query`，索引 `git log -3 -- device/pitfalls/PITFALLS-INDEX.md`。
- `reports/`：设备侧专题报告与 `trials/` 上机记录；`archive/` 归档。
- `patches/` `drafts/`：用户态补丁与备料。
- `versions/`：设备/固件/布局/out 台账（tsv）。
- `rootfs/` `initramfs/` `packaging/` `restore-259/` `bootslot-b/` `env-pass/` `assets/` `reference/`：根镜像构建、打包、槽位与资产。
- `out/` `backup/` `wt/` `logs/` `runs/`：本地产物/备份/工作树/日志（**不入库**，见 `.gitignore`）。
