#!/usr/bin/env bash
# mini-preflight — morning check of the environment before work starts.
# Prints a green, yellow or red status for each item.

set -uo pipefail

RED=$'\033[0;31m'
YELLOW=$'\033[0;33m'
GREEN=$'\033[0;32m'
NC=$'\033[0m'

ok()   { printf "  ${GREEN}✓${NC} %s\n" "$1"; }
warn() { printf "  ${YELLOW}!${NC} %s\n" "$1"; }
fail() { printf "  ${RED}✗${NC} %s\n" "$1"; failed=$((failed+1)); }

failed=0

echo "=== mini-preflight ==="
echo ""

echo "Keychain & secrets:"
if security list-keychains 2>/dev/null | grep -q login; then
    # Try to unlock
    if security unlock-keychain ~/Library/Keychains/login.keychain-db 2>/dev/null <<<""; then
        ok "Keychain unlocked (no password needed / cached)"
    else
        warn "Keychain locked — run: security unlock-keychain ~/Library/Keychains/login.keychain-db"
    fi
else
    fail "login.keychain-db not found"
fi

if [ -n "${SOPS_AGE_KEY_FILE:-}" ] && [ -f "$SOPS_AGE_KEY_FILE" ]; then
    ok "SOPS_AGE_KEY_FILE is exported and the file exists"
else
    warn "SOPS_AGE_KEY_FILE is not set (the mise sops reader will not find the key)"
fi

echo ""
echo "Auth:"
if gh auth status >/dev/null 2>&1; then
    ok "gh auth: $(gh api user --jq .login 2>/dev/null || echo ok)"
else
    fail "gh auth is not active — run: gh auth login"
fi

if command -v codex >/dev/null 2>&1; then
    _tc=$(command -v timeout 2>/dev/null || command -v gtimeout 2>/dev/null || echo "")
    if [ -n "$_tc" ] && "$_tc" 10 codex login status 2>/dev/null | grep -qi "logged in\|authenticated\|ok"; then
        ok "codex login is active"
    elif [ -z "$_tc" ] && codex login status 2>/dev/null | grep -qi "logged in\|authenticated\|ok"; then
        ok "codex login is active"
    else
        warn "codex login status is unclear or startup hangs — fix: rm ~/.codex/auth.json && codex login --device-auth"
    fi
else
    warn "codex CLI is not installed (optional, needed for /mach:codex-review)"
fi

echo ""
echo "Claude Code env:"
if [ -n "${ANTHROPIC_DEFAULT_SONNET_MODEL:-}" ] && [ -n "${ANTHROPIC_DEFAULT_OPUS_MODEL:-}" ]; then
    ok "models pinned: sonnet=$ANTHROPIC_DEFAULT_SONNET_MODEL opus=$ANTHROPIC_DEFAULT_OPUS_MODEL"
else
    warn "ANTHROPIC_DEFAULT_{SONNET,OPUS}_MODEL are not set"
fi

echo ""
echo "Tailscale & network:"
if command -v tailscale >/dev/null 2>&1; then
    if tailscale status >/dev/null 2>&1; then
        ok "tailscale up, IP: $(tailscale ip -4 2>/dev/null | head -1)"
    else
        warn "tailscale is not running"
    fi
else
    warn "tailscale CLI not found"
fi

echo ""
echo "SSH keepalive:"
if grep -rq '^[[:space:]]*ClientAliveInterval[[:space:]]' /etc/ssh/sshd_config /etc/ssh/sshd_config.d/ 2>/dev/null; then
    ok "sshd ClientAliveInterval configured (SSH drops during advisor calls prevented)"
else
    warn "sshd ClientAliveInterval is not set — SSH may drop during long advisor calls; see step 19 in mac-mini-2018.md (and ClientAliveCountMax)"
fi

echo ""
echo "Claude Code:"
if command -v claude >/dev/null 2>&1; then
    ok "claude: $(claude --version 2>/dev/null | head -1)"
else
    fail "claude not found in PATH"
fi

