The sensors PD rewrites its registry over apps_std on attach, else the DSP resets the device (#19, #29). This adds the write side while -R stays read-only: writes copy up into -O, reads come from there. The overlay reuses the existing mapped file type; apps_std implements the observed methods.

The overlay lives in hexagonrpcd/hexagonfs_mapped.c; hexagonfs.c is upstream's segment walker again (no global overlay, no vpath, no new file type). Mapped overlay dirs keep lower/upper dirfds and copy up on write. /persist/sensors and its registry subdir share one sensors directory: declared entries (registry, sns_reg_version, parsed_file_list.csv) keep their semantics; undeclared ones like fstempfile and cam_registry_dump.txt are writable under <ovl>/persist/sensors/... . Registry aliases share one definition; registry/config is dropped, config stays at /vendor/etc/sensors/config.

'w' does not truncate the overlay copy: measured O_TRUNC shrank fstempfile 6851 B to 699 B and lost accelerometer/proximity. registry/registry stays a directory. Lower-only files cannot be removed or renamed: -EPERM plus "Refusing ... read-only tree", matching #21; copied-up ones can. -O must be creatable and writable by the daemon user.

Listener: raise the encoded input buffer from 256 B to 512 KiB for the registry fwrite; invalid or signature-mismatched requests reply with an error (outbufs sized from the method definition, zero-length when none) instead of tearing down the tunnel. The reply change is a separate droppable commit.

Local: meson test 6/6 on x86_64 (MALLOC_PERTURB_=1/255); aarch64 release cross build passes (14 pre-existing warnings). On TB322FC (SM8750P) at head 0caaeaa3: attach PASS (4 expected overlay entries + 7 undeclared registry entries, accelerometer/ambient light/proximity true, 5 ssccli lines, failed=0, NRestarts=0); restore read back the stock binary (55ac86a0...) and 491/491 manifest files, baseline re-verified after reboot; a listener harness (aarch64 static, same sources) passes 23/23 with the daemon healthy (same PID, NRestarts=0; AP cannot inject malformed FastRPC into the DSP).

Not fixed here, tracked in #33: n_in=0 gives an OOB read (device rc=0, UB; host ASan listener.c:107); a short n_out gives an OOB write (device SIGSEGV rc=139; host ASan listener.c:364).

Build+test needs maintainer approval (fork PR).

Assisted-by: pi
Related: #19, #21, #27, #29
