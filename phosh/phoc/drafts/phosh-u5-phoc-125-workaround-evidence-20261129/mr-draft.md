<!-- U5 — issue 评论草案（World/Phosh/phoc #125）。**未发送，且建议 HOLD**。
     原因：我们 2026-11-28 已在该 issue 发过 note 2949030，维护者把讨论推到协议层（见 !829 评论）。
     再发 = 重复表态。本稿的唯一用途：协议层有结论后、或 un-draft !829 时，
     把「实现陷阱」这一条作为具体技术输入贴出来。 -->

Target: https://gitlab.gnome.org/World/Phosh/phoc/-/issues/125
Type: follow-up comment (held)
Trigger to send: protocol-level question settled (wayland-devel / wayland-protocols), OR !829 un-drafted
Length budget: <= 8 lines of substance

---

Body (draft — only the third paragraph is the new information):

Following up with one implementation trap, not with a "please add the gesture"
request — I agree the semantics have to come first.

For the record, we run the userspace version on phoc 0.46 today (lisgd reading
evdev → a uinput device that sends a single `KEY_BACK` → the existing
`wm.keybindings close` binding, which we set to include `XF86Back`). It works, but
the touch sequence still reaches the client, so a web view also scrolls while the
edge swipe happens. That part can only be fixed in the compositor, which is the
argument for doing something here eventually.

The trap worth knowing when that happens: a synthetic key device must not
advertise a letter, `KEY_ENTER` and `KEY_SPACE` together, otherwise phoc treats it
as a hardware keyboard (`phoc_input_device_get_is_keyboard()`,
`src/input-device.c:304-341`) and the OSK gets suppressed. Advertising only
`KEY_BACK` avoids that.

No action requested from you here.

Assisted-by: pi coding agent (LLM)

---

## 发前自检

- [ ] 触发条件满足（协议有结论 / !829 un-draft）——否则**不发**
- [ ] 不复述「我们做到了」（已在 !829 与 #125 note 2949030 说过）
- [ ] 陷阱段的行号在 `main` 上复核（本稿取 0.46.0 的 `src/input-device.c:304-341`）
- [ ] 不提本机产品诉求、不贴长日志
