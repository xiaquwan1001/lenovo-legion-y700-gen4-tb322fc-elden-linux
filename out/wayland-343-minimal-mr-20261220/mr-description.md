Minimal draft to probe direction, related to https://gitlab.freedesktop.org/wayland/wayland-protocols/-/issues/343

Adds a per-surface protocol: xx_navigation_intent_manager_v1.get_navigation_intent(wl_surface) -> xx_navigation_intent_v1, client set_availability(direction, availability), compositor intent(direction). direction is back or forward; availability defaults to unavailable. Added: experimental/xx-navigation-intent/xx-navigation-intent-v1.xml + README, one meson.build entry.

Questions: is a protocol-level answer wanted at all, and is experimental/xx_ the right shape for it?

Assisted-by: pi coding agent (LLM); reviewed and edited by the author.
Signed-off-by: Qianhui Xu <xiaqinghuan@mail.ustc.edu.cn>
