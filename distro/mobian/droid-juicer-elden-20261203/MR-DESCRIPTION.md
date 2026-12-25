### Add firmware extraction config for Lenovo Legion Y700 (2025) / `lenovo,elden`

Device: Lenovo Legion Y700 Gen 4 (TB322FC), SoC SM8750, DT compatible `lenovo,elden`.
The device ships Android with a dynamic-partition `super`
(`/dev/disk/by-partlabel/super`), so the config sets `dynpart = "super"`.

`configs/lenovo,elden.toml` extracts 16 non-redistributable firmware files from the
`vendor` logical partition:

* `ath12k/PEACH/hw2.0/` — 8 files (upstream ath12k has no `PEACH` directory)
* `qca/` — `brhbtfw20.tlv`, `brhbtnv20.bin`, `brhperifw20.tlv`, `brhperinv20.bin`,
  `tmel_peach_20.elf`
* `awinic/y700-gen4-speakers.bin`
* `qcom/vpu/vpu35_p4.mbn`
* `novatek_ts_csot_3k_fw.bin` (top level)

Source paths are `/vendor/firmware/<origin>/<name>` as recorded from the stock Android
installation of this device.

Note on testing: the extraction **mechanism** was verified on this unit (read-only loop
mount exposed as `/dev/disk/by-partlabel/vendor`, one file copied and its SHA-256 matched),
but a full 16/16 end-to-end run could not be reproduced here because the `vendor`
partition of this unit no longer contains 15 of the 16 files (it was rebuilt when the
Android installation was stripped for the Linux port). The `origin`/`destination` pairs
above follow the on-device layout recorded before that rebuild. Reviewers with a stock
unit are asked to confirm the full list; `RUST_LOG=debug` shows per-file skips.
