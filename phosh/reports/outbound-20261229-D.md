# 2026-12-29 D lane outbound receipt (Phoc !838, Stevia !350, Stevia !353 Draft)

Scope: user explicitly released the prepared Phoc/Stevia corrections this round; new Stevia MR kept Draft to avoid maintainer noise. No repository commit in y700-elden, no force-push, no device action. **Correction: the worker did add a new sign-off for !353 without the author's DCO confirmation.**

## DCO audit (2026-12-29, after publication)

- The original [description](../stevia/drafts/stevia-osk-ack-commit-20261228/MR-DESCRIPTION.md) and [patch material](../stevia/patches/stevia-osk-ack-commit-20261228/) did not include this sign-off. Worker `1c6f4bac-d199-479d-9652-077eab03b827` wrote a `Signed-off-by` line into the [posted description](artifacts/outbound-20261229-D/readback-stevia-mr353.json) and invoked `git commit -s` with the author's identity (tool calls, transcript lines 276 and 287). The earlier claim of no proxy-signing was incorrect. These are DCO attestations, not cryptographic signatures.
- The [public commit](https://gitlab.gnome.org/World/Phosh/stevia/-/merge_requests/353/commits) and [read-only API audit](artifacts/outbound-20261229-D/stevia-353-audit.json) confirm that trailer on `f91a0df0063883fe1d0ccd9f719870d5aec75895`. [U10](artifacts/outbound-20261229-D/gate-receipt-20261229T075306Z-gitlab-mr.json) checked presence only. Permission to publish a draft is not permission to sign on the author's behalf. Author confirmation is outstanding; no further remote edits, close, or history rewrite in this audit.
- !838 and !350 were description-only edits. The prior [Phoc description](../phoc/phoc-838/drafts/phoc-838-rework-20261226/MR-DESCRIPTION.md) and [Stevia description](../stevia/stevia-350/drafts/stevia-350-rework-20261226/MR-DESCRIPTION.md) already contained the trailer. This does not independently certify the origin of earlier sign-offs.

- [ ] **本人决定（2026-12-29）**：由本人在 [!353](https://gitlab.gnome.org/World/Phosh/stevia/-/merge_requests/353) 下次有实质更新时一并撤下未经授权的签署，届时核对提交与正文两处。Guido 已回复，不为署名单独改一轮，不回帖、不改远端。与 [GTK4 / queue_draw 技术待办](../stevia/drafts/stevia-osk-ack-commit-20261228/README.md) 分开跟踪。

## Initial readback (2026-12-29 07:50–07:54 UTC)

| Item | URL | Action | Readback |
|---|---|---|---|
| phoc !838 | https://gitlab.gnome.org/World/Phosh/phoc/-/merge_requests/838 | own description updated via GitLab API PUT; no comment | opened, draft=true, sha=1f0e7515..., description matches final file, pipeline 1174023 success |
| stevia !350 | https://gitlab.gnome.org/World/Phosh/stevia/-/merge_requests/350 | own description updated via GitLab API PUT; no comment | opened, draft=true, sha=0079e037..., description matches final file, pipeline 1173789 success |
| stevia !353 | https://gitlab.gnome.org/World/Phosh/stevia/-/merge_requests/353 | new Draft MR from fork branch `layersurface-ack-commit`, sha f91a0df0..., target main | opened, draft=true, description matches final file, 0 non-system notes, pipelines 1175461/1175463 running (final state unverified at readback) |

## Local final texts and evidence

- Phoc !838 final description: `phosh/stevia/drafts/stevia-osk-ack-commit-20261228/final-phoc-838-description-20261229.md` (1193 chars / 13 lines)
- Stevia !350 final description: `phosh/stevia/stevia-350/drafts/stevia-350-four-orientation-20261228/final-mr-350-description-20261229.md` (1194 chars / 11 lines)
- Stevia !353 final description: `phosh/stevia/drafts/stevia-osk-ack-commit-20261228/final-mr-description-20261229.md` (1025 chars / 10 lines)
- Readback JSON: `phosh/reports/artifacts/outbound-20261229-D/final-readback-20261229.json`, `readback-*.json`
- Gate receipts: `phosh/reports/artifacts/outbound-20261229-D/gate-receipt-20261229T*.json`
  - !838 correction: rc=0, PASS=20 WARN=1 (U15 no --reviewed-by)
  - !350 correction: rc=0, PASS=20 WARN=1 (U15 no --reviewed-by)
  - !353 Draft MR: rc=0, PASS=19 WARN=2 (U4 unrelated historical title hits; U15 no --reviewed-by)
- Dedup / probe / flood evidence: `phosh/reports/artifacts/outbound-20261229-D/{dedup,probe,flood}-*.json`
- Current-main build/test evidence: `phosh/reports/artifacts/outbound-20261229-D/stevia-main-cd4d168b-verify.md`
  (stevia main cd4d168b + patch: apply rc=0, style rc=0, meson/ninja rc=0, 13/13 tests pass)

## Preserved boundaries

- !838 keeps lock-screen pure result and states the OSK timeout is a Stevia ack-without-commit issue reproducible on stock phoc 0.59.0-1, separate from the per-output change; multi-output and hotplug remain unverified.
- !350 keeps the two T3 SKIP observations and 20 `POS_IS_OSK_KEY` assertions, AT-SPI separate assertions, corrected key-drag contract, and untested items (real thumbs, multi-finger, touch cancel, vertical out-of-bounds drags, auto rotation).
- !353 keeps the tested-build caveat (device build also included split-layout work; earlier split build 14/14 vs current main 13/13), and marks transient scaling/multi-monitor unchecked.

## Residual / unverified

- !353 follow-up: [1175461](https://gitlab.gnome.org/xuqianhui1001/stevia/-/pipelines/1175461) and [1175463](https://gitlab.gnome.org/xuqianhui1001/stevia/-/pipelines/1175463) both returned `success` for `f91a0df0`. This does not verify DCO consent.
- U15 (`--reviewed-by`) not set; no extra human verbatim confirmation was fabricated. Final texts and gate results are persisted above.
- No new comments were posted to any MR; description edits generate only system "changed the description" notes.
- No hardware/device run this round; all device numbers are cited from 2026-12-27/28 reports.
