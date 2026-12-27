Correction to my previous comment: the reworked series described there had not been pushed yet, and the PR head was still the older version. The reworked series is pushed now (history rewritten, 7 commits, head fa08e49).

The TB322FC numbers in the previous comment were measured on the reworked tree before the final cleanups below, not on the previously pushed head. I have now re-run the device test on the pushed head:

- attach: PASS — the 4 expected overlay entries had the observed sizes (cam_registry_dump.txt 18628 B, registry/parsed_file_list.csv 15719 B, registry/DIR 3 B, registry/sns_reg_version 9 B) plus 7 undeclared registry entries; HasAccelerometer/HasAmbientLight/HasProximity true, 5 accelerometer lines via ssccli, failed=0, NRestarts=0, no "Refusing" or "crash detected" journal lines.
- restore: the stock binary was read back (sha256 matched the pre-test snapshot, 68704 B) and the 491/491 manifest files verified; the production baseline was re-verified after reboot (sensorspd active, three properties true, failed=0).
- listener invalid-request handling: an aarch64 static harness built from the same listener sources passes 23/23 cases, with the live daemon staying healthy across the run (same PID, NRestarts=0, failed=0). The AP side cannot inject malformed FastRPC requests into the DSP, so this is not a DSP end-to-end test.
- the two pre-existing listener OOB gaps tracked in #33 still reproduce on this head: the n_in=0 probe returns rc=0 on device (out-of-bounds read, UB; host ASan reports listener.c:107) and the short-n_out probe crashes with SIGSEGV rc=139 (host ASan reports listener.c:364). They are not fixed in this series.

Cleanup since the reworked tree:
- restored the existing positional apps_std_procs[] table style and only filled the new slots; removed an extra blank line;
- reverted the unrelated calloc changes in hexagonfs.c and hexagonfs_virt_dir.c;
- split the listener work into two commits: one raises the encoded input buffer to 512 KiB (needed for the registry fwrite), the other makes invalid or signature-mismatched requests reply with an error and keep the listener alive (output buffers sized from the method definition where one exists, zero-length where there is none). The latter is a separate behaviour change and can be dropped independently if you do not want it;
- removed the two release-only -Wstringop-truncation warnings in tests/test_overlay.c;
- split the last commit into three topics with no tree change (head fa08e49 has the same tree as the commit the device test was run on, 0caaeaa3): undeclared registry entries in the overlay directories, directory paths without a trailing slash, and the apps_std fclose_fd (method 35) test.

The review thread about introducing a new overlay file type no longer applies: the overlay is inside the existing mapped file type, with no new file type and no global vpath/overlay layer.

Local check on the pushed head: meson test 6/6 on x86_64, also with MALLOC_PERTURB_=1 and 255; the aarch64 release cross build passes, with the remaining 14 warnings coming from pre-existing read() and libhexagonrpc sites unchanged by this series. The Build+test workflow run is still action_required and needs approval from someone with write access; if you are willing to look at the new head, please approve it.

Assisted-by: pi coding agent (LLM) — reviewed and edited by the author.
