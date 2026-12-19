## #821 `comm` 截断 15 字符：`grep -cx phosh-osk-stev` 恒 0 ⇒ 判据空转（两个 OSK 启动者也判绿）

- 事实（2026-12-02 实测，门禁 `scripts/doctor/43-desktop-baseline.py` 首版自带的假绿）：
  OSK 真进程名是 `phosh-osk-stevia`，`/proc/<pid>/comm` 被内核截到 **15 字符** ⇒ `phosh-osk-stevi`。
  于是 14 字符的精确匹配 `ps -eo comm | grep -cx phosh-osk-stev` **任何时刻都返回 0**：
  ```console
  # 设备上 pid 2889 明明在跑：
  $ ps -eo comm | grep -cx phosh-osk-stev      # 0   ← 判据空转
  $ ps -eo comm | grep -cE '^phosh-osk-stev'   # 1   ← 正确
  ```
  这条写法在 `TASKS/next/T88.md` §4、`PITFALLS #818` 与迁移报告里都被当成「判进程的唯一口径」，
  意味着自 2026-11-29 起所有引用它的验收（OSK 单启动者 / 撞名复发检查）都是**空转**：
  即使 `PITFALLS #818` 那个「两个启动者撞名致会话重启」的 bug 复发，判据也照样输出 `[ok] 0`。
- 判据（写死，别再手打）：
  - 计数：`ps -eo comm | grep -cE '^phosh-osk-stev'`（前缀匹配）；要证据就把 `pid ppid comm` 一起打出来。
  - 别看 `comm` 判断"是不是同一个程序"：任何 >15 字符的进程名都会被截断（`gnome-session-b`、`phosh-osk-stevi`…）；
    跨 15 字符边界比较时用 `/proc/<pid>/cmdline`（`ps -eo args`）或 `grep -cE '^前缀'`。
- 一般化：**判据里出现"精确匹配一个可能 >15 字符的进程名"就该先跑一次阳性对照**——
  在已知该进程在跑的时刻执行判据，若仍为 0，说明判据坏了而不是进程没跑。
  阴性对照（进程不在时确实 0）不能替代这一条（两者都会给 0）。
- 修法落地：门禁改成前缀匹配 + 新增 `@@OSKNAMES` 证据段 + 「两个启动者必 FAIL」用例（`--selftest` 9/9）；
  `TASKS/next/T88.md` 不变量行同步改口径。`archive/20261219-reports-old/desktop-baseline-gate-20261202.md` §9 有复跑原文。