# --- What piled up while the operator was away (#257) ---
# Report-only: this section never changes the exit code (does not touch $failed) and
# changes nothing. Principle 9: any failure of gh or jq is a warning and the section is skipped.
report_accumulated() {
    local repo_root tc
    repo_root=$(git rev-parse --show-toplevel 2>/dev/null) || return 0  # no section outside a git repository

    echo ""
    echo "While you were away ($(basename "$repo_root")):"

    if ! command -v jq >/dev/null 2>&1; then
        warn "jq not found — section skipped"
        return 0
    fi
    # timeout: without a network gh can hang for tens of seconds, and preflight is interactive.
    # _tc from the codex block above is not reused: it is set only in its own
    # branch and would be unbound here under set -u.
    tc=$(command -v timeout 2>/dev/null || command -v gtimeout 2>/dev/null || echo "")
    _gh() {
        # 15s, longer than the 10s for codex: gh run list is much slower on a cold connection
        if [ -n "$tc" ]; then "$tc" 15 gh "$@" 2>/dev/null; else gh "$@" 2>/dev/null; fi
    }

    # --- Local parts (work offline too, so they come before the gh check) ---

    # Days since the last session, from the name of the newest session-log file (YYYY-MM-DD)
    local last_log last_date days_away
    last_log=$(find "$repo_root/session-log" -name '*.md' 2>/dev/null | sort | tail -1)
    if [ -n "$last_log" ]; then
        last_date=$(basename "$last_log" .md)
        days_away=$(jq -rn --arg d "$last_date" '((now - (($d + "T00:00:00Z") | fromdate)) / 86400 | floor)' 2>/dev/null || echo "")
        if [ -n "$days_away" ]; then
            if [ "$days_away" -gt 7 ]; then  # more than a week is a break, not a weekend
                warn "$days_away days since the last session ($last_date)"
            else
                ok "$days_away days since the last session ($last_date)"
            fi
        fi
    fi

    # Proposed ADRs with their age from the line '* Date:'. A local grep,
    # deliberately before the gh check: stale ADRs must show up offline as well
    local adr_file adr_date adr_age
    for adr_file in "$repo_root"/docs/decisions/[0-9]*.md; do
        [ -f "$adr_file" ] || continue
        if grep -q '^\* Status: proposed' "$adr_file"; then
            adr_date=$(grep -m1 '^\* Date:' "$adr_file" | sed 's/^\* Date:[[:space:]]*//')
            adr_age=$(jq -rn --arg d "$adr_date" '((now - (($d + "T00:00:00Z") | fromdate)) / 86400 | floor)' 2>/dev/null || echo "?")
            warn "proposed ADR: $(basename "$adr_file") — $adr_age days"
        fi
    done

    # --- Network parts (need gh) ---

    if ! command -v gh >/dev/null 2>&1 || ! _gh auth status >/dev/null; then
        warn "gh is unavailable — CI, issues and PRs skipped (offline mode, Principle 9)"
        return 0
    fi

    # CI: the latest run of each workflow; limit 50, so that rare scheduled runs
    # stay in the window on a busy day. Red is any finished run that is not a success
    # (failure, cancelled, timed_out, startup_failure); in-progress (conclusion == "")
    # are not red. max_by(.createdAt): do not rely on the order of gh output.
    local runs red_lines ok_lines line
    if runs=$(_gh run list --limit 50 --json workflowName,status,conclusion,createdAt) && [ -n "$runs" ]; then
        red_lines=$(echo "$runs" | jq -r 'group_by(.workflowName) | map(max_by(.createdAt)) | .[] | select(.conclusion != "success" and .conclusion != "") | "\(.workflowName): \(.conclusion) (\(.createdAt[:10]))"')
        ok_lines=$(echo "$runs" | jq -r 'group_by(.workflowName) | map(max_by(.createdAt)) | .[] | select(.conclusion == "success" or .conclusion == "") | "\(.workflowName): \(if .conclusion == "" then .status else .conclusion end) (\(.createdAt[:10]))"')
        if [ -n "$red_lines" ]; then
            while IFS= read -r line; do warn "CI: $line"; done <<<"$red_lines"
        fi
        if [ -n "$ok_lines" ]; then
            while IFS= read -r line; do ok "CI: $line"; done <<<"$ok_lines"
        fi
    else
        warn "gh run list did not answer — CI skipped"
    fi

    # Issues opened by automation (mutation weekly, deferred-review). The OR filter is in jq,
    # because several --label options of gh issue list mean AND.
    # gsub removes control characters from titles, so that a title cannot send ANSI codes to the terminal.
    local auto_issues
    if auto_issues=$(_gh issue list --state open --limit 100 --json number,title,createdAt,labels); then  # the default of 30 is too few
        echo "$auto_issues" | jq -r '.[] | select(.labels | any(.name == "type:mutation-report" or .name == "type:deferred-review")) | "#\(.number) \(.title[:60] | gsub("[[:cntrl:]]"; "")) — \((now - (.createdAt | fromdate)) / 86400 | floor) days"' \
            | while IFS= read -r line; do [ -n "$line" ] && warn "unread: $line"; done
    else
        warn "gh issue list did not answer — issues skipped"
    fi

    # Open PRs with their age (the same gsub)
    local prs
    if prs=$(_gh pr list --json number,title,createdAt); then
        echo "$prs" | jq -r '.[] | "#\(.number) \(.title[:60] | gsub("[[:cntrl:]]"; "")) — \((now - (.createdAt | fromdate)) / 86400 | floor) days"' \
            | while IFS= read -r line; do [ -n "$line" ] && warn "open PR: $line"; done
    else
        warn "gh pr list did not answer — PRs skipped"
    fi

    return 0
}
report_accumulated

echo ""
if [ $failed -eq 0 ]; then
    printf '%sReady for the session.%s\n' "$GREEN" "$NC"
    exit 0
else
    printf '%s%d blocking problem(s).%s Fix them before you start.\n' "$RED" "$failed" "$NC"
    exit 1
fi
