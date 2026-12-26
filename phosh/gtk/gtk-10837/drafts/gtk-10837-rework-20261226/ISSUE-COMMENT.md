Correcting two things in this issue report:

* I removed the `patch-proposal.diff` attachment. Per CONTRIBUTING,
  patches should not be attached to issues because they cannot be
  reviewed and do not go through CI. The change is submitted as !10837
  instead, with the same code that was attached here.
* AI disclosure: this report and the patch in !10837 were drafted with
  an LLM-based coding assistant. I reproduced the resize loop myself,
  built 4.22.4 with and without the change, and measured the popup size
  changes in both builds. I stand behind the numbers and the code above.

One more data point on 4.24.1: the 4.24.1 system I have access to ships
the runtime library only (no headers, no pkg-config file, no demo
programs), and I have no patched libgtk-4 build for it, so the
reproducer still has not been run there. No device testing was done;
the numbers above come from x86_64 builds.

The reproducer (`ec_repro.py`), the raw logs and the library
verification notes stay attached to this issue; nothing else in the
report changed.
