<!-- 粘贴范围 = 本行之后的全部内容（第 3 行起）。正文（不含本注释）：803 字符 / 16 行，上限 1200 字符 / 30 行。现状 1508 字符 / 19 行。 -->

With an input method active, the keypad's backspace reaches
`pos_input_method_send_string()` as the key *name* `"KEY_BACKSPACE"`
(`src/pos-keypad.c:109`), so that literal string is committed into the text
field instead of deleting a character. Fixes #127.

Route it through the existing shared submit path
(`pos_input_surface_submit_symbol()`), which already turns the symbol into a
key event, so the client deletes as usual; other symbols are unaffected.

Repro on 0.59.0 with an input method active (`Completers=pipe`): focus a text
field whose purpose maps to the keypad (`PURPOSE_NUMBER`/`DIGITS`), type a
character, press the keypad's backspace.

aarch64 cross build clean; `git apply --check` clean against main (`d78b8f3`).

Assisted-by: pi coding agent (LLM); reviewed and edited by the author.
