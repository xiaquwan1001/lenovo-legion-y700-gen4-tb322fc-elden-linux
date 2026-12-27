sensor: fail pending task on SSC firmware error event (message 130)

report_received() handled messages 128, 768, 769 and 1025, but not
message 130 (SNS_STD_MSGID_SNS_STD_ERROR_EVENT). When the firmware rejects a
request with an error event (for example payload 0803 = INVALID_TYPE), no
768/1025 response arrives and open_sync() keeps waiting forever.

Decode SscErrorEvent (field 1 error) and complete the pending sensor task
with SSC_SENSOR_ERROR_FIRMWARE. Match the sensor UID, the SUID discovery UID
or an undiscovered sensor so errors during discovery are also returned.

Add mock server support for returning a firmware error on enable, plus a
test for /libssc/sensor/firmware-error.

Testing:
- host mock suite: 16 cases in 7 test binaries pass; new case
  ok 4 /libssc/sensor/firmware-error
- SM8750P (Lenovo TB322FC): forced 514 on-change request on icm4x6xa
  produces message 130 / payload 0803; open_sync returns
  "Sensor firmware error: invalid type (3)" immediately (ssccli exit -3)
  instead of hanging until timeout; a normal continuous open streams
  measurements and exits 0.

Fixes: #141
Assisted-by: pi coding agent (LLM); reviewed, tested and edited by the author.
