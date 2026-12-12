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
note: passwordless purge is opt-in: djt-memguard install-sudoers
note-linux: the kernel thrash guard is opt-in: djt-memguard install-thrash-guard
---

# djaunt-memguard

Early warning and safe relief for memory exhaustion on macOS and Linux. It warns before the macOS "your system has run out of application memory" dialog appears, or before a Linux desktop freezes. On macOS it runs as a launch agent with a CLI and a menu bar app. On Linux it runs as a systemd user service with a CLI and desktop alerts.

## What sync does

1. Clones `tory37/djaunt-memguard` to `~/src/djaunt-memguard`. Fast-forwards it if it exists.
2. On macOS, runs `mac/bin/djt-memguard install` when the repo's HEAD changed or the launch agent `com.djaunt.memguard` is not loaded. Needs `swiftc` (Xcode command line tools).
3. On Linux, runs `linux/bin/djt-memguard install` when the repo's HEAD changed or the user service `djaunt-memguard.service` is not active. Needs `python3`. It also links `~/.local/bin/djt-memguard`.

## Opt-in

Sync adds neither of these. Run the one you want yourself.

- macOS: passwordless memory purge needs a sudoers rule. Run `djt-memguard install-sudoers`.
- Linux: the thrash guard makes the kernel OOM-kill a process instead of freezing. It needs sudo. Run `djt-memguard install-thrash-guard`.

## Uninstall

Run `bin/djt-memguard uninstall` in the repo.
