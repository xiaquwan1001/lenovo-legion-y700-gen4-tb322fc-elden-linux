### LUN0

| idx | label | start..end | sectors | size | type GUID | unique GUID | attrs[stock(官方补丁态)] | attrs[11-18成功] | attrs[11-20 22:08] | attrs[现态(12-15 17:31)] |
|---|---|---|---|---|---|---|---|---|---|---|
| 0 | `proinfo` | 6..773 | 768 | 0.003 GiB | `1dfd76d9` | `9b200d1a` | tries=0 | tries=0 | tries=0 | tries=0 |
| 1 | `lenovolock` | 774..901 | 128 | 0.0 GiB | `cbfb84fe` | `1ef83419` | tries=0 | tries=0 | tries=0 | tries=0 |
| 2 | `lenovocust` | 902..77701 | 76800 | 0.293 GiB | `af02cee5` | `fe2cfdb8` | tries=0 | tries=0 | tries=0 | tries=0 |
| 3 | `lenovoraw` | 77702..81797 | 4096 | 0.016 GiB | `5594c694` | `82a2daac` | tries=0 | tries=0 | tries=0 | tries=0 |
| 4 | `ssd` | 81798..81799 | 2 | 0.0 GiB | `2c86e742` | `3cdb191f` | tries=0 | tries=0 | tries=0 | tries=0 |
| 5 | `persist` | 81800..89991 | 8192 | 0.031 GiB | `6c95e238` | `ab212152` | tries=0 | tries=0 | tries=0 | tries=0 |
| 6 | `misc` | 89992..90247 | 256 | 0.001 GiB | `82acc91f` | `5224f8c3` | tries=0 | tries=0 | tries=0 | tries=0 |
| 7 | `keystore` | 90248..90375 | 128 | 0.0 GiB | `de7d4029` | `9c8b1911` | tries=0 | tries=0 | tries=0 | tries=0 |
| 8 | `frp` | 90376..90503 | 128 | 0.0 GiB | `91b72d4d` | `808f7220` | tries=0 | tries=0 | tries=0 | tries=0 |
| 9 | `super` | 90504..5857671 | 5767168 | 22.0 GiB | `89a12de1` | `b146f354` | tries=0 | tries=0 | tries=0 | tries=0 |
| 10 | `vbmeta_system_a` | 5857672..5857687 | 16 | 0.0 GiB | `1344859d` | `de42465b` | tries=0,active | tries=0,active | tries=1/type★ | tries=1/type★ |
| 11 | `vbmeta_system_b` | 5857688..5857703 | 16 | 0.0 GiB | `fe3ab853` | `8ed88261` | tries=0 | tries=0 | tries=1,active/type★ | tries=1,active+successful/type★ |
| 12 | `metadata` | 5857704..5874087 | 16384 | 0.062 GiB | `988a98c9` | `eeb3ff7b` | tries=0 | tries=0 | tries=0 | tries=0 |
| 13 | `rawdump` | 5874088..5939623 | 65536 | 0.25 GiB | `66c9b323` | `ce8438c2` | tries=0 | tries=0 | tries=0 | tries=0 |
| 14 | `pstoredump` | 5939624..5972391 | 32768 | 0.125 GiB | `71d24153` | `2187997d` | tries=0 | tries=0 | tries=0 | tries=0/geom★ |
| 15 | `userdata` | 5972392..123871226 | 117898835 | 449.748 GiB | `1b81e7e6` | `fc95ed5b` | tries=0 | tries=0 | tries=0/geom★ | tries=0/geom★ |
| 16 | `linux17` | 73277435..123871226 | 50593792 | 193.0 GiB | `0fc63daf` | `6ccc2014` | — | — | tries=0 | tries=0 |
| 17 | `pstoreblk` | 5970344..5972391 | 2048 | 0.008 GiB | `0fc63daf` | `8c39a36f` | — | — | — | tries=0 |

### LUN4

