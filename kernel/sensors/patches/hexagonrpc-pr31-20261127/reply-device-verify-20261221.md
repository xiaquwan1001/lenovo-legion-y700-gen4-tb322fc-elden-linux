Hardware check on TB322FC (SM8750P, mainline 7.4.0-rc6) with the current branch: on-device aarch64 static test_overlay passes (covers `..` in open-for-write/remove/rename; meson test 5/5), and a single fresh-boot attach with empty overlay and DIR/sns_reg_version removed from -R behaved as expected.

Service stayed active/running with NRestarts=0 and no reset; the seven expected-absent journal errors were 0; overlay had cam_registry_dump.txt 18628 B, parsed_file_list.csv 15719 B, fstempfile 15719 B, registry/DIR 3 B, sns_reg_version 9 B.

Accelerometer/ambient light/proximity were true, ssccli returned 5 accelerometer measurements, and systemctl --failed was 0. Old binary, -R manifest (491/491) and overlay were restored afterwards.

Assisted-by: pi
