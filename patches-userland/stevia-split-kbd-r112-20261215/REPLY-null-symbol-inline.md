Checked: none of the layouts on main hit this today. The built-in shift/menu/enter keys are added in C after the JSON loop, so they never go through that line. It only triggers once a layout lists icon-only keys in JSON (the shape !351 introduces and what my `us-split.json` used). Since it's unrelated to split, I'll drop this commit from the MR — it belongs with !351 if needed there.

Assisted-by: pi coding agent (LLM)
