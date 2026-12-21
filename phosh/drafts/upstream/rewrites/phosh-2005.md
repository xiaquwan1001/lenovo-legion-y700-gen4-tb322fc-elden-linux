`zwlr_output_power_v1` allows one power object per output, so phosh's request
is refused with `failed` when another client holds it for the panel.

`wlr_output_power_handle_failed()` only logged a warning, leaving
`PhoshMonitor.power_mode` at `POWER_SAVE_MODE_OFF`. The screen saver derives
`active` from that value, so the shell thought the panel was blanked forever
and the power key did nothing.

Set the mode to on in the failed handler and drop the inert object; the next
`phosh_monitor_set_power_save_mode()` gets a fresh one, so power control comes
back once the other client is gone.

Tested on Lenovo Y700 (SM8750P, aarch64), Debian sid, phoc + phosh 0.59rc1.

Assisted-by: pi coding agent (LLM)
