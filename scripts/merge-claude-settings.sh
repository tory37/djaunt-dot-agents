#!/usr/bin/env bash
# merge-claude-settings.sh — Merge owned keys from src/claude-settings.json into Claude Code's settings.json.
# Usage: bash scripts/merge-claude-settings.sh <settings-path> <owned-path> <state-path>
# Owned keys replace whole, except permissions: only the ask and deny rules are merged, and allow is never touched.
# <state-path> records the owned rules, so a rule dropped from source is removed on the next run.
# Prints one status word: merged <keys> | unchanged | invalid | no-tool

set -euo pipefail

SETTINGS_PATH="$1"
OWNED_PATH="$2"
STATE_PATH="$3"

if command -v jq >/dev/null 2>&1; then
    if [ -e "$SETTINGS_PATH" ] && ! jq empty "$SETTINGS_PATH" 2>/dev/null; then
        echo "invalid"
        exit 0
    fi
    [ -e "$SETTINGS_PATH" ] || echo '{}' > "$SETTINGS_PATH"
    previously_owned="$(jq -c 'if type == "object" then . else {} end' "$STATE_PATH" 2>/dev/null || echo '{}')"
    merged="$(mktemp)"
    jq --slurpfile owned "$OWNED_PATH" --argjson previouslyOwned "$previously_owned" '
        def dedupe: reduce .[] as $rule ([]; if any(.[]; . == $rule) then . else . + [$rule] end);
        ($owned[0].permissions // {}) as $ownedPermissions
        | (. + ($owned[0] | del(.permissions)))
        | (.permissions // {}) as $livePermissions
        | (reduce ("ask", "deny") as $kind ($livePermissions;
            ($ownedPermissions[$kind] // []) as $wanted
            | (($previouslyOwned[$kind] // []) - $wanted) as $dropped
            | if .[$kind] == null and ($wanted | length) == 0 then .
              else .[$kind] = (((.[$kind] // []) - $dropped) + $wanted | dedupe)
              end
          )) as $mergedPermissions
        | if has("permissions") or ($mergedPermissions | length) > 0 then .permissions = $mergedPermissions else . end
    ' "$SETTINGS_PATH" > "$merged"
    jq '{ask: (.permissions.ask // []), deny: (.permissions.deny // [])}' "$OWNED_PATH" > "$STATE_PATH"
    if cmp -s <(jq -S . "$merged") <(jq -S . "$SETTINGS_PATH"); then
        rm -f "$merged"
        echo "unchanged"
    else
        mv "$merged" "$SETTINGS_PATH"
        echo "merged $(jq -r 'keys_unsorted | join(", ")' "$OWNED_PATH")"
    fi
elif command -v node >/dev/null 2>&1; then
    [ -e "$SETTINGS_PATH" ] || echo '{}' > "$SETTINGS_PATH"
    node -e '
        const fs = require("fs");
        const [settingsPath, ownedPath, statePath] = process.argv.slice(1);
        let current;
        try { current = JSON.parse(fs.readFileSync(settingsPath, "utf8")); }
        catch (error) { console.log("invalid"); process.exit(0); }
        const owned = JSON.parse(fs.readFileSync(ownedPath, "utf8"));
        let previouslyOwned = {};
        try { previouslyOwned = JSON.parse(fs.readFileSync(statePath, "utf8")) || {}; } catch (error) {}
        const { permissions: ownedPermissions = {}, ...wholeOwnedKeys } = owned;
        const merged = { ...current, ...wholeOwnedKeys };
        const mergedPermissions = { ...(current.permissions || {}) };
        for (const kind of ["ask", "deny"]) {
            const wanted = ownedPermissions[kind] || [];
            const dropped = (previouslyOwned[kind] || []).filter((rule) => !wanted.includes(rule));
            if (mergedPermissions[kind] === undefined && wanted.length === 0) continue;
            const kept = (mergedPermissions[kind] || []).filter((rule) => !dropped.includes(rule));
            mergedPermissions[kind] = [...new Set([...kept, ...wanted])];
        }
        if ("permissions" in current || Object.keys(mergedPermissions).length > 0) merged.permissions = mergedPermissions;
        const ownedRules = { ask: ownedPermissions.ask || [], deny: ownedPermissions.deny || [] };
        fs.writeFileSync(statePath, JSON.stringify(ownedRules, null, 2) + "\n");
        if (JSON.stringify(merged) === JSON.stringify(current)) { console.log("unchanged"); process.exit(0); }
        fs.writeFileSync(settingsPath, JSON.stringify(merged, null, 2) + "\n");
        console.log("merged " + Object.keys(owned).join(", "));
    ' "$SETTINGS_PATH" "$OWNED_PATH" "$STATE_PATH"
else
    echo "no-tool"
fi
