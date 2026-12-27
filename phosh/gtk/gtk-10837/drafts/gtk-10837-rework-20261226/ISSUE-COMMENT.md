Correcting two things in this issue report:

* I removed the `patch-proposal.diff` link from the description. The
  uploaded file itself could not be deleted with my permissions on this
  project (the API returns 403), so a maintainer may want to remove that
  attachment. Per CONTRIBUTING, patches should not be attached to issues
  because they cannot be reviewed and do not go through CI. The change
  is submitted as !10837 instead, with the same code that was attached
  here.
* AI disclosure: this report and the patch in !10837 were drafted with
  an LLM-based coding assistant. I reproduced the resize loop myself,
  built 4.22.4 with and without the change, and measured the popup size
  changes in both builds. I stand behind the numbers and the code above.

One more data point on 4.24.1: the 4.24.1 system I have access to ships
the runtime library only (no headers, no pkg-config file, no demo
programs), so the reproducer still has not been run against the stock
4.24.1 library.

Since the original report I also built arm64 GTK (patched and base main)
in a Debian sid chroot and ran a small C reproducer against a live phoc
session on a tablet, loading both builds per-process via
`LD_LIBRARY_PATH` without touching the system libgtk-4 (sha256 unchanged
before/after). With 11 matches and `DejaVu Sans 11`, base main oscillated
between 228 and 268 px (25 height changes in 10 s), patched stayed at
258 px (1 initial change). `Cantarell 11` showed the same 27 vs 1
changes; the default `Adwaita Sans 11` did not trigger it on either
build. Not verified: the stock GTK 4.24.1 baseline (popup was not mapped
in that setup), headless weston (popup needs focus), real keyboard or
Nautilus input, and `-O2`/installed builds. The MR description summarizes
the verification scope.

The reproducer (`ec_repro.py`), the raw logs and the library
verification notes stay attached to this issue; nothing else in the
report changed.
