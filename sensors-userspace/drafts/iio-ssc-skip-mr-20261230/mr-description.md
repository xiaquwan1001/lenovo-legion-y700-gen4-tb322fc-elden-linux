Meson treats exit status 77 as SKIP, but tests/ssc-test.py exits 0 when unittest skips the SSC tests in setUpClass(). Without QRTR the libssc job therefore reports the four SSC tests as OK even though each says "Ran 0 tests".

Return 77 only when Meson runs a single test (MESON_TEST_ITERATION is set), there are no failures, and at least one test was skipped. Direct unittest runs and non-skipped tests keep their current exit codes; which tests run and how the mock starts are unchanged.

Verification on master 6715cb6c:
- without QRTR (Trixie, Python 3.13.5, Meson 1.7.0): 22 OK, 4 SKIP (before: 26 OK)
- with QRTR (Forky, Meson 1.12.1): 24 OK, 2 SKIP
- injected failure in test_ssc_light: 23 OK, 2 SKIP, 1 FAIL, job exits 1

Closes #443
Assisted-by: pi coding agent (LLM)
