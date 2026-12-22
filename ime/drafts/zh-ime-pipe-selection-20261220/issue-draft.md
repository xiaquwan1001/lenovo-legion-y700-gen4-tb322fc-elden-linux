# stevia: let the pipe completer handle selection keys and CJK commits

The pipe completer only returns candidates: space commits the preedit text itself, digits
1-9 are appended to the preedit, and backspace deletes one character before the command is
consulted. A CJK backend therefore cannot commit a candidate without a trailing space,
select candidate N with a digit, or shrink the syllable on backspace. Clicking a candidate
also always appends a trailing space.

Would you accept an opt-in protocol for this? Add a `selection` boolean to the
`mobi.phosh.osk.Completers.Pipe` schema (default false, so the existing `cat` setup is
unchanged). When enabled, space, 1-9 and KEY_BACKSPACE with a non-empty preedit are sent as
`\x1fkey <symbol>\n<preedit>`; stdout lines starting with U+001F are control lines
(`\x1fcommit\t<text>`, `\x1fpreedit\t<text>`, `\x1fcomposes`), other lines stay candidates.
`\x1fcomposes` keeps the completer active without the completion hint. It reuses the
existing PosCompleterPipe lifecycle and `feed_symbol`/`on_communicate_finish`.

An in-tree completer engine would be much bigger and needs a rebuild per release; the
opt-in pipe protocol keeps the engine external.

A draft patch against main (2160702a) touches 5 files, +62/-9 C lines plus the schema key;
main and v0.59.0 both pass `git apply --check`. Offline, 15 tests pass (7 positive, 8
negative), and a legacy-protocol control fails as expected. Only offline checks so far.

Assisted-by: pi coding agent (LLM); reviewed and edited by the author.
