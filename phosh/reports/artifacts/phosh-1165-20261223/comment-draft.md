The three modes come from guidog's earlier review: `off` is manual and does not
claim the accelerometer (`src/rotation-manager.c:398`), `sensor` rotates
automatically, and `sensor-suggest` only offers the button. The timers you
describe are already in !2018: a suggestion appears after a 300 ms hold and
expires after 5 s (`src/rotation-suggestion.c:40-41`).

Collapsing `off` into `sensor-suggest` would keep the sensor claimed when
automatic rotation is off. I'm the author of !2018; if maintainers prefer two
modes, I can fold them together.

Assisted-by: pi coding agent (LLM); reviewed and edited by the author.
