---
name: djaunt-overseer
repo: tory37/djaunt-overseer
platforms: darwin linux windows
kind: vsix
requires: gh
requires-hint: see tools/README.md, section Bootstrap CLI tools (gh)
vsix-extension: djaunt.djaunt-overseer
vsix-asset: *.vsix
after-sync-windows: ext="$(ls -d "$HOME"/.vscode/extensions/djaunt.djaunt-overseer-* 2>/dev/null | sort -V | tail -n 1)"; code_exe="${LOCALAPPDATA:-}/Programs/Microsoft VS Code/Code.exe"; [ -z "$ext" ] || [ ! -f "$code_exe" ] || ELECTRON_RUN_AS_NODE=1 "$code_exe" "$ext/scripts/window-patch/windowPatch.mjs" --sync
---

# djaunt-overseer

Vertical tabs for Claude CLI sessions in VS Code. Sessions stay real terminals. It also shows the Jira tickets and PRs each session worked on (see the `overseer:track` skill).

## What sync does

1. Clones `tory37/djaunt-overseer` to `$DJAUNT_SRC_DIR/djaunt-overseer`. Fast-forwards it if it exists.
2. Reads the latest GitHub release tag.
3. Finds the VS Code CLI (`code` on PATH, or the default install folder on macOS or Windows). Compares the installed version of `djaunt.djaunt-overseer` to that tag. It downloads the `.vsix` and installs it only when they differ.
4. On Windows, puts the optional comic window patch back after a VS Code update. It runs `scripts/window-patch/windowPatch.mjs --sync` from the installed extension, so it applies the released stylesheet and not whatever the clone has checked out. It uses VS Code's own Node, so it needs no Node install. It does nothing until you turn the patch on once (see "Comic window" in the Overseer README). After it reapplies the patch, quit VS Code completely and open it again.

Reload the editor window after an update. On Windows the extension starts Claude through Git Bash (v0.0.57 or later), which sync already requires.

## Uninstall

`code --uninstall-extension djaunt.djaunt-overseer`.
