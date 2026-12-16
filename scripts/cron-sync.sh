#!/usr/bin/env bash
# cron-sync.sh — Automated sync for use in crontab.
# Pulls latest changes and runs the sync script.
# Cron does not load the shell profile, so the crontab line must set DJAUNT_SRC_DIR:
#   0 * * * * DJAUNT_SRC_DIR=/path/to/src bash /path/to/src/djaunt-dot-agents/scripts/cron-sync.sh

set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
LOG_FILE="$REPO_ROOT/.agents/logs/sync.log"

mkdir -p "$(dirname "$LOG_FILE")"

exec > >(awk '{ print strftime("[%Y-%m-%d %H:%M:%S]"), $0 }' >> "$LOG_FILE") 2>&1

echo "Starting automated sync..."

if [ -z "${DJAUNT_SRC_DIR:-}" ]; then
    echo "Error: DJAUNT_SRC_DIR is not set. Set it in the crontab line."
    exit 1
fi

cd "$REPO_ROOT"

# Ensure we are on main
git checkout main

# Pull latest changes
if git pull origin main; then
    echo "Successfully pulled latest changes."
else
    echo "Error: Failed to pull changes. Check SSH keys or network."
    exit 1
fi

# Run the sync script
bash scripts/sync.sh

echo "Automated sync complete."
