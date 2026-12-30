When the OSK receives a second configure for the size it has already drawn, GTK may have nothing to redraw. Stevia sends ack_configure, but without a surface commit wlroots does not apply the serial and phoc can wait three seconds for the layout transaction.

Call phosh_layer_surface_wl_surface_commit() after acknowledging the configure. This adds no buffer attachment; GTK can still draw the resized buffer later.

On current main 13 tests passed. On-device (single Y700 output, stock phoc), the installed OSK logged three timeouts and three assertions in eleven rotations. A local build with this change logged neither in two runs of the same sequence. All six second configures in the traced run had an ack and a commit.

The device-tested build also included the split-layout work; the earlier split build passed 14/14 host tests. Transient scaling before the next buffer arrives and multi-monitor behaviour were not checked.

Signed-off-by: Qianhui Xu <xiaqinghuan@mail.ustc.edu.cn>
Assisted-by: pi coding agent (LLM)
