Release 68 brings host webcams to desktops. Without braun, Droidloom's device service asks the xdg-desktop-portal Camera portal for access and streams the webcam from PipeWire (BGRx, NV12, I420, YUY2, UYVY and MJPEG), up to 1920x1080; cameras can be plugged in and out while Android runs. Droidloom release 68 (0.1.0-68) is out; `pacman -Syu` (or your distribution's update) brings it.

Webcams are off until you turn them on. Droidloom's own window will have the switch; until it is published, write the file it uses:

```sh
mkdir -p ~/.config/droidloom
echo '{"webcams": true}' > ~/.config/droidloom/camera-v1.json
```

Droidloom picks it up within a few seconds; Android's camera permission still decides per app.
