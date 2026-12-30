Release 68 lets an app keep running while its window is hidden, so a game on another Hyprland workspace keeps going. The choice is per app and will be a switch in Droidloom's own window. Until that window is published, list the packages in the file Droidloom reads (the presenter follows changes at once):

```sh
echo '{"packages": ["PACKAGE.NAME"]}' | sudo tee /var/lib/droidloom/users/$(id -u)/keep-running-v1.json
```

On Denial, minimizing a window or locking the screen still stops the app, as before. Droidloom release 68 (0.1.0-68) is out; `pacman -Syu` (or your distribution's update) brings it.
