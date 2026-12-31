# m4-camss v3（camss-20261209）—— 单补丁 1/1：csid_set_power() 泄漏修复

> **2026-12-18 状态：duplicate / superseded — 不投、不发 v4。** v3 与维护者树 `camss-next` 的
> `e7c03fedf123a`（`csid_set_power()` 统一 goto unwind + parent put，2026-11-27）重复，且
> `e8afdb0b` 已把 `csid->id` 改成 `csid_index(csid)`；Bryan 12-18 在 apply 时撞车。已回信请 drop。
> 详见 `SENT.md` 顶部与 `kernel/mainline-next/media/reports/camss-v3-duplicate-20261218.md`。

状态（2026-12-15）：**备料改版为 1/1**；`v3-0002`（camss-video.c 的 stream walk/unwind）
移到 `hold/` 暂缓 —— 与 Gjorgji Rosikopulos 的 streams API 系列改同一文件同两函数
（pre-image `0852eb6f1315`），已在 2026-12-15 回信通报（`out/mail-r111-gjorgji-20261215/`）。
`v3-0001` 独立成立（他不碰 `csid_set_power()`，v7.4-rc6 上 bug 仍在），`git apply --check`
在 v7.3-rc7 / v7.4-rc6 均通过；编译门 PASS（`reports/camss-human-20261215.md` §4.1，
`reports/artifacts/camss-v3-compile-20261215/`）。

投递：`SEND.conf`（`PATCH_VERSION=3`、`PATCH_GLOB=v3-0*.patch`，根目录 = cover 0/1 + 0001 1/1）；
最早窗口 2026-12-16T00:44:42Z（family:m4-camss 距 12-14 ping 48 h）。
入口：`scripts/send-gate.sh check → request → approve → send`。
