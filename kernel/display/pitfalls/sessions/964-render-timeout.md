# #964 定点结束渲染不能把 timeout 的 124 当作成功

宿主 x86-64 以同样的 `timeout -k 2 3 sleep 9` 在期限前向监控器发 TERM，GNU coreutils 9.7 返回 143，uutils 0.10.0 返回 124。加 `--preserve-status` 分别为 143、15。让 GNU 自身计时到点则返回 124。不能仅靠命令名、进程活过一分钟或返回 124 区分主动停、窗口超时和渲染卡住。

[D02 采集器](../../scripts/d02-render-capture.sh)先核 GNU 实现；对自己的直接子监控进程发 TERM，须在此之前已取得同客户端七次 GPU 读数、六段都增长。核发信返回、wait 143 和负载 PID 消失；124、提前退出 0、失联和缺证一律不收。[隔离回归](../../scripts/test-d02-render.py)含一秒真超时和早退，[宿主负对照](../../scripts/test-d02-render-headless.sh)中连软件渲染也能定点退出 143。目标根上的同样行为未证实。
