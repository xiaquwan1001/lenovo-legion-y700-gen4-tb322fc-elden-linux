# #901 `out/mail-*/ping-*.txt` 草稿不能直接喂 `send-mail-ustc.py`（首个空行在元数据块里）

- **症状**：`send-mail-ustc.py out/mail-20261209/ping-06-m6-dsi-phy.txt` 报 `缺少 To: 或 Subject:`，rc=1；
  看起来像脚本坏了。
- **成因**：这批 ping 草稿的**首块是给人看的元数据**（第一个空行在第 10 行），`raw.partition("\n\n")` 取不到真头；
  正文之后还有第三条 `====` 隔开的 `§FACTS/§GATES/§RISK`（中文），不截掉会把中文塞进信里。
- **修法**：用 `out/mail-r76/build-envelope.py` 从草稿拆信封（草稿零改动）→ 40 行/1530 B/纯 ASCII，
  `In-Reply-To` 保留、收件人 11 个；再用 `send-mail-ustc.py <envelope>` dry-run 验。
- **判据**：发前必须 `send-mail-ustc.py <件>`（不带 `--send`）看到完整头 + `收件人合计` 正确。
