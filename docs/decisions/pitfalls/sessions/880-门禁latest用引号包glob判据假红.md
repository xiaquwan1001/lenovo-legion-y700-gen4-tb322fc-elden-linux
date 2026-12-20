## #880 门禁里 `ls -1t "$glob"` 加了引号 ⇒ glob 不展开 ⇒「产物在盘也判缺报告」（判据假红）

**日期**：2026-12-09（第六十九轮 L0 收口时自查发现并当轮修掉）
**类别**：门禁实现 / shell 语义 / 判据可信度

## 事实

- `.pi/plans/2026-12-09-第六十九轮/gate.sh` 首版辅助函数

  ```
  latest() { ls -1t "$1" 2>/dev/null | head -1; }     # ← 引号把 glob 变成字面量
  ```

  调用 `latest 'reports/limbus-verdict-r69-*.md'` 时 `ls` 收到的是字面串 ⇒ 恒空 ⇒ 虽然
  `reports/limbus-verdict-r69-20261209.md`（17.5 KB）已经在盘，门仍报
  `FAIL 缺 reports/limbus-verdict-r69-*.md`。

- 修法 = `latest() { local pat=$1; ls -1t $pat …; }`（故意不加引号，要 shell 展开 glob）；修后同一 lane 由
  2 FAIL 变 9 PASS。

- 同族第二个：`--all` 里 lane c 用 `reports/droidloom-*-r69-*.md` 取「最新一篇」，而 lane e 的
  `reports/droidloom-rotation-r69-*.md` 时间更晚 ⇒ **c 的判据被 e 的报告接走**（2 条判据假红）。修法 = 每个 lane
  只认**显式文件名**（`*-upstream-follow-*` / `*-rotation-criteria-*`），不用族通配。

## 判据

- 阴性对照：在被判「缺产物」的 lane 上 `ls` 该 glob ⇒ 有文件即门错。
- 硬线：**lane 门禁不许跨 lane 用同一 glob 找自己的产物**；通配只在同 lane 内唯一时允许。

## 教训

门报红先核「判据能不能读到产物」（同 `PITFALLS #872`「子门没执行也计绿」的反面），
门自己出错时会把好产物判死，比漏判更贵。
