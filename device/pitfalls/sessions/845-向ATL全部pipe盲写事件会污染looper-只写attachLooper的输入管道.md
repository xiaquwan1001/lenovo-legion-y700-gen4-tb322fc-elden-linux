# #845 向 ATL 的全部 pipe 盲写事件 ⇒ 污染 looper/命令管道、造出「热循环 + 反复 attach」的假象

> 发现：2026-12-05 第二十五轮 lane a（`reports/atl-input-r25-20261205.md` §2）。

## 现象

用「遍历 `/proc/<pid>/fd`，把所有 pipe 写端都写一遍」的方式注入输入事件后：

- App 在 40 s 内调用 `AInputQueue_attachLooper` **60–176 次**（每次新建一对 pipe、每次 `g_signal_connect` 再挂一个 handler），
  fd 号一路涨到 285；`epoll_wait` 恒返回旧 fd 可读、App 却 `read()` 最新 fd 得 `EAGAIN` ⇒ 热循环。
- 这些「异常」看着像 ATL 的 bug，其实是乌龙的注入写进了 **ALooper 的 wake pipe / 命令管道**（协议是 8 B eventfd 计数或命令结构），
  写 24 B 事件等于往里灌垃圾命令（App 会按垃圾命令反复做 INPUT_CHANGED）。

## 判据

- 干净运行里 `attachLooper` **只出现 1 次**，输入管道就一对：日志 `[atl-input] attachLooper pipe r=<R> w=<W>`；
  只往 `w=<W>` 写 `sizeof(struct AInputEvent)` 字节，`getEvent read=24` 即命中。
- 写 20 B（`<ddi` 不含 4 B 对齐 padding）⇒ `read(104,…,24)=20` ⇒ `getEvent` 判短读丢弃（看起来像「App 不理事件」）。

## 规则

- 注入只认 `attachLooper` 打印的写端（或 epoll 里 `data=` 对应的那个 fd），**不要扫全表盲写**。
- 结构体写入用 `sizeof`/显式补 padding（本结构 24 B = `<ddi4x`）。
- 看到「attach 反复发生 / fd 暴涨」先怀疑自己污染了 looper 管道，别急着改 ATL。
