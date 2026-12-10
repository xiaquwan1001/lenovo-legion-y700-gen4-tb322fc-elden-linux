## #888 非交互会话里 `keyring.get_password()` 会无限阻塞 ⇒ 发信脚本静默空转（0 输出 / 0 字节 log / 邮件没发）

**日期**：2026-12-10（第七十二轮：B14 回信实发时踩到，首次 `--send` 白跑一次）
**类别**：凭据路径 / 外发工具

## 事实

- `~/.local/bin/send-mail-ustc.py` 的 `get_pw()` 先 `import keyring; keyring.get_password("smtp", …)`，
  失败才回退 `git credential fill`。本机当前**无可用会话总线**（uid 1000 有 manager 会话，但 secret service 不可用），
  `keyring.get_password` **不抛异常而是挂住**：`timeout 25 python3 -c "import keyring; …"` → **rc=124**。
- 后果 = 最坏形态的静默失败：`--send` 只打出信封（10 个收件人、8 行、纯 ASCII 全对），
  然后在取密码处阻塞；被外层 `timeout` 杀掉后 `tee` 留下 **0 字节 log**，
  `versions/send-log.tsv` 无记录、`SENT.md` 无、**但人看起来像「发过了」**（因为信封校验全绿）。
- **不是网络问题**（已验证）：`/dev/tcp/smtp.ustc.edu.cn/465` 秒通、`SMTP_SSL` + EHLO 250、
  `git credential fill` 0.014 s 返回密码。差异只在 `import keyring` 这一支。

## 发前判据（2 秒，代价 0）

```sh
timeout 10 python3 -c "import keyring; keyring.get_password('smtp','xiaqinghuan@mail.ustc.edu.cn')"; echo rc=$?
# rc=124 ⇒ 这个环境 keyring 会挂死；rc=0 ⇒ 正常
```

## 绕行（已实测发出：MID `<179686524918.952331.4912531992509984381@mail.ustc.edu.cn>`）

用一个 `sys.modules["keyring"] = None` 的包装让 `import keyring` 立刻失败 ⇒ 走 `git credential fill` 回退：

```sh
python3 -u -c 'import sys,runpy; sys.modules["keyring"]=None
sys.argv=["send-mail-ustc.py","<reply.txt>","--send"]
runpy.run_path("/home/xuqianhui/.local/bin/send-mail-ustc.py", run_name="__main__")'
```

## 纪律

- 任何**依赖 keyring/secret service** 的外发/远端命令，在非交互会话里**先跑上面那条 2 秒探针**，
  不要用 `--send` 去试；失败形态是「挂 + 空 log」，比报错更难发现。
- 见 `SENT.md`（`out/konrad-style-tuning-20261208/SENT.md` §阻塞与绕行）与全局规则 14（未登录图形会话不跑凭据路径）。
