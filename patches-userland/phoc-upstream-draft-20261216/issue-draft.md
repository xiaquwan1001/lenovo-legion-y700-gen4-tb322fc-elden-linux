# phoc issue draft — rotation transition animation

- 项目：`World/Phosh/phoc`
- 标题：`Add a rotation transition animation when output transform changes`
- 落点：phoc（合成器输出 transform/modeset 层），基座 = `!619` 的 layout transaction
- 查重：见 `reports/t136-upstream-draft-20261216.md` §1（0 同题件；最近邻 = phoc#209 + !619）

## 正文

When the output transform changes (auto-rotation on a phone or via `wlr-randr`), phoc raises the black shield from !619 until phosh has re-laid out, so the screen turns black and then jumps to the new orientation. I'd like to add a short transition instead: keep the last frame, then crossfade it into the new layout.

I have a prototype working on a mainline Linux phone (SM8750, Adreno 830, phoc 0.59 with wlroots 0.20.2) on top of !619's layout transaction, in `src/output.c` (PhocOutput commit/draw):
- freeze the last presented frame instead of raising the black shield while the transaction is active;
- snapshot the old and new scene with the wlroots render-pass API only (`wlr_allocator_create_buffer` + `wlr_texture_from_buffer`), no raw GL, no readback;
- draw the new snapshot and fade the old one out while slightly scaling it down (~350 ms).

Before writing the MR: is phoc the right place for this, and is building on !619 acceptable (it mentions "add bits rendering the old buffers ... step by step")? Any preference on a configurable duration (GSettings vs fixed)?

Assisted-by: pi coding agent (LLM)
