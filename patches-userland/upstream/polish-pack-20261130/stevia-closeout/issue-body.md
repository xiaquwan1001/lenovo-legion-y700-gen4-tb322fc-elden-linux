With an input method active, pressing the keypad's backspace commits the
literal string `KEY_BACKSPACE` into the text field instead of deleting a
character.

Trigger path on phosh 0.59 with stevia as the only OSK: a field whose purpose
is `NUMBER`/`DIGITS`/`PHONE` shows the keypad regardless of IM state, and
`on_keypad_symbol_pressed()` then takes the `send_string()` branch, so the key
*name* emitted by `src/pos-keypad.c:109` reaches
`pos_input_method_send_string()` as text (`src/pos-input-surface.c:828`).

We only hit this via a `zwp_input_method_v2` relay driving Android apps, so I
could not rule out a setup difference on our side; guidog already tried and
could not reproduce it with stevia's `entry.py`.

Is this a stevia bug or somewhere else, and would minimal repro steps from our
setup help? Happy to add them.

Assisted-by: pi coding agent (LLM); reviewed and edited by the author.
