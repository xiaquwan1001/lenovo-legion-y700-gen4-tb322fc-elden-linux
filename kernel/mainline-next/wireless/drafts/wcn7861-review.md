# WCN7861 on SM8750: four questions for subsystem review

Internal outline, not a submission or a request to repost Bluetooth v6.
The [comparison](../../../upstream/reports/artifacts/vk216-p12-20261231/p2-e/README.md) uses mainline f69035c81d74 and Elden vk216. The MTP board places its WLAN endpoint under pcieport0 and Bluetooth under uart14. That is a precedent for board placement, not proof that the WCN7850 sequence boots a WCN7861. Keep the board changes separate from each driver change.

## Power sequencing and regulator bindings

Can we describe the two enable lines and the shared rails independently of the mechanism that programs the WLAN power-domain controller? The [old timing change](../../../wifi-bt/drafts/m3-6-2026-10-13/0002-power-sequencing-pwrseq-qcom-wcn-add-WCN7861-PMU-sup.patch) does not program it. Avoid making literal firmware messages a DT ABI. Identify who owns the initial votes before either consumer is exposed, and who can update them after WLAN target discovery.

Two pins can feed one rail. In a [host test](../reports/artifacts/wcn7861-20270101/results.txt) the downstream helper takes separate wake and sleep maxima. With two mapped pins and one unknown pin it warns and still returns success. When the second send fails, it returns the error without sending a compensating message. Which pins are mandatory, and how should a provider confirm or recover a partial update without disrupting the other radio? The stub knows nothing about the rail state.

## PCI and PHY

Review the [110e endpoint match](../../../wifi-bt/patches/daily-elden-20261230T044140Z/H04/0001-wcn7861-peach.patch#L2131-L2146) independently of the ath12k PCI ID. Can the existing WLAN power-control callbacks handle this endpoint once the sequencer is available? Check deferred probe and the first enumeration after power removal. Keep the 1107 case as a control. Verify the root-port supply description against the board before extending the binding.

Review suspend separately. Compare the retained link with a powered-down PHY and a forced shutdown; record both domain states and actual traffic after resume. Do not infer retention from a wake-path flag.

## ath12k Wi-Fi 7

What interface should pass voltage requirements from the target capability response to the power provider? A PCI ID alone would let the driver claim hardware without a working upload path. Restrict the initial hardware support to major 2; exercise DMA, the four MSI users and a cold MHI start without a userspace rebind.

Test missing OL-CPR data, a rejected vote, a failed upload followed by a queued ready event, and a fresh session. Establish whether the [TME-L exception](../../../wifi-bt/patches/daily-elden-20261230T044140Z/H04/0001-wcn7861-peach.patch#L1493-L1513) for response error 0x53 is specific to this firmware. Keep board-data lookup changes and association workarounds out of this comparison.

## Bluetooth and DT

The [v6 example](../../../dts/drafts/wcn7861-bt-v6-20261215/0001-dt-bindings-bluetooth-qcom-wcn7850-bt-add-WCN7861-fallback.patch#L76-L87) supplies both firmware names at 3.2 Mbaud. The [downstream guard](../../../wifi-bt/patches/daily-elden-20261230T044140Z/H04/0001-wcn7861-peach.patch#L892-L915) rejects that speed before power acquisition on the exact match. It says nothing about the speed limits of other boards. Can the fallback path bring up this controller from power-off without earlier peripheral initialization? Is 8 Mbaud a hardware requirement or a constraint of the current implementation?

Before proposing a binding change, compare fallback and exact-match traces on the same firmware and power sequence. Capture the actual UART rate, peripheral arbitration, activation, version read, both setup passes where applicable, and data after reconnect. Preserve deferred probe. A schema check, successful file selection or an HCI device entry is not evidence of an operational controller.
