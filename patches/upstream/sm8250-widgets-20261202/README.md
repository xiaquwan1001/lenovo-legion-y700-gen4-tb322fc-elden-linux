# sm8250-widgets-20261202 — 独立单枚重投（Mark Brown 流程异议的落实）

> **Status: 已备料、门禁全绿，未投递**（投递须过 `SEND.sh` 的门 0/门 1 = preflight receipt + 用户二次核对批准）。
> 本轮报告 = `archive/20261219-reports-old/sm8250-widgets-standalone-20261202.md`；回信草稿 = `out/mail-20261202/re-widgets-mark-brown.txt`。

## 1. 为什么重投

2026-12-01 三枚互不相关的 binding 补丁（pcie `vdda-supply` / spmi-flash-led battery 属性 /
qcom,sm8250 `widgets`）分三次 `git send-email` 投出，却各自保留 `[PATCH n/3]` 编号、无 cover letter。
Mark Brown 回信（`<a5939937-5e59-4541-bebd-a3e0bc568365@sirena.org.uk>`，2026-12-01T14:34:35Z）：

> You've not copied me on the rest of the series so I don't know what's going on with dependencies.
> … Either copy everyone on the whole series or at least copy them on the cover letter …
> If there are no strong interdependencies then it's generally simplest to just send the patches separately

他的抱怨事实成立（三次独立 send-email + `n/3` 编号 + 无 cover）。本目录 = 走他给的「separately」那条：
**单枚、无 `n/m` 编号、自己的完整 Cc 表**。

## 2. 与历史件的关系（不改历史件）

| 件 | 路径 | 状态 |
|---|---|---|
| 原件（草案） | `patches/upstream/board-dts-conformance-20261201/0003-*.patch` | 历史件，**不动** |
| 实际投出件（2026-12-01，带 AI 披露块） | `out/mail-20261202/patches/0003-*.patch` | 历史件，**不动** |
| 本目录投出件 | `0001-dt-bindings-sound-qcom-sm8250-document-widgets.patch` | 新件 |

diff = 三处：`Subject: [PATCH 3/3]` → `[PATCH]`；Date 改本版日期；正文补一句
"The patch has no dependency on any other change, so it is sent alone."（= 独立发的理由）。
binding diff 本体与投出件**逐字节相同**。

## 3. 收件人 = get_maintainer 实查

```
$ ./scripts/get_maintainer.pl --no-git-fallback --no-rolestats --no-multiline \
      Documentation/devicetree/bindings/sound/qcom,sm8250.yaml
Srinivas Kandagatla <srini@kernel.org>, Liam Girdwood <lgirdwood@gmail.com>,
Mark Brown <broonie@kernel.org>, Rob Herring <robh@kernel.org>,
Krzysztof Kozlowski <krzk+dt@kernel.org>, Conor Dooley <conor+dt@kernel.org>,
linux-sound@vger.kernel.org, linux-arm-msm@vger.kernel.org,
devicetree@vger.kernel.org, linux-kernel@vger.kernel.org
```

（`build/elden-tree` @ `v7.4-rc3` = `aebb72744764`，2026-12-02 实跑）
⇒ To = ASoC/QCom sndcard 维护者三名；Cc = binding 维护者三名 + 四个列表。全员在 `SEND.sh` 里硬编码，
dry-run 的 `RCPT TO` 清单逐行核对（`logs/dry-run-0001-sm8250-widgets.txt`）。

## 4. 门禁

见 `archive/20261219-reports-old/sm8250-widgets-standalone-20261202.md` §3（逐门原始输出）：`git apply --check` rc=0
（v7.3.6 与 v7.4-rc3 两棵 pristine）、`dt_binding_check` rc=0、`checkpatch --strict` 0E/0W/0C、
`msg-style-check` GREEN、`send-preflight` 六门全绿（receipt
`reports/artifacts/send-preflight/sm8250-widgets-20261202-20261202T003543Z.txt`）。

## 5. 未做

- 未发送（`SEND.sh` 默认 dry-run；门 1 需 `scripts/send-approval.sh --approve`）。
- 未动 `INDEX.md` / `TASKS/README.md` / `board-dts-conformance-20261201/`。
- 回信草稿里 lore 链接是占位符，待本枚投出后替换。

## 6. 重做时的硬要求（Mark Brown `2026-12-02T17:52:28Z`，INBOX UID `1723412689`）

> 「If you do end up redoing this note that there's a description of this property in **audio-graph.yaml** that should be used.」

**约束 = 任何后续重做（包含板系列携带的 `sm8750-sndcard` binding 枚）不得自撰 `widgets` 的 description，
要用 `audio-graph.yaml` 里已有的那份措辞**（上游树实测位与现文如下，三棵树逐字一致：`build/elden-tree` @ `v7.4-rc3`、
`wt/eas-capacity-20261202`、`wt/nt36536-20261201`）：

```console
$ sed -n '29,35p' Documentation/devicetree/bindings/sound/audio-graph.yaml
  widgets:
    description: |
      User specified audio sound widgets.
      Each entry is a pair of strings, the first being the type of
      widget ("Microphone", "Line", "Headphone", "Speaker"), the
      second being the machine specific name for the widget.
    $ref: /schemas/types.yaml#/definitions/non-unique-string-array
```

**与本目录已投那枚的差异（重做时必须改掉）**：本目录 `0001-*.patch` 的 binding 行是
`description: User specified audio sound widgets.`（单行，照 `qcom,apq8016-sbc-sndcard.yaml:51-53` 的写法）
⇒ 重做时换成上面那份多行块（literal block scalar，含「pair of strings」的解释），`$ref` 仍用 `non-unique-string-array`。
重做前用同一条 `sed` 命令对当时基线重取一次（防上游改字）。

**不需回信**：该补丁已被 Srini NAK 且我方 `15:18:39Z` 已投撤回（Sent Items UID `1723786607`）；
本轮只记账。若将来要回一句「noted, will use that wording」⇒ 属外发，需用户逐字放行（`scripts/send-approval.sh` 路径）。
