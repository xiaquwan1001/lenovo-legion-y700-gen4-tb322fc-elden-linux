# LANE P2 · 文档下沉多重集（只写本表列出的文件）

- 父计划：`.pi/plans/2026-12-08-仓库重整/PLAN.md` §5；验收门 = `gate-b3.sh`（P2 段）。
- 写面：`scripts/doc-sink-verify.py`、`scripts/doctor/58-doc-sink.sh`、
  `.pi/plans/2026-12-06-第三十八轮/checks/lines_kept.py`、`.pi/plans/2026-12-07-{第四十,第四十一,第四十三}轮/checks/lines_kept.py`、
  两份 `sink_d10.py`（第四十/四十三轮，退役为 README 指针，注明「一次性搬运器，已执行，取代者 = scripts/doc-sink-verify.py」）。
- 契约：`doc-sink-verify.py --baseline FILE|--baseline-rev REV:PATH --current FILE --sink FILE [--sink ...] [--negctl] [--selftest]`；
  多重集（按出现次数）回找，缺一行即 rc=1 并打印前 10 条；`--negctl` 自造「删一行」必红；`--selftest` 全离线、临时目录、rc=0/1 断言。
- gate：`python3 scripts/doc-sink-verify.py --selftest` rc=0；`md5sum .pi/plans/*/checks/lines_kept.py | awk '{print $1}' | sort -u | wc -l` = 1；`bash scripts/doctor/58-doc-sink.sh` 无 `[FAIL]`。
- 不许改 `scripts/check-doctor.sh`（L0 统一登记）；58 门要有反作弊自检（把 doc-sink-verify.py 副本改坏必须变红）。
