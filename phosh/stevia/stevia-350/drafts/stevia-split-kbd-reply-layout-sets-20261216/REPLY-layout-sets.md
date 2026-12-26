Layout sets: agreed, not a parallel set for every layout. One file per base layout (`us-split.json`) for now, or generated from the base layout later when maintaining copies becomes a burden.

On the three variants: I don't have a strong opinion on how the modes are named or defined, and I'm fine with wide layouts being regular layouts and split being a variant on top of them.

Where I'd like to differ is automatic selection. I'd keep split as an explicit user-facing option rather than an inferred mode. Landscape on a phone is a sensible place to offer a wide layout, but silently switching layout because of orientation/size moves keys under the user's thumbs without them asking. Even if the heuristic is right most of the time, the occasional unexpected switch is worse than selecting it once. So: user selects the layout/split variant explicitly; automatic switching, if wanted later, would be an opt-in policy on top rather than the default.

The mechanism should also not be tied to US or to one fixed geometry. It should apply to whatever base layout is available (and later layouts from other input methods can provide their own), with room for future knobs such as a configurable center gap ratio instead of baking in a single split geometry. Keeping this as generic layout data (plus the spring/spacer handling) gives us that place without split-specific branches.

Does that work for you? If so I'll pin down the design along those lines before touching the branch again.

Assisted-by: pi coding agent (LLM)
