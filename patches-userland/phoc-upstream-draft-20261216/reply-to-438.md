DRAFT (not sent)

On 2026-12-16 Guido Günther wrote:
> Note that for that you not only need to handle rotation but also mode changes (or distinguish between the two). You also likely need to split the transactions per output.
>
> Phoc is the right place for smoother transitions between modes, we shouldn't code an animation length. I also think it will likely not be feasible as GTK3 phosh is too slow to give you new buffers (see https://gitlab.gnome.org/World/Phosh/phosh/-/merge_requests/1986) so dragging this on longer than it already is will likely look like a regression but you can try.

Thanks for the pointers.

Plan based on your feedback:
- Split the layout transaction per output first and send that as a separate prep MR, before the freeze/transition patches.
- Distinguish output transform changes from mode/scale changes instead of treating them as one case: rotation gets the snapshot crossfade; mode changes are handled explicitly.
- Drop the hardcoded 350 ms duration. Would you prefer reusing the existing timed-animation/shield duration mechanism, or a GSettings-backed value? (I read "we shouldn't code an animation length" as not baking a constant into phoc, but I want to match your preference.)
- Re phosh!1986: I see the GTK3 constraint. I'll measure time from transform to the layout transaction finishing on the device and A/B freeze-only vs freeze+transition, so the transition does not add a fixed tail when new buffers are already slow; if it only adds latency I'll drop or gate it.

I'll follow up with the prep MR and measurements.

Assisted-by: pi coding agent (LLM)
