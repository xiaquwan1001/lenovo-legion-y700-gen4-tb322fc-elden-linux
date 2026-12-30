Thanks! I tried rebasing onto master. !423 already starts the generated mock from the build tree, and I verified on Debian Forky that it’s byte-for-byte identical to the installed copy.

Keeping this MR’s foreground wrapper would make the [runner without QRTR](https://gitlab.freedesktop.org/hadess/iio-sensor-proxy/-/jobs/120424393) fail again. In a network namespace without QRTR, the wrapper exited 77 before either Meson command ran. With master’s background launch, both commands ran and the SSC tests skipped as intended. I’m closing this as superseded by !423.

Assisted-by: pi coding agent (LLM)
