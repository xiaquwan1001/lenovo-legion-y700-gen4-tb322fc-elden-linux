The on-change request was intentional: I sent message 514 to a continuous sensor to make the firmware reject it and exercise the unhandled error path. The accelerometer is continuous; I am not claiming it supports on-change.

The bug is that message 130 (SNS_STD_MSGID_SNS_STD_ERROR_EVENT) has no branch in report_received() (src/libssc-sensor.c:277), so open_sync() waits forever whenever the firmware rejects a request. With a patch that decodes SscErrorEvent and fails the pending task with SSC_SENSOR_ERROR_FIRMWARE, open_sync() returns:

Unable to open accelerometer sensor: Sensor firmware error: invalid type (3)

Tested on SM8750P (Lenovo TB322FC) with libssc 0.4.4: forcing the 514 request for icm4x6xa produces message 130 / payload 0803, open_sync now returns immediately (ssccli exit -3) instead of hanging until timeout (rc=124). A normal continuous open still streams measurements and exits 0. The mock-server test /libssc/sensor/firmware-error passes (ok 4 in tests-general). Patch and test are in the PR.

Assisted-by: pi coding agent (LLM); reviewed, tested and edited by the author.
