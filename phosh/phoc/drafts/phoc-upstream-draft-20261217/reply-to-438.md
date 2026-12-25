Thanks for the pointers. I reworked the local series accordingly:

- Split the layout transaction per output first (`PhocOutput` now owns its own `PhocLayoutTransaction`, layer surfaces join/ack their output's transaction). I'll send that as the first prep MR, with the ack fixes on top.
- Distinguish transform from mode/scale changes instead of treating them as one case: the transition now records transform/mode/scale separately; the old snapshot is fitted into the new output for mode changes and is 1:1 for transform changes.
- Dropped the hardcoded 350 ms duration. It now comes from a new `output-transition-duration` GSetting (default 250 ms, 0 disables). Happy to change the name/default or drop the setting if you prefer something else.
- Re phosh!1986: I see the GTK3 constraint. Before proposing anything for merge I'll measure transform-to-transaction-finish latency on the device and A/B freeze-only vs freeze+transition, so the transition doesn't add a fixed tail when new buffers are already slow; if it only adds latency I'll gate or drop it.

The 5-patch draft applies on main 51808950fc and built with embedded wlroots 0.20.2. I'll open the per-output transaction prep as a Draft MR once I've re-checked the split.

Assisted-by: pi coding agent (LLM)
