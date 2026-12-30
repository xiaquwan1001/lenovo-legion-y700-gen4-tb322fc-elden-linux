# Draft PR: disable response status check

**Status:** local-only preparation; do not send, push, or modify PR #143. Hold for the user's second review.

**Title:** `client: check SSC response status for disable requests`

## Description

A successful QMI result does not guarantee that SSC accepted a disable request. The optional Response TLV (0x11) can carry a non-zero firmware status, but libssc currently ignores it.

For `SSC_MSG_REQUEST_DISABLE_REPORT`, keep QMI error propagation, treat a missing TLV as success for older firmware, accept status 0, and return an `ssc-client` error containing a non-zero status. Other request types are unchanged.

Testing with the QEMU QRTR mock:

- Before: PR #143 HEAD returned `ok=1` for mocked Response 1 and 7.
- After: those cases returned `ok=0`, code 2, with `response 1` / `response 7`; QMI failures remained QMI errors.
- 14/14 cases passed in each of 3 patched runs; the negative-control suite matched the old behavior. The upstream mock suite passed 16/16.

All 21 previously observed Y700 disable requests returned status 0. A non-zero 0x11 response on real hardware remains **unverified**; this has not been deployed or run on a device.

Assisted-by: pi coding agent (LLM)

Signed-off-by: [maintainer to confirm]
