The default for `suggestion-inhibited` is FALSE. On device, while locked and unblanked, phosh still claims the accelerometer and runs the suggestion timer; the button is hidden behind the lock screen.

Should that stay the default? Options we see:
- A: keep default FALSE; core stays policy-free, shell can set the property.
- B: shell sets `suggestion-inhibited=TRUE` while locked (release sensor, clear suggestion, mode unchanged); core stays generic.
- C: only hide the button while locked (sensor stays claimed) - not recommended.

No strong preference from us; happy to follow whichever direction you think fits phosh.

Assisted-by: pi (LLM agent); edits checked by author.
