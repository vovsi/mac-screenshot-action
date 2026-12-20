# mac-screenshot-action

A shortcut on Apple Watch takes a screenshot on the Mac and shows it on the watch right away.

## Components

- `bin/mac-shot.sh [out.jpg]` takes the screenshot (`screencapture`) and writes a JPEG downscaled to `MACSHOT_MAX_SIDE` px (default 1600). With `MACSHOT_PHOTOS=1` it also imports the screenshot into the Photos album `Mac` and deletes the oldest items beyond `MACSHOT_KEEP` (default 25). This needs iCloud Photos to reach the iPhone. Photos has no AppleScript delete for photos, so the script selects each item in Photos and presses Cmd+Delete. It sends the keys only when Photos is the frontmost app and has a window. Deleted items go to "Recently Deleted".
- `bin/server.py` is an HTTP trigger: `GET /shot?token=...` on port 8799 returns `image/jpeg`.
- `install.sh` generates the token in `~/.config/macshot/token` and installs the LaunchAgent `local.macshot`, which starts at login.

## Install

```bash
./install.sh
```

Grant `Python.app` (`/Library/Developer/CommandLineTools/Library/Frameworks/Python3.framework/Versions/3.9/Resources/Python.app`) these permissions:

- System Settings → Privacy & Security → **Screen & System Audio Recording**
- System Settings → Privacy & Security → **Accessibility** (needed for the cleanup keystrokes)
- On the first run, allow access to **Photos** and **System Events** (Automation prompts).

Then restart the agent:

```bash
launchctl kickstart -k gui/$(id -u)/local.macshot
```

## Apple Watch shortcut

1. On iPhone, in Shortcuts, create a shortcut with the action **Get Contents of URL**: `http://<Mac IP>:8799/shot?token=<token>`.
2. Add **Quick Look** after it, to show the image.
3. In the shortcut details, turn on **Show on Apple Watch**.

The Mac IP is printed by `install.sh`. Reserve it in the router's DHCP settings. Outside the home network you need a VPN such as Tailscale.

## Logs

`/tmp/macshot.log`
