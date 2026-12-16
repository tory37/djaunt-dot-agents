#!/usr/bin/env bash
# lint-ledger.sh — Check the career ledger's schema and catch IDs that must never be published.
# Exit 1 on any error. Usage: bash lint-ledger.sh [ledger.md]

set -euo pipefail

LEDGER="${1:-${DJAUNT_SRC_DIR:?DJAUNT_SRC_DIR is not set}/djaunt-work-main/people/tory/resume/career-ledger.md}"
[ -f "$LEDGER" ] || { echo "ledger not found: $LEDGER" >&2; exit 1; }

awk '
function fail(msg) { printf "%s:%d: %s\n", FILENAME, NR, msg; error_count++ }
function is_date(d) { return d ~ /^[0-9]{4}(-[0-9]{2}(-[0-9]{2})?)?$/ }
function is_span(s,   parts, n) {
    n = split(s, parts, "/")
    if (n == 1) return is_date(parts[1])
    return n == 2 && is_date(parts[1]) && (is_date(parts[2]) || parts[2] == "present")
}
function close_entry() {
    if (entry_name != "" && key_index <= key_count) fail("entry \"" entry_name "\" is missing key: " keys[key_index])
    if (entry_name != "" && pending_evidence) fail("evidence line has no did: or tech:")
}
BEGIN {
    key_count = split("aliases level first_used last_used source related evidence", keys, " ")
    split("Used Working Proficient Expert", level_list, " ")
    for (i in level_list) is_level[level_list[i]] = 1
}
/[A-Z][A-Z0-9]+-[0-9]+/ { fail("looks like a ticket key; never publish one") }
/[0-9a-f]{32}|[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/ && !in_sessions { fail("looks like an internal ID; never publish one") }
/^## / { close_entry(); entry_name = ""; in_sessions = ($0 == "## Ingested sessions"); next }
/^### / { close_entry(); entry_name = substr($0, 5); key_index = 1; pending_evidence = 0; next }
in_sessions && /^- / {
    if ($0 !~ /^- [0-9]{4}-[0-9]{2}-[0-9]{2} \| [^|]+ \| [^|]+ \| (changed|no change)$/)
        fail("ingested session line must be: - YYYY-MM-DD | <session-id> | <project> | changed|no change")
    next
}
entry_name != "" && /^- [a-z_]+:/ {
    key = $2; sub(/:$/, "", key)
    value = $0; sub(/^- [a-z_]+: ?/, "", value)
    if (key_index > key_count || key != keys[key_index]) { fail("expected key \"" keys[key_index] "\", got \"" key "\""); next }
    key_index++
    if (key == "level" && !(value in is_level)) fail("level must be Used, Working, Proficient, or Expert")
    if ((key == "first_used" || key == "last_used") && value != "" && !is_date(value)) fail(key " must be YYYY, YYYY-MM, or YYYY-MM-DD")
    if (key == "source" && value != "resume" && value != "session") fail("source must be resume or session")
    next
}
entry_name != "" && /^  - / {
    if (pending_evidence) fail("evidence line has no did: or tech:")
    line = substr($0, 5)
    if (line !~ /^[^|]+ \| L:[A-Za-z]+ \| scope:(self|team|cross-team|org) \| employer:.+$/) { fail("evidence header must be: <date> | L:<level> | scope:<scope> | employer:<name>"); next }
    split(line, fields, / \| /)
    if (!is_span(fields[1])) fail("evidence date must be a date or start/end span")
    if (!(substr(fields[2], 3) in is_level)) fail("evidence level must be Used, Working, Proficient, or Expert")
    pending_evidence = 1; has_did = 0; has_tech = 0
    next
}
entry_name != "" && /^    - (did|tech|result|scale):/ {
    if ($0 ~ /^    - did:/) has_did = 1
    if ($0 ~ /^    - tech:/) has_tech = 1
    if (has_did && has_tech) pending_evidence = 0
    next
}
END {
    close_entry()
    if (error_count) { printf "%d error(s)\n", error_count; exit 1 }
    print "ledger OK"
}
' "$LEDGER"
