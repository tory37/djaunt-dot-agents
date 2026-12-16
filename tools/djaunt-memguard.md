---
name: djaunt-memguard
repo: tory37/djaunt-memguard
platforms: darwin linux
kind: command
requires: swiftc
requires-linux: python3
requires-hint: run xcode-select --install, then re-run sync
requires-hint-linux: install python3, then re-run sync
check: launchctl list | grep -q com.djaunt.memguard
check-linux: systemctl --user is-active --quiet djaunt-memguard.service
install: mac/bin/djt-memguard install
install-linux: linux/bin/djt-memguard install
note-darwin: passwordless purge is opt-in: djt-memguard install-sudoers
---

# djaunt-memguard

Early warning and safe relief for memory exhaustion on macOS and Linux. It warns before the macOS "your system has run out of application memory" dialog appears, or before a Linux desktop freezes. On macOS it runs as a launch agent with a CLI and a menu bar app. On Linux it runs as a systemd user service with a CLI and desktop alerts.

## What sync does

1. Clones `tory37/djaunt-memguard` to `$DJAUNT_SRC_DIR/djaunt-memguard`. Fast-forwards it if it exists.
2. On macOS, runs `mac/bin/djt-memguard install` when the repo's HEAD changed or the launch agent `com.djaunt.memguard` is not loaded. Needs `swiftc` (Xcode command line tools).
3. On Linux, runs `linux/bin/djt-memguard install` when the repo's HEAD changed or the user service `djaunt-memguard.service` is not active. Needs `python3`. It also links `~/.local/bin/djt-memguard`.

## Last-resort stop (Linux)

At the brink of a lock-up, the Linux daemon stops one thing on its own, such as Gradle or a leaking dev server. It then shows an alert that says what it stopped and why. It never stops the desktop, terminals, or claude sessions. It is on by default, also while alerts are paused. To turn it off, put `ENABLE_EMERGENCY_STOP=0` in `~/.djaunt/memguard/config.env` and restart `djaunt-memguard.service`.

## Opt-in (macOS)

Passwordless memory purge needs a sudoers rule. Sync does not add it. Run `djt-memguard install-sudoers` yourself.

## Uninstall

Run `bin/djt-memguard uninstall` in the repo.