| idx | label | start..end | sectors | size | type GUID | unique GUID | attrs[stock(官方补丁态)] | attrs[11-18成功] | attrs[11-20 22:08] | attrs[现态(12-15 17:31)] |
|---|---|---|---|---|---|---|---|---|---|---|
| 0 | `uefi_a` | 6..1285 | 1280 | 0.005 GiB | `400ffdcd` | `e91d361b` | tries=7,active+successful | tries=7,active+successful | tries=7,successful | tries=7,successful |
| 1 | `aop_a` | 1286..1413 | 128 | 0.0 GiB | `d69e90a5` | `5b083ea8` | tries=7,active+successful | tries=7,active+successful | tries=1 | tries=1/type★ |
| 2 | `aop_config_a` | 1414..1541 | 128 | 0.0 GiB | `3d12f234` | `fd37deab` | tries=7,active+successful | tries=7,active+successful | tries=7,successful | tries=7,successful |
| 3 | `tz_a` | 1542..2821 | 1280 | 0.005 GiB | `a053aa7f` | `3653ed19` | tries=7,active+successful | tries=7,active+successful | tries=1 | tries=1/type★ |
| 4 | `hyp_a` | 2822..4869 | 2048 | 0.008 GiB | `e1a6a689` | `28a2c876` | tries=7,active+successful | tries=7,active+successful | tries=1 | tries=1/type★ |
| 5 | `modem_a` | 4870..94469 | 89600 | 0.342 GiB | `ebd0a0a2` | `f5f7f1d4` | tries=7,active+successful | tries=7,active+successful | tries=1 | tries=1/type★ |
| 6 | `bluetooth_a` | 94470..96517 | 2048 | 0.008 GiB | `6cb747f1` | `648e372a` | tries=7,active+successful | tries=7,active+successful | tries=7,successful | tries=7,successful |
| 7 | `abl_a` | 96518..96773 | 256 | 0.001 GiB | `bd6928a1` | `fbe01cce` | tries=7,active+successful | tries=7,active+successful | tries=1 | tries=1/type★ |
| 8 | `dsp_a` | 96774..113157 | 16384 | 0.062 GiB | `7efe5010` | `3439bbdf` | tries=7,active+successful | tries=7,active+successful | tries=7,successful | tries=7,successful |
| 9 | `keymaster_a` | 113158..113285 | 128 | 0.0 GiB | `a11d2a7c` | `404b14b3` | tries=7,active+successful | tries=7,active+successful | tries=1 | tries=1/type★ |
| 10 | `spuservice_a` | 113286..113317 | 32 | 0.0 GiB | `7184c01f` | `b77b3f38` | tries=7,active+successful | tries=7,active+successful | tries=7,successful | tries=7,successful |
| 11 | `boot_a` | 113318..137893 | 24576 | 0.094 GiB | `20117f86` | `46b12b09` | tries=6,active+successful | tries=6,active+successful | tries=0,unbootable | tries=4/type★ |
| 12 | `devcfg_a` | 137894..137925 | 32 | 0.0 GiB | `f65d4b16` | `fd9c2aa9` | tries=7,active+successful | tries=7,active+successful | tries=1 | tries=1/type★ |
| 13 | `qupfw_a` | 137926..137945 | 20 | 0.0 GiB | `21d1219f` | `50763fdc` | tries=7,active+successful | tries=7,active+successful | tries=1 | tries=1/type★ |
| 14 | `vbmeta_a` | 137946..137961 | 16 | 0.0 GiB | `4b7a15d6` | `6dc556b0` | tries=7,active+successful | tries=7,active+successful | tries=1 | tries=1/type★ |
| 15 | `dtbo_a` | 137962..146153 | 8192 | 0.031 GiB | `24d0d418` | `756da29f` | tries=7,active+successful | tries=7,active+successful | tries=1 | tries=1/type★ |
| 16 | `uefisecapp_a` | 146154..146665 | 512 | 0.002 GiB | `be8a7e08` | `967948ec` | tries=7,active+successful | tries=7,active+successful | tries=7,successful | tries=7,successful |
| 17 | `imagefv_a` | 146666..147177 | 512 | 0.002 GiB | `17911177` | `1e69ce4a` | tries=7,active+successful | tries=7,active+successful | tries=7,successful | tries=7,successful |
| 18 | `shrm_a` | 147178..147241 | 64 | 0.0 GiB | `cb74ca22` | `346b408b` | tries=7,active+successful | tries=7,active+successful | tries=7,successful | tries=7,successful |
| 19 | `cpucp_a` | 147242..147497 | 256 | 0.001 GiB | `1e8615bd` | `e05b757d` | tries=7,active+successful | tries=7,active+successful | tries=7,successful | tries=7,successful |
| 20 | `featenabler_a` | 147498..147529 | 32 | 0.0 GiB | `741813d2` | `8bc19535` | tries=7,active+successful | tries=7,active+successful | tries=7,successful | tries=7,successful |
| 21 | `vendor_boot_a` | 147530..172105 | 24576 | 0.094 GiB | `6d286a7f` | `3e420c3b` | tries=7,active+successful | tries=7,active+successful | tries=7,successful | tries=7,successful |
| 22 | `qmcs` | 172106..179785 | 7680 | 0.029 GiB | `358740b1` | `2eeb69eb` | tries=0 | tries=0 | tries=0 | tries=0 |
| 23 | `qweslicstore_a` | 179786..179849 | 64 | 0.0 GiB | `7bab3c93` | `a0466ab2` | tries=7,active+successful | tries=7,active+successful | tries=7,successful | tries=7,successful |
| 24 | `recovery_a` | 179850..205449 | 25600 | 0.098 GiB | `d504d6db` | `20b2bae5` | tries=7,active+successful | tries=7,active+successful | tries=7,successful | tries=7,successful |
| 25 | `xbl_ramdump_a` | 205450..205961 | 512 | 0.002 GiB | `0382f197` | `2d3bc5ef` | tries=7,active+successful | tries=7,active+successful | tries=7,successful | tries=7,successful |
| 26 | `init_boot_a` | 205962..208009 | 2048 | 0.008 GiB | `e5b0f3f7` | `127eb11c` | tries=7,active+successful | tries=7,active+successful | tries=7,successful | tries=7,successful |
| 27 | `cpucp_dtb_a` | 208010..208025 | 16 | 0.0 GiB | `6c6018bc` | `28f8beea` | tries=7,active+successful | tries=7,active+successful | tries=7,successful | tries=7,successful |
| 28 | `pvmfw_a` | 208026..208281 | 256 | 0.001 GiB | `f26e5b94` | `1b741648` | tries=7,active+successful | tries=7,active+successful | tries=7,successful | tries=7,successful |
| 29 | `soccp_debug_a` | 208282..208409 | 128 | 0.0 GiB | `95825ee7` | `c227dfc9` | tries=7,active+successful | tries=7,active+successful | tries=7,successful | tries=7,successful |
| 30 | `soccp_dcd_a` | 208410..208415 | 6 | 0.0 GiB | `d67cc91f` | `b3a2911c` | tries=7,active+successful | tries=7,active+successful | tries=7,successful | tries=7,successful |
| 31 | `pdp_a` | 208416..208479 | 64 | 0.0 GiB | `4d65ef4c` | `271e4676` | tries=7,active+successful | tries=7,active+successful | tries=7,successful | tries=7,successful |
| 32 | `pdp_cdb_a` | 208480..208511 | 32 | 0.0 GiB | `39f567c2` | `5a72aadc` | tries=7,active+successful | tries=7,active+successful | tries=7,successful | tries=7,successful |
| 33 | `uefi_b` | 208512..209791 | 1280 | 0.005 GiB | `9f234b5b` | `65552bd9` | tries=7,successful+unbootable | tries=7,successful+unbootable | tries=7,active+successful+unbootable | tries=7,active+successful |
| 34 | `aop_b` | 209792..209919 | 128 | 0.0 GiB | `77036cd4` | `3c03d8e9` | tries=7,successful+unbootable | tries=7,successful+unbootable | tries=1,active | tries=7,active+successful/type★ |
| 35 | `aop_config_b` | 209920..210047 | 128 | 0.0 GiB | `77036cd4` | `935d1510` | tries=7,successful+unbootable | tries=7,successful+unbootable | tries=7,active+successful+unbootable | tries=7,active+successful |
| 36 | `tz_b` | 210048..211327 | 1280 | 0.005 GiB | `77036cd4` | `6177a923` | tries=7,successful+unbootable | tries=7,successful+unbootable | tries=1,active | tries=7,active+successful/type★ |
| 37 | `hyp_b` | 211328..213375 | 2048 | 0.008 GiB | `77036cd4` | `d7c3654e` | tries=7,successful+unbootable | tries=7,successful+unbootable | tries=1,active | tries=7,active+successful/type★ |
| 38 | `modem_b` | 213376..302975 | 89600 | 0.342 GiB | `77036cd4` | `347b1061` | tries=7,successful+unbootable | tries=7,successful+unbootable | tries=1,active | tries=7,active+successful/type★ |
| 39 | `bluetooth_b` | 302976..305023 | 2048 | 0.008 GiB | `77036cd4` | `ff4f4f64` | tries=7,successful+unbootable | tries=7,successful+unbootable | tries=7,active+successful+unbootable | tries=7,active+successful |
| 40 | `abl_b` | 305024..305279 | 256 | 0.001 GiB | `77036cd4` | `716a4241` | tries=7,successful+unbootable | tries=7,successful+unbootable | tries=1,active | tries=7,active+successful/type★ |
| 41 | `dsp_b` | 305280..321663 | 16384 | 0.062 GiB | `77036cd4` | `ec0e4d8e` | tries=7,successful+unbootable | tries=7,successful+unbootable | tries=7,active+successful+unbootable | tries=7,active+successful |
| 42 | `keymaster_b` | 321664..321791 | 128 | 0.0 GiB | `77036cd4` | `ebe3651b` | tries=7,successful+unbootable | tries=7,successful+unbootable | tries=1,active | tries=7,active+successful/type★ |
| 43 | `spuservice_b` | 321792..321823 | 32 | 0.0 GiB | `7184c01f` | `c459aa18` | tries=7,successful+unbootable | tries=7,successful+unbootable | tries=7,active+successful+unbootable | tries=7,active+successful |
| 44 | `boot_b` | 321824..346399 | 24576 | 0.094 GiB | `77036cd4` | `36ad0cb9` | tries=6,successful+unbootable | tries=6,successful+unbootable | tries=6,active | tries=7,active+successful/type★ |
| 45 | `devcfg_b` | 346400..346431 | 32 | 0.0 GiB | `77036cd4` | `181a2e36` | tries=7,successful+unbootable | tries=7,successful+unbootable | tries=1,active | tries=7,active+successful/type★ |
| 46 | `qupfw_b` | 346432..346451 | 20 | 0.0 GiB | `77036cd4` | `66d94fe0` | tries=7,successful+unbootable | tries=7,successful+unbootable | tries=1,active | tries=7,active+successful/type★ |
| 47 | `vbmeta_b` | 346452..346467 | 16 | 0.0 GiB | `77036cd4` | `674e4e67` | tries=7,successful+unbootable | tries=7,successful+unbootable | tries=1,active | tries=7,active+successful/type★ |
| 48 | `dtbo_b` | 346468..354659 | 8192 | 0.031 GiB | `77036cd4` | `da384a95` | tries=7,successful+unbootable | tries=7,successful+unbootable | tries=1,active | tries=7,active+successful/type★ |
| 49 | `uefisecapp_b` | 354660..355171 | 512 | 0.002 GiB | `77036cd4` | `fa63362a` | tries=7,successful+unbootable | tries=7,successful+unbootable | tries=7,active+successful+unbootable | tries=7,active+successful |
| 50 | `imagefv_b` | 355172..355683 | 512 | 0.002 GiB | `77036cd4` | `cd9ef056` | tries=7,successful+unbootable | tries=7,successful+unbootable | tries=7,active+successful+unbootable | tries=7,active+successful |
| 51 | `shrm_b` | 355684..355747 | 64 | 0.0 GiB | `77036cd4` | `a3d5c5ab` | tries=7,successful+unbootable | tries=7,successful+unbootable | tries=7,active+successful+unbootable | tries=7,active+successful |
| 52 | `cpucp_b` | 355748..356003 | 256 | 0.001 GiB | `77036cd4` | `b43239e8` | tries=7,successful+unbootable | tries=7,successful+unbootable | tries=7,active+successful+unbootable | tries=7,active+successful |
| 53 | `featenabler_b` | 356004..356035 | 32 | 0.0 GiB | `77036cd4` | `e9a8ccb1` | tries=7,successful+unbootable | tries=7,successful+unbootable | tries=7,active+successful+unbootable | tries=7,active+successful |
| 54 | `vendor_boot_b` | 356036..380611 | 24576 | 0.094 GiB | `77036cd4` | `6050b5fc` | tries=7,successful+unbootable | tries=7,successful+unbootable | tries=7,active+successful+unbootable | tries=7,active+successful |
| 55 | `qweslicstore_b` | 380612..380675 | 64 | 0.0 GiB | `77036cd4` | `7ff23efd` | tries=7,successful+unbootable | tries=7,successful+unbootable | tries=7,active+successful+unbootable | tries=7,active+successful |
| 56 | `recovery_b` | 380676..406275 | 25600 | 0.098 GiB | `77036cd4` | `700bf200` | tries=7,successful+unbootable | tries=7,successful+unbootable | tries=7,active+successful+unbootable | tries=7,active+successful |
| 57 | `xbl_ramdump_b` | 406276..406787 | 512 | 0.002 GiB | `c3e58b09` | `21a853d2` | tries=7,successful+unbootable | tries=7,successful+unbootable | tries=7,active+successful+unbootable | tries=7,active+successful |
| 58 | `init_boot_b` | 406788..408835 | 2048 | 0.008 GiB | `e5b0f3f7` | `c1c8807b` | tries=7,successful+unbootable | tries=7,successful+unbootable | tries=7,active+successful+unbootable | tries=7,active+successful |
| 59 | `cpucp_dtb_b` | 408836..408851 | 16 | 0.0 GiB | `57213a2b` | `e0c48a87` | tries=7,successful+unbootable | tries=7,successful+unbootable | tries=7,active+successful+unbootable | tries=7,active+successful |
| 60 | `pvmfw_b` | 408852..409107 | 256 | 0.001 GiB | `6e5554c2` | `e9ab86a9` | tries=7,successful+unbootable | tries=7,successful+unbootable | tries=7,active+successful+unbootable | tries=7,active+successful |
| 61 | `soccp_debug_b` | 409108..409235 | 128 | 0.0 GiB | `88ce4b5f` | `b4e5a795` | tries=7,successful+unbootable | tries=7,successful+unbootable | tries=7,active+successful+unbootable | tries=7,active+successful |
| 62 | `soccp_dcd_b` | 409236..409241 | 6 | 0.0 GiB | `bf795a2c` | `c10fe5ed` | tries=7,successful+unbootable | tries=7,successful+unbootable | tries=7,active+successful+unbootable | tries=7,active+successful |
| 63 | `pdp_b` | 409242..409305 | 64 | 0.0 GiB | `23bc2066` | `07234ca8` | tries=7,successful+unbootable | tries=7,successful+unbootable | tries=7,active+successful+unbootable | tries=7,active+successful |
| 64 | `pdp_cdb_b` | 409306..409337 | 32 | 0.0 GiB | `c49242aa` | `f9a9cf2b` | tries=7,successful+unbootable | tries=7,successful+unbootable | tries=7,active+successful+unbootable | tries=7,active+successful |
| 65 | `devinfo` | 409338..409338 | 1 | 0.0 GiB | `65addcf4` | `074638b8` | tries=0 | tries=0 | tries=0 | tries=0 |
| 66 | `toolsfv` | 409339..409594 | 256 | 0.001 GiB | `97745aba` | `6b672e0f` | tries=0 | tries=0 | tries=0 | tries=0 |
| 67 | `logfs` | 409595..411642 | 2048 | 0.008 GiB | `bc0330eb` | `8929af0d` | tries=0 | tries=0 | tries=0 | tries=0 |
| 68 | `storsec` | 411643..411674 | 32 | 0.0 GiB | `02db45fe` | `5f56e3d0` | tries=0 | tries=0 | tries=0 | tries=0 |
| 69 | `uefivarstore` | 411675..411802 | 128 | 0.0 GiB | `165bd6bc` | `7ac4e31b` | tries=0 | tries=0 | tries=0 | tries=0 |
| 70 | `secdata` | 411803..411809 | 7 | 0.0 GiB | `76cfc7ef` | `68b3155e` | tries=0 | tries=0 | tries=0 | tries=0 |
| 71 | `mdcompress` | 411810..416929 | 5120 | 0.02 GiB | `c6a5a9f5` | `e985be54` | tries=0 | tries=0 | tries=0 | tries=0 |
| 72 | `connsec` | 416930..416961 | 32 | 0.0 GiB | `6a716f7c` | `ae5e7e91` | tries=0 | tries=0 | tries=0 | tries=0 |
| 73 | `tzsc` | 416962..416993 | 32 | 0.0 GiB | `478dea49` | `963a5c95` | tries=0 | tries=0 | tries=0 | tries=0 |
| 74 | `spunvm` | 416994..425185 | 8192 | 0.031 GiB | `e42e2b4c` | `5d3de107` | tries=0 | tries=0 | tries=0 | tries=0 |
| 75 | `xbl_sc_test_mode` | 425186..425201 | 16 | 0.0 GiB | `91fdd2b9` | `555662d3` | tries=0 | tries=0 | tries=0 | tries=0 |
| 76 | `xbl_sc_logs` | 425202..425233 | 32 | 0.0 GiB | `f7eecb66` | `7e1b7ed0` | tries=0 | tries=0 | tries=0 | tries=0 |
| 77 | `dpm` | 425234..425235 | 2 | 0.0 GiB | `a7a4f43a` | `ff480b61` | tries=0 | tries=0 | tries=0 | tries=0 |

