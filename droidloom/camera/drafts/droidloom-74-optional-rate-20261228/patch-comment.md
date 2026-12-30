[Patches (ZIP)](https://gist.github.com/xiaquwan1001/0751d25825fe1ef996780dffeb896086/archive/5b21b7f66e4b69abe5458c6a2b8d00e259dcae17.zip) for 268b2283. Same grant, cell restarted each time:

| Broker | Cameras | Facing |
| --- | ---: | --- |
| Release 74 | 0 | — |
| 0001 | 2 | Front / Front |
| 0001 + 0002 | 2 | Back / Front |

[0001](https://gist.githubusercontent.com/xiaquwan1001/0751d25825fe1ef996780dffeb896086/raw/8c4e494c9661c22c970c6a35c975db9bea556d41/0001-webcam-allow-missing-raw-framerate.patch) keeps raw modes missing a rate. 30/1 sets the ranking, preferred rate and ceiling, not measured FPS. It can outrank a known slower mode. Would you rank unknown rates separately? Zero rates and rate-less MJPEG still fail.

[0002](https://gist.githubusercontent.com/xiaquwan1001/0751d25825fe1ef996780dffeb896086/raw/e1b5999bb849f06a55370b5a60a9de7a2b49b443/0002-webcam-read-location-from-node-info.patch) reads `api.libcamera.location` from node info only if absent from the registry.

Camera2 preview and 640×480 JPEG capture/decoding passed six times per lens with both. On the last four captures, the PipeWire source matched the requested facing.

Assisted-by: pi coding agent (LLM)
