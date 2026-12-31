# B3-H · Q6APM static GPR source port

**1 unsigned [draft](0001-ASoC-qcom-qdsp6-q6apm-use-the-registered-GPR-source-port.patch),
1 line in `q6apm.c`, 3/3 replay orders, 6/6 modeled routes, 0 builds, 0 DSP runs.**
The new assignment makes the request's return address match the local
service registration. It does not select a board's service numbers.

## Scope and duplicate check · 2026-12-31 UTC

Target `f69035c81d74357401522b7e4275fa6d7f482a85`; comparison only:
vk216 `69c52fc0380212b626d5ee5d3fe4b1ee96a75790`. Inspected explicit Git
objects for QDSP6, the APR/GPR router, headers, bindings and sample DTS
sources. Compared the [downstream review](../../../upstream/reports/vk216-downstream-review-20261231.md),
[old global-port patch](../../patches/0005-q6apm-gpr-downstream-client-ports.patch),
[H03 report](../../../build/reports/artifacts/daily-elden-20261230T044140Z/H03/result.md),
[H03 model](../../../build/reports/artifacts/daily-elden-20261230T044140Z/H03/route-check.py.txt)
and [B1-B](../q6apm-errors-b1-20261231/README.md). The assignment is in
vk216, not in the target or B1-B. No global setter, new export, allocator
change, error handling, graph lifetime change, widgets or DTS in this draft.
No live lore, Patchwork or maintainer-tree search; recheck before submission.

## Why this sender

Line references use the unpatched target, relative to `sound/soc/qcom/qdsp6/`
unless qualified.

- `drivers/soc/qcom/apr.c:412–489,527–572,614` takes the child `reg` as
  `svc_id`, sets `svc.id` and reserves exactly that key in the router's
  `svcs_idr` before `device_add()`. The parent supplies the domain.
  The bus installs the callback before probe (354–375). `apm_probe()`
  saves `apm->gdev` before the initial state query (`q6apm.c:883–914`).
- `audioreach.c:244–307` initializes APPS as source domain, local port
  `GPR_APM_MODULE_IID` (1) and remote port `APM_MODULE_INSTANCE_ID` (1).
  Only the local port needs to follow the live device. The existing
  `audioreach_gpr_dest_domain()` still selects `gdev->domain_id` or ADSP
  (2) as fallback (`audioreach.h:1005–1008`). No token or payload change.
- All 18 static calls reach `q6apm_send_cmd_sync()` at `q6apm.c:32–41`:
  GRAPH_OPEN, graph management, GET_SPF_STATE, shared memory map/unmap
  (92, 123, 152, 257, 355) and 13 SET_CFG sites in `audioreach.c:648–1579`.
  The wrapper passes a device and NULL port. `audioreach.c:577–621` and
  `apr.c:133–153` send the header as supplied. RX looks up `hdr->dest_port`
  (`apr.c:311–323`); a missing key or a different service cannot deliver
  the expected reply to `apm_callback()` (`q6apm.c:945–1030`). The wait
  can expire after `5 * HZ`.
- Dynamic graph ports share the IDR but allocate in `[0x10000000, 0x20000000)`
  (`apr.c:24–25,97–131`). Buffer read/write, media format, event registration,
  a module SET_CFG and EOS use `graph->port->id` via direct port sends or
  `audioreach_graph_send_cmd_sync()`, not this wrapper. Opcode alone does
  not distinguish these paths. PRM has its own sender and already uses
  `gdev->svc.id` for all three allocations with remote IID 2
  (`q6prm.c:60–62,84,128–129,160–161`). The shared transport stays intact.

## Reproduce the routing check

From this directory, run `python3 -B route-check.py` or pass a local Linux
Git repository containing both objects as its only argument. The
[script](route-check.py) applies the draft to a temporary target file,
checks the exact delta, source patterns and DTS text, then models a reply
whose destination port equals the request's source port. No compiled DTB,
firmware behavior or packet capture is inferred.

| Local APM / PRM | Target | Draft | Counterexample: hard-code 3 |
|---|---|---|---|
| 1 / 2 (target SM8650, SM8750) | 1→1 APM | 1→1 APM | 3→1 miss |
| 3 / 7 (vk216 elden) | 1→1 miss | 3→1 APM | 3→1 APM |

Arrows show request source → remote IID; the result is the **local** reply
lookup. The script also checks PRM, a sample dynamic ID and AMDB ownership.
A separate temporary mutation replacing the new RHS with literal `3`
failed the exact-delta assertion (exit 1), as intended.

**Namespace constraint:** vk216's `sm8750-lenovo-elden.dts:2678–2714`
deletes services 1 and 2 and declares 3 and 7 under the ADSP GPR node.
The registration loop visits all children, not just available ones. The
same router cannot reserve port 3 for both APM and AMDB. On a default
router with AMDB at 3, a fixed-3 source would select AMDB rather than miss.
`include/dt-bindings/soc/qcom,gpr.h` and the target `qcom,apr-services.yaml`
describe 1/2 as APM/PRM and 3 as AMDB; the numeric `reg` range 1–13 does
not establish 3/7 as a supported GPR APM/PRM binding. That policy needs
separate review. This change assumes a live, uniquely registered service;
it does not make the global readiness pointer safe across removal or DSPs.

## Offline checks and open evidence

- Fresh target C/header copies matched `git show` byte for byte. Private
  scratch indexes only. `git apply --check`, `git apply` and `git diff --check`
  exited 0 at each step: draft alone, B1-B 1→2 then draft, draft then B1-B
  1→2. Standalone C blob `97728f6942b01a827697045d6c81cb85b5167053`.
  Both combined results matched by `cmp` (C `09dc1dfd684ad4b077d924167abddb20841d6fe7`,
  header `cc474e90f833acc782c9d5b7c4024e2049eece7b`).
- Target `scripts/checkpatch.pl --no-tree --strict --no-signoff` with its
  type, spelling and const-struct lists: 7 lines, 0 errors/warnings/checks.
  [Message style](../../../upstream/scripts/msg-style-check.py): GREEN,
  7 prose lines. AI-assisted draft only; no author attribution or sign-off,
  no DCO verification or submission approval.
- **未证实 / 未上机 / 未部署.** H03 used a different tree and earlier
  device evidence. Before submission, build the affected objects and trace
  requests and replies with both registrations: confirm source, destination,
  domain, callback and completion for state, graph and map commands. Check
  PRM and dynamic streams independently. A lookup model cannot establish
  firmware acceptance, explain every timeout or demonstrate working audio.
