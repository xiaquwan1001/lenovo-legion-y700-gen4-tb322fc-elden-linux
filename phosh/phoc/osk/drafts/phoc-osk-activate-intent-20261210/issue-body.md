Title: OSK reopens on every drag-to-scroll while a text field keeps focus

Focus a text field in a long page, dismiss the OSK, then drag the page to
scroll: the OSK is shown again on every touch, not once.

The touch down that starts a scroll and the touch down of a tap are the same
event, and scrolling does not move keyboard focus, so the client sends no
disable/enable and nothing in the event distinguishes the two cases.

The client cannot fix this by itself: text-input-v3 has no event telling it
that the panel was hidden (hide_input_panel is client to compositor only), and
show_input_panel is a hint whose "repeated calls will be ignored", so a client
that still has focus owns neither the information that the panel is gone nor a
permitted way to ask for it again. Whatever the compositor does on the next
touch is a guess, and so is the input method hiding itself.

Where it could be fixed:
1. phoc: re-send activate only for a touch that ends as a tap (short, small
   displacement). Works for every client; the thresholds are a heuristic.
2. text-input v3: let a client that still has focus learn the panel was hidden
   and ask again - today neither exists.
3. The input method: ignore activate for a moment after a manual dismissal,
   which also swallows the first intentional re-open.

Related: #409 (OSK unfolds too often), #430 (text-input 3.2 tracking).

Assisted-by: AI language model for initial draft; all technical claims verified by hand.
