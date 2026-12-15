#!/usr/bin/env bash
# test_approver.sh — Tests for codex-yolo, focused on Codex CLI permission prompt detection
#
# Usage: bash test_approver.sh
#        bash test_approver.sh -v          # verbose — show pass details
#        bash test_approver.sh <pattern>   # run only tests matching pattern

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# ── test harness ─────────────────────────────────────────────────────────────

PASS=0 FAIL=0 SKIP=0 TOTAL=0
VERBOSE="${VERBOSE:-0}"
FILTER="${1:-}"
[[ "$FILTER" == "-v" ]] && { VERBOSE=1; FILTER="${2:-}"; }

_red=$'\033[0;31m' _green=$'\033[0;32m' _yellow=$'\033[0;33m' _reset=$'\033[0m'

_print_captured_output() {
    local output_file="$1"
    [[ -s "$output_file" ]] || return 0
    echo "        captured output:"
    sed 's/^/        | /' "$output_file"
}

assert_ok() {
    local desc="$1"; shift
    local output_file
    TOTAL=$((TOTAL+1))
    if [[ -n "$FILTER" && "$desc" != *"$FILTER"* ]]; then
        SKIP=$((SKIP+1)); return 0
    fi
    output_file="$(mktemp)"
    if "$@" >"$output_file" 2>&1; then
        rm -f "$output_file"
        PASS=$((PASS+1))
        (( VERBOSE )) && echo "  ${_green}PASS${_reset} $desc"
    else
        FAIL=$((FAIL+1))
        echo "  ${_red}FAIL${_reset} $desc"
        _print_captured_output "$output_file"
        rm -f "$output_file"
    fi
}

assert_fail() {
    local desc="$1"; shift
    local output_file
    TOTAL=$((TOTAL+1))
    if [[ -n "$FILTER" && "$desc" != *"$FILTER"* ]]; then
        SKIP=$((SKIP+1)); return 0
    fi
    output_file="$(mktemp)"
    if "$@" >"$output_file" 2>&1; then
        FAIL=$((FAIL+1))
        echo "  ${_red}FAIL${_reset} $desc  (expected failure, got success)"
        _print_captured_output "$output_file"
        rm -f "$output_file"
    else
        rm -f "$output_file"
        PASS=$((PASS+1))
        (( VERBOSE )) && echo "  ${_green}PASS${_reset} $desc"
    fi
}

assert_skip() {
    local desc="$1" reason="${2:-skipped}"
    TOTAL=$((TOTAL+1))
    if [[ -n "$FILTER" && "$desc" != *"$FILTER"* ]]; then
        SKIP=$((SKIP+1)); return 0
    fi
    SKIP=$((SKIP+1))
    (( VERBOSE )) && echo "  ${_yellow}SKIP${_reset} $desc ($reason)"
}

assert_eq() {
    local desc="$1" expected="$2" actual="$3"
    TOTAL=$((TOTAL+1))
    if [[ -n "$FILTER" && "$desc" != *"$FILTER"* ]]; then
        SKIP=$((SKIP+1)); return 0
    fi
    if [[ "$expected" == "$actual" ]]; then
        PASS=$((PASS+1))
        (( VERBOSE )) && echo "  ${_green}PASS${_reset} $desc"
    else
        FAIL=$((FAIL+1))
        echo "  ${_red}FAIL${_reset} $desc"
        echo "        expected: $(printf '%q' "$expected")"
        echo "        actual:   $(printf '%q' "$actual")"
    fi
}

assert_contains() {
    local desc="$1" haystack="$2" needle="$3"
    TOTAL=$((TOTAL+1))
    if [[ -n "$FILTER" && "$desc" != *"$FILTER"* ]]; then
        SKIP=$((SKIP+1)); return 0
    fi
    if [[ "$haystack" == *"$needle"* ]]; then
        PASS=$((PASS+1))
        (( VERBOSE )) && echo "  ${_green}PASS${_reset} $desc"
    else
        FAIL=$((FAIL+1))
        echo "  ${_red}FAIL${_reset} $desc"
        echo "        missing '$needle' in output"
    fi
}

section() { echo "${_yellow}▸ $1${_reset}"; }

# ── source the units under test ──────────────────────────────────────────────

source "$SCRIPT_DIR/lib/common.sh"

# Source install-time helpers without running the installer.
eval "$(sed -n '/^command_runnable()/,/^}/p; /^node_runtime_works()/,/^}/p; /^npm_runtime_works()/,/^}/p; /^codex_cli_works()/,/^}/p; /^codex_cli_needs_install()/,/^}/p; /^codex_cli_failure_summary()/,/^}/p; /^codex_release_asset_name()/,/^}/p; /^codex_code_mode_host_asset_name()/,/^}/p; /^codex_tag_to_version()/,/^}/p; /^codex_target_tag()/,/^}/p; /^codex_target_version()/,/^}/p; /^codex_target_npm_package()/,/^}/p; /^codex_latest_stable_tag()/,/^}/p; /^install_codex_release_binary()/,/^}/p; /^git_install_dir()/,/^}/p' "$SCRIPT_DIR/install.sh")"

# Source detect_prompt, detect_elicitation and friends without running the daemon's main_loop.
eval "$(sed -n '/^declare -A /p; /^SEND_STREAK_CAP=/p; /^COOLDOWN_SECS=/p; /^PLAN_APPROVAL_TTL=/p; /^SLASH_APPROVAL_TTL=/p; /^NOTIFY_MARKER_TTL=/p; /^HIDDEN_NUDGE_MAX=/p; /^HIDDEN_BLIND_WINDOW=/p; /^[a-z][a-z_0-9]*()/,/^}/p' "$SCRIPT_DIR/lib/approver-daemon.sh")"

# Source build_agent_cmd from the launcher
eval "$(sed -n '/^codex_yolo_process_ancestors()/,/^}/p' "$SCRIPT_DIR/codex-yolo")"
eval "$(sed -n '/^codex_yolo_detect_tmux_socket()/,/^}/p' "$SCRIPT_DIR/codex-yolo")"
eval "$(sed -n '/^codex_yolo_init_tmux_socket()/,/^}/p' "$SCRIPT_DIR/codex-yolo")"
eval "$(sed -n '/^tmux_run()/,/^}/p' "$SCRIPT_DIR/codex-yolo")"
eval "$(sed -n '/^tmux_current_client()/,/^}/p' "$SCRIPT_DIR/codex-yolo")"
eval "$(sed -n '/^tmux_attach()/,/^}/p' "$SCRIPT_DIR/codex-yolo")"
eval "$(sed -n '/^codex_yolo_should_reconcile_auto_review()/,/^}/p' "$SCRIPT_DIR/codex-yolo")"
eval "$(sed -n '/^build_agent_cmd()/,/^}/p' "$SCRIPT_DIR/codex-yolo")"
eval "$(sed -n '/^build_exec_agent_cmd()/,/^}/p' "$SCRIPT_DIR/codex-yolo")"

# Source control-pane helpers without running the interactive loop.
source "$SCRIPT_DIR/lib/control-pane.sh" "" "" "standard"

section "Codex permissions default"

assert_contains "Permissions: launcher defaults to Ask for approval" \
  "$(sed -n '/local codex_permissions_policy=/p' "$SCRIPT_DIR/codex-yolo")" \
  'CODEX_YOLO_PERMISSIONS:-auto'

section "Bubblewrap prerequisites"

_installer_source="$(<"$SCRIPT_DIR/install.sh")"
assert_contains "Bubblewrap: installer checks Linux and WSL2 hosts" \
  "$_installer_source" \
  '[[ "$OS" == Linux* && "$IS_TERMUX" -eq 0 ]]'
assert_contains "Bubblewrap: installer installs the distribution package" \
  "$_installer_source" \
  'install_pkg bubblewrap'
assert_contains "Bubblewrap: installer links the official prerequisites" \
  "$_installer_source" \
  'https://learn.chatgpt.com/docs/sandboxing?surface=app#app-prerequisites'

assert_eq "Code Mode host: Linux x86_64 release asset" \
  "codex-code-mode-host-x86_64-unknown-linux-musl" \
  "$(codex_code_mode_host_asset_name Linux x86_64)"
assert_eq "Code Mode host: macOS arm64 release asset" \
  "codex-code-mode-host-aarch64-apple-darwin" \
  "$(codex_code_mode_host_asset_name Darwin arm64)"
assert_contains "Code Mode host: standalone installer downloads companion" \
  "$_installer_source" \
  'install_codex_release_code_mode_host "$(codex_tag_to_version "$tag")"'
assert_contains "Code Mode host: installer repairs older standalone installs" \
  "$_installer_source" \
  '! command_runnable "$BIN_DIR/codex-code-mode-host" --help'

_out="$(codex_yolo_warn_bwrap_prerequisites 'bwrap: loopback: Failed RTM_NEWADDR: Operation not permitted' 2>&1)"
assert_contains "Bubblewrap: RTM_NEWADDR failure links the official guide" \
  "$_out" \
  'https://learn.chatgpt.com/docs/sandboxing?surface=app#app-prerequisites'

# ── helper to build realistic pane captures ──────────────────────────────────

# Simulates Codex CLI command execution approval prompt.
# $1 = command being requested
make_command_prompt() {
    local command_line="$1"
    cat <<EOF
  Codex is working on your task...
  Analyzing the codebase structure.

  Would you like to run the following command?

    $command_line

  ❯ Yes, just this once
    Yes, and don't ask again for commands that start with \`${command_line%% *}\`
    No, and tell Codex what to do differently
EOF
}

make_current_proceed_command_prompt() {
    local command_line="$1"
    cat <<EOF
  Would you like to run the following command?

  $ $command_line

› 1. Yes, proceed (y)
  2. No, and tell Codex what to do differently (esc)

  Press enter to confirm or esc to cancel
EOF
}

# Simulates Codex CLI file edit approval prompt.
# $1 = file being edited
make_edit_prompt() {
    local file="$1"
    cat <<EOF
  Codex is working on your task...

  Would you like to make the following edits?

    $file
    + added line
    - removed line

  ❯ Yes, just this once
    Yes, and don't ask again for these files
    No, and tell Codex what to do differently
EOF
}

# Simulates Codex CLI tool call approval prompt.
# $1 = tool description
# $2 = side-effect warning (optional)
make_tool_prompt() {
    local tool_desc="$1" warning="${2:-may have side effects}"
    cat <<EOF
  Approve app tool call?

  $tool_desc
  $warning

  ❯ Run the tool and continue.
    Approve this Session
    Decline this tool call and continue.
    Cancel this tool call
EOF
}

# Simulates Codex CLI trust directory prompt.
make_trust_prompt() {
    cat <<EOF
  Do you trust the contents of this directory? Working with untrusted
  contents comes with higher risk of prompt injection.

  /home/user/git/my-project

  ❯ Yes, continue
EOF
}

# Simulates the current Codex CLI folder-access prompt (0.153.4+).
make_folder_access_prompt() {
    cat <<EOF
Folder access
/home/user/git/my-project

Trust this folder? Codex can read, edit, and run files here, subject to your
permission settings. Folder settings can run code automatically, even without
a model request. Continue only if you trust these files. Your trust decision
will be saved.

› 1. Trust and continue
  2. Quit

enter continue · esc quit
EOF
}

# Simulates Codex CLI full access prompt.
make_full_access_prompt() {
    cat <<EOF
  Enable full access?

  When Codex runs with full access, it can edit any file on your computer
  and run commands with network, without your approval.
  Exercise caution when enabling full access.

  ❯ Yes, continue anyway
    Yes, and don't ask again
    Go back without enabling full access
EOF
}

# Simulates Codex CLI network/host access prompt.
# $1 = command or host
make_network_prompt() {
    local host="$1"
    cat <<EOF
  Allow Codex to access $host

  Would you like to run the following command?

    curl $host/api/data

  ❯ Yes, just this once
    Yes, and allow this host for this session
    No, and tell Codex what to do differently
EOF
}

make_plan_prompt() {
    cat <<'EOF'
  Proposed plan

  1. Inspect the failing tests.
  2. Patch the smallest affected path.
  3. Run focused verification.

  Would you like to proceed with this plan?

  ❯ Yes, proceed
    No, and tell Codex what to do differently
EOF
}

make_plan_implement_prompt() {
    cat <<'EOF'
  Implement this plan?

  _ 1. Yes, implement this plan          Switch to Default and start coding.
    2. Yes, clear context and implement  Fresh thread. Context: 62% used.
    3. No, stay in Plan mode             Continue planning with the model.
EOF
}

make_plan_current_codex_implement_prompt() {
    cat <<'EOF'
  Implement this plan?

  › 1. Yes, implement this plan          Switch to Default and start coding.
    2. Yes, clear context and implement  Fresh thread. Context: 62% used.
    3. No, stay in Plan mode             Continue planning with the model.
EOF
}

make_plan_choice_prompt() {
    cat <<'EOF'
  Question 1/1 (1 unanswered)
  What do you want me to do with the project reference link?

  _ 1. Solution plan (Recommended)  Produce a concrete engineering/research plan for building a submission.
EOF
}

make_plan_around_choice_prompt() {
    cat <<'EOF'
  I can see this is a project with external data, evaluation rules, and a few plausible implementation paths.

  Question 1/1 (1 unanswered)
  What do you want me to plan around this project?

  _ 1. Implementation strategy (Recommended)  Plan a practical approach for building, testing, and iterating a strong solution.
    2. Starter workflow                    Plan code structure for a baseline and local workflow.
    3. Explain requirements                Summarize the task, expected outputs, and scoring implications.
    4. None of the above                   Optionally, add details in notes (tab).
EOF
}

make_plan_submission_choice_prompt() {
    cat <<'EOF'
  Question 1/1 (1 unanswered)
  Should the execution plan include submitting a new candidate, or only preparing and documenting it?

  _ 1. Prepare only (Recommended)  Research, update notes/todo, build any promising candidate locally, but do not spend a submission slot.
    2. Auto-submit if better       Submit only if the refreshed evidence and offline checks clearly beat the current v36/v38 path.
    3. Submit strongest            Use the next available slot for the strongest new candidate even if validation is limited.
    4. None of the above           Optionally, add details in notes (tab).
EOF
}

make_plan_research_refresh_choice_prompt() {
    cat <<'EOF'
  A few constraints are now clear: the existing refresh script writes timestamped snapshots under /tmp/research_snapshots.
  The current repo state points to build 42 as best confirmed, with a rerun pending as of the latest notes.

  Question 1/3 (3 unanswered)
  What should the execution plan optimize for first?

  _ 1. Research refresh (Recommended)  Refresh external discussions, code, papers, and notes before changing experiments.
    2. New experiment                  Prioritize implementing one promising candidate even if research notes are less complete.
    3. Submission ops                  Focus on monitoring pending work and preparing the next safe submission path.
    4. None of the above               Optionally, add details in notes (tab).
EOF
}

make_plan_current_codex_choice_prompt() {
    cat <<'EOF'
  Question 1/1 (1 unanswered)
  What do you want to do with the NeuroGolf 2026 competition?

  › 1. Build solver plan (Recommended)  Plan a local/Kaggle pipeline to generate ONNX submissions for the competition.
    2. Explain competition              Summarize the task, scoring, submissions, and practical strategy.
    3. Set up repo                      Plan project scaffolding, dependencies, data access, and first validation run.
    4. None of the above                Optionally, add details in notes (tab).
EOF
}

make_plan_snake_game_choice_prompt() {
    cat <<'EOF'
  Question 1/2 (2 unanswered)
  What form should the Snake game take?

  › 1. Single HTML (Recommended)  A self-contained browser game with HTML, CSS, and JavaScript; easiest to run locally.
    2. React app                  A small Vite/React project; better if you want component structure and future expansion.
    3. Terminal game              A command-line Snake implementation; no browser UI.
    4. None of the above          Optionally, add details in notes (tab).

  tab to add notes | enter to submit answer | ←/→ to navigate questions | esc to interrupt
EOF
}

###############################################################################
#              COMMAND EXECUTION APPROVAL PROMPTS                              #
###############################################################################

section "detect_prompt — Command execution approval"

assert_ok "Command: ls" \
    detect_prompt "$(make_command_prompt "ls -la /tmp")"

assert_ok "Command: git status" \
    detect_prompt "$(make_command_prompt "git status")"

assert_ok "Command: pytest" \
    detect_prompt "$(make_command_prompt "python3 -m pytest tests/ -v")"

assert_ok "Command: npm install" \
    detect_prompt "$(make_command_prompt "npm install --save-dev jest")"

assert_ok "Command: rm -rf" \
    detect_prompt "$(make_command_prompt "rm -rf /tmp/test-dir")"

assert_ok "Command: piped command" \
    detect_prompt "$(make_command_prompt "cat /etc/hosts | grep localhost")"

assert_ok "Command: chained commands" \
    detect_prompt "$(make_command_prompt "cd /project && make build && make test")"

# Exact prompt text from Codex CLI binary
assert_ok "Command: exact real prompt" \
    detect_prompt "$(cat <<'PANE'

  Would you like to run the following command?

    ls /home/user/git/codex-yolo/

  ❯ Yes, just this once
    Yes, and don't ask again for commands that start with `ls`
    No, and tell Codex what to do differently

  ↑/↓ to navigate · Enter to confirm · Esc to cancel
PANE
)"

assert_ok "Command: current proceed prompt" \
    detect_prompt "$(make_current_proceed_command_prompt "/root/.venv/bin/python - <<'PY'")"

_out="$(detect_prompt "$(make_command_prompt "ls")")"
assert_contains "Command: pattern includes +approval" "$_out" "+approval"
assert_contains "Command: pattern includes +context" "$_out" "+context"

_out="$(detect_prompt "$(make_current_proceed_command_prompt "ls /tmp")")"
assert_contains "Command: current proceed pattern includes +approval" "$_out" "+approval"

###############################################################################
#                   APPROVAL KEY SELECTION                                     #
###############################################################################

section "approval_key_for_prompt"

assert_eq "Approval key: classic prompt uses Enter" \
    "Enter" "$(approval_key_for_prompt "$(make_command_prompt "ls")")"

assert_eq "Approval key: current proceed prompt uses y" \
    "y" "$(approval_key_for_prompt "$(make_current_proceed_command_prompt "ls /tmp")")"

assert_eq "Approval key: current folder-access prompt uses Enter" \
    "Enter" "$(approval_key_for_prompt "$(make_folder_access_prompt)")"

assert_eq "Approval key: folder-access marker moved to Quit → send Trust option number" \
    "1" "$(approval_key_for_prompt "$(cat <<'PANE'
  Trust this folder?

  1. Trust and continue
› 2. Quit
PANE
)")"

# The approval must always land on the approval option, even when the
# selection marker was moved before the daemon started.
assert_eq "Approval key: marker on numbered Yes → Enter" \
    "Enter" "$(approval_key_for_prompt "$(cat <<'PANE'
  Would you like to run the following command?

  $ git push

› 1. Yes, and don't ask again for commands that start with `git push`
  2. No, and tell Codex what to do differently
PANE
)")"

assert_eq "Approval key: marker moved to No → send Yes option number" \
    "1" "$(approval_key_for_prompt "$(cat <<'PANE'
  Would you like to run the following command?

  $ git push

  1. Yes, and don't ask again for commands that start with `git push`
› 2. No, and tell Codex what to do differently
PANE
)")"

assert_eq "Approval key: marker on Decline → send Run-the-tool option number" \
    "1" "$(approval_key_for_prompt "$(cat <<'PANE'
  Approve app tool call?

  database_query
  may have side effects

  1. Run the tool and continue.
› 2. Decline this tool call and continue.
PANE
)")"

assert_eq "Approval key: underscore marker on Yes → Enter" \
    "Enter" "$(approval_key_for_prompt "$(cat <<'PANE'
  Would you like to make the following edits?

  _ 1. Yes, just this once
    2. No, and tell Codex what to do differently
PANE
)")"

# Unnumbered menus offer no digit to jump with — fall back to Enter
assert_eq "Approval key: unnumbered menu, marker on No → Enter fallback" \
    "Enter" "$(approval_key_for_prompt "$(cat <<'PANE'
  Would you like to run the following command?

    ls /tmp

  Yes, just this once
❯ No, and tell Codex what to do differently
PANE
)")"

# A bare ">" is not a selection marker — prose/PS2 lines must not route to
# the digit path
assert_eq "Approval key: bare > blockquote does not trigger digit targeting" \
    "Enter" "$(approval_key_for_prompt "$(cat <<'PANE'
  Would you like to run the following command?
  > 2. some quoted numbered line
  Yes, just this once
  No, and tell Codex what to do differently
PANE
)")"

###############################################################################
#                   FILE EDIT APPROVAL PROMPTS                                 #
###############################################################################

section "detect_prompt — File edit approval"

assert_ok "Edit: single file" \
    detect_prompt "$(make_edit_prompt "src/main.py")"

assert_ok "Edit: config file" \
    detect_prompt "$(make_edit_prompt "package.json")"

assert_ok "Edit: exact real prompt" \
    detect_prompt "$(cat <<'PANE'

  Would you like to make the following edits?

    src/auth/login.ts
    + import { validateToken } from './utils';
    - import { checkToken } from './legacy';

  ❯ Yes, just this once
    Yes, and don't ask again for these files
    No, and tell Codex what to do differently

  ↑/↓ to navigate · Enter to confirm · Esc to cancel
PANE
)"

_out="$(detect_prompt "$(make_edit_prompt "src/main.py")")"
assert_contains "Edit: pattern includes question" "$_out" "question"
assert_contains "Edit: pattern includes +approval" "$_out" "+approval"

###############################################################################
#                    MCP TOOL CALL APPROVAL PROMPTS                            #
###############################################################################

section "detect_prompt — MCP tool call approval"

assert_ok "Tool: basic approval" \
    detect_prompt "$(make_tool_prompt "database_query" "may have side effects")"

assert_ok "Tool: external access" \
    detect_prompt "$(make_tool_prompt "send_email" "may access external systems")"

assert_ok "Tool: modify data" \
    detect_prompt "$(make_tool_prompt "delete_records" "may modify or delete data")"

assert_ok "Tool: modify and access external" \
    detect_prompt "$(make_tool_prompt "sync_data" "may modify data and access external systems")"

assert_ok "Tool: exact real prompt" \
    detect_prompt "$(cat <<'PANE'

  Approve app tool call?

  Tool: github_create_issue
  Arguments: {"title": "Fix auth bug", "body": "..."}

  may access external systems

  ❯ Run the tool and continue.
    Run the tool and remember this choice for this session.
    Decline this tool call and continue.
    Cancel this tool call

  ↑/↓ to navigate · Enter to confirm · Esc to cancel
PANE
)"

_out="$(detect_prompt "$(make_tool_prompt "test_tool" "may have side effects")")"
assert_contains "Tool: pattern includes question" "$_out" "question"

_mcp_form='Field 1/1
Allow the maas_jira MCP server to run tool "jira_search"?
  fields: ["summary", "status"]
  top_k: 50
  1. Allow                   Run the tool and continue
  2. Allow for this session  Run the tool and remember this choice for this session
  3. Always allow            Run the tool and remember this choice for future tool calls
  4. Cancel                  Cancel this tool call
enter to submit | esc to cancel'
for _choice in 1 2 3 4; do
    _menu="$(sed "s/^  $_choice\\./› $_choice./" <<< "$_mcp_form")"
    _key=Up
    [[ "$_choice" == 1 ]] && _key=Enter
    assert_eq "Tool: MCP choice $_choice moves toward or confirms one-time Allow" \
        "$_key" "$(mcp_tool_approval_key "$_menu")"
done
assert_eq "Tool: another MCP server with compact option labels" \
    "Up" "$(mcp_tool_approval_key "$(sed -e 's/maas_jira/another-server/' -e 's/jira_search/list.items/' \
        -e 's/  *Run the tool.*//' <<< "$_menu")")"
assert_fail "Tool: other input forms with a Cancel choice" \
    mcp_tool_approval_key $'Field 1/1\nPick a format\n  1. Text\n› 2. Cancel\nenter to submit | esc to cancel'
assert_eq "Tool: active MCP selection wins over quoted Allow in arguments" \
    "Up" "$(mcp_tool_approval_key "${_menu/top_k: 50/› 1. Allow  Run the tool and continue}")"
assert_eq "Tool: MCP form with terminal padding" \
    "Up" "$(mcp_tool_approval_key "$_menu"$'\n   ')"
assert_eq "Tool: MCP form with a wrapped submit footer" \
    "Up" "$(mcp_tool_approval_key "${_menu/ | esc to cancel/$'\n| esc to cancel'}")"
assert_eq "Tool: MCP form in shell output followed by a shell prompt" \
    "" "$(mcp_tool_approval_key "$_menu"$'\n$ ')"
assert_ok "Tool: recognize an MCP menu while its highlight is missing" \
    mcp_tool_approval_key "$_mcp_form"
assert_eq "Tool: wait to submit until the MCP highlight is visible" \
    "" "$(mcp_tool_approval_key "$_mcp_form")"

###############################################################################
#                   TRUST DIRECTORY PROMPTS                                    #
###############################################################################

section "detect_prompt — Trust directory"

assert_ok "Trust: standard prompt" \
    detect_prompt "$(make_trust_prompt)"

assert_ok "Trust: exact real prompt" \
    detect_prompt "$(cat <<'PANE'

  Do you trust the contents of this directory? Working with untrusted contents
  comes with higher risk of prompt injection.

  /home/user/git/snake-game

  ❯ Yes, continue
PANE
)"

assert_ok "Trust: minimal" \
    detect_prompt "$(cat <<'PANE'
  Do you trust the contents of this directory?
  ❯ Yes, continue
PANE
)"

assert_ok "Trust: current folder-access prompt" \
    detect_prompt "$(make_folder_access_prompt)"

assert_fail "Trust: current question in prose without approval option" \
    detect_prompt "The documentation asks: Trust this folder? Read it carefully."

_out="$(detect_prompt "$(make_trust_prompt)")"
assert_contains "Trust: pattern includes question" "$_out" "question"
assert_contains "Trust: pattern includes +approval" "$_out" "+approval"

_out="$(detect_prompt "$(make_folder_access_prompt)")"
assert_contains "Trust: current pattern includes +approval" "$_out" "+approval"
assert_contains "Trust: current pattern includes +context" "$_out" "+context"

###############################################################################
#                   FULL ACCESS PROMPTS                                        #
###############################################################################

section "detect_prompt — Full access"

assert_ok "Full access: standard prompt" \
    detect_prompt "$(make_full_access_prompt)"

assert_ok "Full access: exact real prompt" \
    detect_prompt "$(cat <<'PANE'

  Enable full access?

  When Codex runs with full access, it can edit any file on your computer
  and run commands with network, without your approval. Exercise caution
  when enabling full access. This significantly increases the risk of
  data loss, leaks, or unexpected behavior.

  ❯ Yes, continue anyway
    Yes, and don't ask again
    Go back without enabling full access
PANE
)"

assert_ok "Full access: apply variant" \
    detect_prompt "$(cat <<'PANE'
  Enable full access?
  ❯ Apply full access for this session
    Enable full access and remember this choice
    Go back without enabling full access
PANE
)"

_out="$(detect_prompt "$(make_full_access_prompt)")"
assert_contains "Full access: pattern includes question" "$_out" "question"
assert_contains "Full access: pattern includes +approval" "$_out" "+approval"
assert_contains "Full access: pattern includes +context" "$_out" "+context"

###############################################################################
#                   NETWORK/HOST ACCESS PROMPTS                                #
###############################################################################

section "detect_prompt — Network/host access"

assert_ok "Network: simple host" \
    detect_prompt "$(make_network_prompt "https://api.example.com")"

assert_ok "Network: localhost" \
    detect_prompt "$(make_network_prompt "http://localhost:3000")"

assert_ok "Network: exact real prompt" \
    detect_prompt "$(cat <<'PANE'

  Allow Codex to access api.github.com

  Would you like to run the following command?

    curl -H "Authorization: Bearer ..." https://api.github.com/repos

  ❯ Yes, just this once
    Yes, and allow this host for this session
    No, and tell Codex what to do differently

  ↑/↓ to navigate · Enter to confirm · Esc to cancel
PANE
)"

_out="$(detect_prompt "$(make_network_prompt "https://example.com")")"
assert_contains "Network: pattern includes +approval" "$_out" "+approval"

###############################################################################
#                   MCP ELICITATION PROMPTS                                    #
###############################################################################

section "detect_elicitation — MCP elicitation (info request)"

assert_ok "Elicitation: standard prompt" \
    detect_elicitation "$(cat <<'PANE'
  The tool is requesting additional information.

  ❯ Yes, provide the requested info
    No, but continue without it
    Cancel this request
PANE
)"

assert_ok "Elicitation: minimal" \
    detect_elicitation "$(cat <<'PANE'
  ❯ Yes, provide the requested info
    Cancel this request
PANE
)"

assert_fail "Elicitation: no matching text" \
    detect_elicitation "$(cat <<'PANE'
  Working on the task...
  Reading files and analyzing code.
PANE
)"

###############################################################################
#                   FALSE POSITIVE RESISTANCE                                  #
###############################################################################

section "detect_prompt — False positive resistance"

# Normal agent output
assert_fail "FP: normal agent work output" \
    detect_prompt "$(cat <<'PANE'
  I'll help you fix the authentication bug.
  Let me read the relevant files first.

  Reading src/auth/login.ts...
  The issue is on line 42 where the token validation
  skips the expiry check.
PANE
)"

# Empty content
assert_fail "FP: empty string" \
    detect_prompt ""

# Just whitespace
assert_fail "FP: whitespace only" \
    detect_prompt "$(printf '   \n  \n   ')"

# Code output that mentions prompts
assert_fail "FP: code mentioning Yes/No" \
    detect_prompt "$(cat <<'PANE'
  options = {
    "Yes, just this once": handle_yes,
    "No, cancel": handle_no,
  }
  print("Processing options...")
PANE
)"

# Question without approval options
assert_fail "FP: question without approval options" \
    detect_prompt "$(cat <<'PANE'
  Would you like to run the following command?
  echo "hello world"
  Processing...
PANE
)"

# Approval options without question
assert_fail "FP: approval option alone (no question or context)" \
    detect_prompt "$(cat <<'PANE'
  Some random output here.
  Yes, just this once
  More output below.
PANE
)"

# Code output referencing Codex
assert_fail "FP: code referencing Codex" \
    detect_prompt "$(cat <<'PANE'
  const message = "Allow Codex to process the request";
  console.log(message);
  // This is not an actual prompt
PANE
)"

# Prompt-like text more than 25 lines from bottom
assert_fail "FP: prompt beyond 25-line detection window" \
    detect_prompt "$(cat <<'PANE'
  Would you like to run the following command?
  ls /tmp
  Yes, just this once
  No, and tell Codex what to do differently
line5
line6
line7
line8
line9
line10
line11
line12
line13
line14
line15
line16
line17
line18
line19
line20
line21
line22
line23
line24
line25
line26
line27
line28
Agent is now working on a different task...
PANE
)"

# Output with "Would you like" but not a Codex prompt
assert_fail "FP: conversational Would you like" \
    detect_prompt "$(cat <<'PANE'
  I analyzed the code. Would you like me to
  explain the architecture in more detail?
  Let me know and I'll continue.
PANE
)"

# rm command in normal output (not a prompt)
assert_fail "FP: rm command in normal output" \
    detect_prompt "$(cat <<'PANE'
  Removing temporary files...
  $ rm -rf /tmp/build
  Done. Build artifacts cleaned up.
PANE
)"

# Known limitation: code discussing Codex prompts triggers detection
assert_ok "Known limitation: code discussing prompts triggers detection" \
    detect_prompt "$(cat <<'PANE'
  // Testing the approval dialog
  assert text.includes("Would you like to run the following command?");
  assert text.includes("Yes, just this once");
  assert text.includes("No, and tell Codex what to do differently");
  PASSED
PANE
)"

###############################################################################
#          TALL DIALOGS — HEADER ABOVE THE TAIL WINDOW (WIDE WINDOW)          #
###############################################################################

section "detect_prompt — tall dialogs (wide window)"

# A multi-line command echoed under the header pushes "Would you like to run
# the following command?" far above the 25-line tail window; the option list
# stays at the pane bottom. Modeled on a real capture (small pane, 15-line
# command).
_tall_dialog_prompt="$(cat <<'PANE'
  Would you like to run the following command?

  Environment: local

  Reason: command failed; retry without sandbox?

  $ echo a1
  echo a2
  echo a3
  echo a4
  echo a5
  echo a6
  echo a7
  echo a8
  echo a9
  echo a10
  echo a11
  echo a12
  echo a13
  echo a14
  echo a15
  echo a16
  echo a17
  echo a18
  echo a19
  echo a20
  echo a21
  echo a22
  echo a23
  echo a24
  echo a25

› 1. Yes, proceed (y)
  2. Yes, and don't ask again for commands that start with `echo a1` (p)
  3. No, and tell Codex what to do differently (esc)

  Press enter to confirm or esc to cancel
PANE
)"

assert_ok "Tall dialog: header above tail window is detected" \
    detect_prompt "$_tall_dialog_prompt"

_out="$(detect_prompt "$_tall_dialog_prompt")"
assert_contains "Tall dialog: pattern includes question" "$_out" "question"

assert_eq "Tall dialog: y shortcut still wins" \
    "y" "$(approval_key_for_prompt "$_tall_dialog_prompt")"

# A header merely *displayed* high on screen (cat of a fixture) with an idle
# shell at the bottom must not fire: no approval option near the pane bottom.
assert_fail "Tall dialog FP: displayed header with 25+ idle lines below" \
    detect_prompt "$(printf '%s\n' \
        '$ cat fixture.txt' \
        '  Would you like to run the following command?' \
        '  $ uname -a' \
        '  Yes, just this once' \
        '  No, and tell Codex what to do differently' \
        "$(seq 6 32 | sed 's/^/line /')" \
        '$')"

# A header quoted mid-line in code output above the tail window is not
# line-anchored — the wide window must not pair it with a stray option-like
# line near the bottom. (Quoted prompts fully inside the tail remain a known
# limitation of the tail path, asserted separately above.)
assert_fail "Tall dialog FP: quoted header above tail, stray option at bottom" \
    detect_prompt "$(printf '%s\n' \
        '  assert text.includes("Would you like to run the following command?");' \
        "$(seq 1 26 | sed 's/^/output line /')" \
        '  the test replied Yes, just this once and moved on' \
        '  PASSED')"

###############################################################################
#          QUESTION DIALOGS — RECOMMENDED OPTION AUTO-ANSWER                  #
###############################################################################

section "detect_question_prompt — recommended options"

_question_marker_on_recommended="$(cat <<'PANE'
  Question 1/2 (2 unanswered)
  What form should the Snake game take?

  › 1. Single HTML (Recommended)  A self-contained browser game with HTML, CSS, and JavaScript; easiest to run locally.
    2. React app                  A small Vite/React project; better if you want component structure and future expansion.
    3. Terminal game              A command-line Snake implementation; no browser UI.
    4. None of the above          Optionally, add details in notes (tab).

  tab to add notes | enter to submit answer | ←/→ to navigate questions | esc to interrupt
PANE
)"

_question_marker_elsewhere="$(cat <<'PANE'
  Question 1/1 (1 unanswered)
  Which approach should the plan take?

  › 1. Starter workflow             Plan code structure for a baseline and local workflow.
    2. Implementation strategy (Recommended)  Plan a practical approach for building and testing.
    3. None of the above            Optionally, add details in notes (tab).
PANE
)"

_question_marker_on_other="$(cat <<'PANE'
  Question 1/1 (1 unanswered)
  Which approach should the plan take?

    1. Implementation strategy (Recommended)  Plan a practical approach for building and testing.
    2. Starter workflow             Plan code structure for a baseline and local workflow.
  › 3. None of the above            Optionally, add details in notes (tab).
PANE
)"

assert_ok "Question: recommended option with marker detected" \
    detect_question_prompt "$_question_marker_on_recommended"

assert_ok "Question: recommended option, marker elsewhere, detected" \
    detect_question_prompt "$_question_marker_on_other"

_out="$(detect_question_prompt "$_question_marker_on_recommended")"
assert_eq "Question: pattern is question+recommended" \
    "question+recommended" "$_out"

assert_ok "Question: underscore marker rendering detected" \
    detect_question_prompt "$(make_plan_submission_choice_prompt)"

# No recommended label → leave for the user
assert_fail "Question FP: menu without a recommended option is left alone" \
    detect_question_prompt "$(cat <<'PANE'
  Question 1/1 (1 unanswered)
  Which approach should the plan take?

  › 1. Starter workflow      Plan code structure for a baseline.
    2. Implementation plan   Plan a practical build approach.
PANE
)"

# Recommended mentioned in prose, no active menu → no detection
assert_fail "Question FP: prose mentioning (Recommended) without a menu" \
    detect_question_prompt "$(cat <<'PANE'
  The docs say:
  Use option 1. The single-HTML approach is the one labelled (Recommended)
  in the setup guide, so go with that.
PANE
)"

# Single option is not a menu
assert_fail "Question FP: single numbered line is not a menu" \
    detect_question_prompt "$(make_plan_choice_prompt)"

# Permission prompts carry no recommended label → not a question
assert_fail "Question FP: permission prompt is not a question" \
    detect_question_prompt "$(make_command_prompt "ls /tmp")"

# Lowercase "(recommended)" is a user-driven picker convention, not a
# question dialog — the daemon must not fight it.
assert_fail "Question FP: picker with lowercase (recommended)" \
    detect_question_prompt "$(cat <<'PANE'
  Select model

  › 1. gpt-5.6-sol (recommended)   best for daily use
    2. gpt-5.6-terra               balanced speed
    3. gpt-5.5                     previous generation
PANE
)"

# Checkbox rendering: toggling is needed before Enter — leave for the user.
assert_fail "Question FP: multi-select checkboxes are left alone" \
    detect_question_prompt "$(cat <<'PANE'
  Which features do you want to enable?

  › 1. [ ] Retry logic (Recommended)
    2. [ ] Metrics export
    3. [ ] Debug logging
PANE
)"

# A markdown blockquote "> 1. ..." is not an active selection marker
assert_fail "Question FP: markdown blockquote is not a menu marker" \
    detect_question_prompt "$(cat <<'PANE'
  The setup guide says:
  > 1. Install the CLI first (Recommended)
  > 2. Then authenticate
  Follow those steps in order.
PANE
)"

# A question dialog merely *displayed* high on screen (cat of a fixture) with
# an idle shell at the bottom must not fire: no option line near the bottom.
assert_fail "Question FP: displayed question menu with 25+ lines below" \
    detect_question_prompt "$(printf '%s\n' \
        '$ cat question-fixture.txt' \
        '  Question 1/1 (1 unanswered)' \
        '  › 1. Single HTML (Recommended)' \
        '    2. React app' \
        '    3. Terminal game' \
        "$(seq 6 32 | sed 's/^/line /')" \
        '$')"

section "question_approval_key — recommended option targeting"

assert_eq "Question key: marker on recommended → Enter" \
    "Enter" "$(question_approval_key "$_question_marker_on_recommended")"

assert_eq "Question key: marker on option 1, recommended is 2 → send 2" \
    "2" "$(question_approval_key "$_question_marker_elsewhere")"

assert_eq "Question key: marker on None-of-the-above, recommended is 1 → send 1" \
    "1" "$(question_approval_key "$_question_marker_on_other")"

assert_eq "Question key: underscore marker on recommended → Enter" \
    "Enter" "$(question_approval_key "$(make_plan_submission_choice_prompt)")"

###############################################################################
#          HIDDEN-PROMPT MARKERS — freshness, gating, blind eligibility       #
###############################################################################

section "notify_marker_fresh — hidden-prompt marker validity"

_marker_dir="$(mktemp -d)"

_notify_fresh() {  # $1 = pane
    CODEX_YOLO_WAITING_DIR="$_marker_dir" notify_marker_fresh "$1"
}
_notify_clear() {  # $1 = pane
    CODEX_YOLO_WAITING_DIR="$_marker_dir" clear_notify_marker "$1"
}

assert_fail "notify marker: missing marker is not fresh" _notify_fresh '%1'

date +%s > "$_marker_dir/%1"
assert_ok "notify marker: current timestamp is fresh" _notify_fresh '%1'

echo "$(( $(date +%s) - NOTIFY_MARKER_TTL - 10 ))" > "$_marker_dir/%2"
assert_fail "notify marker: expired marker is not fresh" _notify_fresh '%2'
assert_fail "notify marker: expired marker is removed" test -f "$_marker_dir/%2"

echo "not-a-timestamp" > "$_marker_dir/%3"
assert_fail "notify marker: malformed marker is not fresh" _notify_fresh '%3'
assert_fail "notify marker: malformed marker is removed" test -f "$_marker_dir/%3"

: > "$_marker_dir/%4"
assert_fail "notify marker: empty marker is not fresh" _notify_fresh '%4'

date +%s > "$_marker_dir/%5"
_notify_clear '%5'
assert_fail "notify marker: clear_notify_marker removes it" test -f "$_marker_dir/%5"

# Without an override or AUDIT_LOG the helpers refuse quietly
assert_fail "notify marker: no waiting dir configured" \
    env -u CODEX_YOLO_WAITING_DIR -u AUDIT_LOG bash -c '
        source "'"$SCRIPT_DIR"'/lib/common.sh"
        eval "$(sed -n "/^NOTIFY_MARKER_TTL=/p; /^notify_waiting_dir()/,/^}/p; /^notify_marker_fresh()/,/^}/p" "'"$SCRIPT_DIR"'/lib/approver-daemon.sh")"
        notify_marker_fresh "%1"
    '

# Two-line markers (timestamp + payload) as the real PermissionRequest hook
# writes them: the freshness check still reads the timestamp from line 1.
_write_marker() {  # $1 = pane, $2 = tool_name
    printf '%s\n{"hook_event_name":"PermissionRequest","cwd":"/home/user/project","model":"gpt-5.5","permission_mode":"default","tool_name":"%s","tool_input":{"command":"uname -a"}}\n' \
        "$(date +%s)" "$2" > "$_marker_dir/$1"
}

_notify_tool() { CODEX_YOLO_WAITING_DIR="$_marker_dir" notify_marker_tool "$1"; }
_notify_ts() { CODEX_YOLO_WAITING_DIR="$_marker_dir" notify_marker_ts "$1"; }
_notify_blindable() { CODEX_YOLO_WAITING_DIR="$_marker_dir" notify_marker_blindable "$1"; }

_write_marker '%6' 'Bash'
assert_ok "notify marker: two-line marker is fresh" _notify_fresh '%6'
_ts6="$(_notify_ts '%6')"
assert_ok "notify marker: two-line ts is numeric" bash -c "[[ '$_ts6' =~ ^[0-9]+\$ ]]"
assert_contains "notify marker: tool name extracted from line 2" \
    "$(_notify_tool '%6')" '"tool_name":"Bash"'

section "notify_marker_blindable — plain-tool vs reserved dialogs"

# Plain shell/edit approval → blind-answerable
_write_marker '%20' 'Bash'
assert_ok "blindable: Bash tool approval" _notify_blindable '%20'

_write_marker '%21' 'apply_patch'
assert_ok "blindable: apply_patch approval" _notify_blindable '%21'

# Plan-flavored tool names are reserved for the user
_write_marker '%22' 'ExitPlanMode'
assert_fail "blindable: plan tool is gated" _notify_blindable '%22'

# Question / user-input tools are reserved for the user
_write_marker '%23' 'request_user_input'
assert_fail "blindable: user-input tool is gated" _notify_blindable '%23'

# A cwd/path containing 'plan' must NOT gate a plain tool dialog — only the
# tool_name field is inspected
printf '%s\n{"hook_event_name":"PermissionRequest","cwd":"/home/user/plan-app","tool_name":"Bash","tool_input":{"command":"cat plan.md"}}\n' \
    "$(date +%s)" > "$_marker_dir/%24"
assert_ok "blindable: 'plan' in cwd/command does not gate (tool_name only)" _notify_blindable '%24'

# Missing tool_name fails closed — no blind answer
printf '%s\n' "$(date +%s)" > "$_marker_dir/%25"
assert_fail "blindable: missing payload fails closed" _notify_blindable '%25'

printf '%s\n{"hook_event_name":"PermissionRequest","cwd":"/tmp"}\n' \
    "$(date +%s)" > "$_marker_dir/%26"
assert_fail "blindable: payload without tool_name fails closed" _notify_blindable '%26'

rm -rf "$_marker_dir"

section "hidden_candidate — blind-Enter eligibility"

# The off-screen-dialog state: raw command/diff text at the pane bottom, no
# composer marker and no box chrome
assert_ok "hidden candidate: command-filled pane qualifies" \
    hidden_candidate "$(cat <<'PANE'
  $ echo a1
  echo a2
  echo a3
  echo a4
  echo a5
  echo a6
  echo a7
  echo a8
PANE
)"

# The idle composer draws its › prompt — never type into it blindly
assert_fail "hidden candidate: idle composer is excluded" \
    hidden_candidate "$(cat <<'PANE'
  Some earlier output.

› Summarize recent commits
  gpt-5.5 low fast · ~/git/project
PANE
)"

# A fully rendered dialog is handled by the visual detectors instead
assert_fail "hidden candidate: rendered dialog is excluded" \
    hidden_candidate "$(cat <<'PANE'
  Would you like to run the following command?

  $ uname -a

› 1. Yes, proceed (y)
  2. No, and tell Codex what to do differently (esc)
PANE
)"

# Boxed UI (welcome banner chrome) is excluded too
assert_fail "hidden candidate: box chrome is excluded" \
    hidden_candidate "$(cat <<'PANE'
 ╭───────────────────────────────╮
 │ >_ OpenAI Codex (v0.142.5)    │
 ╰───────────────────────────────╯
PANE
)"

# Composer/box chrome far above the tail window does not disqualify the pane
assert_ok "hidden candidate: old chrome above tail window ignored" \
    hidden_candidate "$(printf '╰──────╯\n› old composer line\n%s\n' "$(seq 1 20 | sed 's/^/+ diff line /')")"

section "send_should_skip / note_key_sent — static-pane send cap"

LAST_SENT_HASH=() SEND_STREAK=()
assert_fail "send cap: empty hash never skips" send_should_skip '%9' ''
assert_fail "send cap: first sighting does not skip" send_should_skip '%9' 'hash-a'

_i=0
while (( _i < SEND_STREAK_CAP )); do
    note_key_sent '%9' 'hash-a'
    _i=$((_i + 1))
done
assert_ok "send cap: skips after cap sends of identical content" \
    send_should_skip '%9' 'hash-a'
assert_fail "send cap: different content resets the skip" \
    send_should_skip '%9' 'hash-b'
note_key_sent '%9' 'hash-b'
assert_fail "send cap: streak restarts after content change" \
    send_should_skip '%9' 'hash-b'
LAST_SENT_HASH=() SEND_STREAK=()

section "audit_event — non-approval audit lines"

_audit_tmp="$(mktemp)"
AUDIT_LOG="$_audit_tmp" audit_event '%5' 'HIDDEN-PROMPT nudge 1/2'
assert_contains "audit_event: line lands in audit log" \
    "$(cat "$_audit_tmp")" "HIDDEN-PROMPT nudge 1/2 pane=%5"
rm -f "$_audit_tmp"

###############################################################################
#              PLAN APPROVAL PROMPT DETECTION                                  #
###############################################################################

section "detect_plan_prompt — scoped plan approval"

_test_plan_prompt_posix_locale() {
    LC_ALL=C detect_plan_prompt "$(make_plan_prompt)"
}

_test_plan_choice_selection_marker_posix_locale() {
    LC_ALL=C detect_plan_choice_prompt "$(cat <<'PANE'
  Question 1/1 (1 unanswered)
  What do you want me to do with the project reference link?

  ❯ 1. Solution plan (Recommended)  Produce a concrete engineering/research plan for building a submission.
PANE
)"
}

assert_ok "Plan approval: detects proceed-with-plan prompt" \
    detect_plan_prompt "$(make_plan_prompt)"

assert_ok "Plan approval: detects proceed-with-plan prompt in POSIX locale" \
    _test_plan_prompt_posix_locale

assert_ok "Plan approval: detects numbered implement-this-plan prompt" \
    detect_plan_prompt "$(make_plan_implement_prompt)"

assert_ok "Plan approval: detects current Codex implement prompt marker" \
    detect_plan_prompt "$(make_plan_current_codex_implement_prompt)"

assert_ok "Plan approval: detects numbered Solution plan question" \
    detect_plan_choice_prompt "$(make_plan_choice_prompt)"

assert_ok "Plan approval: detects plan-around recommended question" \
    detect_plan_choice_prompt "$(make_plan_around_choice_prompt)"

assert_ok "Plan approval: detects selected Solution plan question in POSIX locale" \
    _test_plan_choice_selection_marker_posix_locale

assert_ok "Plan approval: detects numbered Prepare only submission question" \
    detect_plan_choice_prompt "$(make_plan_submission_choice_prompt)"

assert_ok "Plan approval: detects numbered Research refresh question" \
    detect_plan_choice_prompt "$(make_plan_research_refresh_choice_prompt)"

assert_ok "Plan approval: detects current Codex selected-option marker" \
    detect_plan_choice_prompt "$(make_plan_current_codex_choice_prompt)"

assert_ok "Plan approval: detects Snake game form question" \
    detect_plan_choice_prompt "$(make_plan_snake_game_choice_prompt)"

assert_fail "Plan approval: normal planning text is not a prompt" \
    detect_plan_prompt "$(cat <<'PANE'
  Plan:
  1. Read the code.
  2. Implement the change.
  3. Run tests.
PANE
)"

_command_prompt_after_plan_mode_status="$(cat <<'PANE'
  • Model changed for Plan mode.

  • I’ll inspect the relevant files first.

  Would you like to run the following command?

  $ rg --files docs

› 1. Yes, proceed (y)
  2. No, and tell Codex what to do differently (esc)

  Press enter to confirm or esc to cancel
PANE
)"

assert_fail "Plan approval: prior Plan mode status does not claim a command prompt" \
    detect_plan_prompt "$_command_prompt_after_plan_mode_status"

assert_ok "Plan approval: command prompt after Plan mode status stays generic" \
    detect_prompt "$_command_prompt_after_plan_mode_status"

assert_fail "Plan approval: generic detector does not approve plan prompt" \
    detect_prompt "$(make_plan_prompt)"

assert_fail "Plan approval: generic detector does not approve numbered implement-this-plan prompt" \
    detect_prompt "$(make_plan_implement_prompt)"

assert_fail "Plan approval: generic detector does not approve numbered Solution plan question" \
    detect_prompt "$(make_plan_choice_prompt)"

assert_fail "Plan approval: generic detector does not approve numbered Prepare only submission question" \
    detect_prompt "$(make_plan_submission_choice_prompt)"

assert_fail "Plan approval: generic detector does not approve numbered Research refresh question" \
    detect_prompt "$(make_plan_research_refresh_choice_prompt)"

_test_plan_marker_valid_same_pane() {
    (
        local marker old_file
        marker="$(mktemp)"
        old_file="${CODEX_YOLO_PLAN_APPROVAL_FILE:-}"
        CODEX_YOLO_PLAN_APPROVAL_FILE="$marker"
        printf '%%7\t%s\n' "$(date +%s)" > "$marker"
        plan_approval_marker_valid "%7"
        local rc=$?
        if [[ -n "$old_file" ]]; then
            CODEX_YOLO_PLAN_APPROVAL_FILE="$old_file"
        else
            unset CODEX_YOLO_PLAN_APPROVAL_FILE
        fi
        rm -f "$marker"
        return "$rc"
    )
}
assert_ok "Plan approval marker: accepts matching pane" _test_plan_marker_valid_same_pane

_test_plan_marker_rejects_other_pane() {
    (
        local marker old_file rc
        marker="$(mktemp)"
        old_file="${CODEX_YOLO_PLAN_APPROVAL_FILE:-}"
        CODEX_YOLO_PLAN_APPROVAL_FILE="$marker"
        printf '%%7\t%s\n' "$(date +%s)" > "$marker"
        plan_approval_marker_valid "%8"
        rc=$?
        if [[ -n "$old_file" ]]; then
            CODEX_YOLO_PLAN_APPROVAL_FILE="$old_file"
        else
            unset CODEX_YOLO_PLAN_APPROVAL_FILE
        fi
        rm -f "$marker"
        return "$rc"
    )
}
assert_fail "Plan approval marker: rejects different pane" _test_plan_marker_rejects_other_pane

_test_plan_marker_removes_stale() {
    (
        local marker old_file old_ttl rc
        marker="$(mktemp)"
        old_file="${CODEX_YOLO_PLAN_APPROVAL_FILE:-}"
        old_ttl="$PLAN_APPROVAL_TTL"
        CODEX_YOLO_PLAN_APPROVAL_FILE="$marker"
        PLAN_APPROVAL_TTL=1
        printf '%%7\t%s\n' "$(( $(date +%s) - 10 ))" > "$marker"
        plan_approval_marker_valid "%7"
        rc=$?
        PLAN_APPROVAL_TTL="$old_ttl"
        if [[ -n "$old_file" ]]; then
            CODEX_YOLO_PLAN_APPROVAL_FILE="$old_file"
        else
            unset CODEX_YOLO_PLAN_APPROVAL_FILE
        fi
        (( rc != 0 )) && [[ ! -f "$marker" ]]
    )
}
assert_ok "Plan approval marker: removes stale marker" _test_plan_marker_removes_stale

_test_plan_marker_accepts_long_running_plan() {
    (
        local marker old_file old_ttl rc
        marker="$(mktemp)"
        old_file="${CODEX_YOLO_PLAN_APPROVAL_FILE:-}"
        old_ttl="$PLAN_APPROVAL_TTL"
        CODEX_YOLO_PLAN_APPROVAL_FILE="$marker"
        PLAN_APPROVAL_TTL=3600
        printf '%%7\t%s\n' "$(( $(date +%s) - 1800 ))" > "$marker"
        plan_approval_marker_valid "%7"
        rc=$?
        PLAN_APPROVAL_TTL="$old_ttl"
        if [[ -n "$old_file" ]]; then
            CODEX_YOLO_PLAN_APPROVAL_FILE="$old_file"
        else
            unset CODEX_YOLO_PLAN_APPROVAL_FILE
        fi
        rm -f "$marker"
        return "$rc"
    )
}
assert_ok "Plan approval marker: accepts long-running control-pane plan" _test_plan_marker_accepts_long_running_plan

assert_ok "Slash command prompt: detects clear confirmation" \
    detect_slash_command_prompt "$(cat <<'PANE'
Clear conversation?

❯ Yes, clear context
  Cancel
PANE
)"

assert_fail "Slash command prompt: ignores clear text without choices" \
    detect_slash_command_prompt "Use /clear later if you want a fresh context"

###############################################################################
#                 GOAL REPLACEMENT DETECTION (detect_goal_prompt)             #
###############################################################################

section "detect_goal_prompt — positive detection"

assert_ok "Goal prompt: detects Replace goal confirmation" \
    detect_goal_prompt "$(cat <<'PANE'
  Replace goal?
  New objective: win the first place in Track1 of https://www.kaggle.com/competitions/skill-lift, credentials are in .env file

› 1. Replace current goal  Set the new objective and start it now
  2. Cancel                Keep the current goal

  Press enter to confirm or esc to go back
PANE
)"

_test_goal_prompt_posix_locale() {
    LC_ALL=C detect_goal_prompt "$(cat <<'PANE'
  Replace goal?
  New objective: win Track2

› 1. Replace current goal  Set the new objective and start it now
  2. Cancel                Keep the current goal
PANE
)"
}

assert_ok "Goal prompt: detects in POSIX locale" \
    _test_goal_prompt_posix_locale

section "detect_goal_prompt — negative (no false positives)"

assert_fail "Goal prompt: ignores incidental goal text in output" \
    detect_goal_prompt "The goal is to replace the current goal handler with a new objective."

assert_fail "Goal prompt: ignores header without options" \
    detect_goal_prompt "$(cat <<'PANE'
  Replace goal?
  New objective: something
PANE
)"

assert_fail "Goal prompt: ignores options without the replace-goal header" \
    detect_goal_prompt "$(cat <<'PANE'
› 1. Replace current goal  Set the new objective and start it now
  2. Cancel                Keep the current goal
PANE
)"

###############################################################################
#              SLASH COMMAND PICKER DETECTION (detect_slash_picker)            #
###############################################################################

section "detect_slash_picker — positive detection"

_test_slash_picker_posix_locale() {
    LC_ALL=C detect_slash_picker "$(cat <<'PANE'
  Some conversation text above...

  ❯ /permissions    Set what Codex can do without asking first
    /plan           Switch to plan mode and optionally send a prompt
    /personality    Choose a communication style for responses
PANE
)"
}

# /p prefix: shows /plan, /permissions, /personality etc.
assert_ok "Slash picker: /p prefix autocomplete" \
    detect_slash_picker "$(cat <<'PANE'
  Some conversation text above...
  Codex is working on the task.

  ❯ /permissions    Set what Codex can do without asking first
    /plan           Switch to plan mode and optionally send a prompt
    /personality    Choose a communication style for responses
PANE
)"

assert_ok "Slash picker: /p prefix autocomplete in POSIX locale" \
    _test_slash_picker_posix_locale

# /c prefix: shows /compact, /changelog etc.
assert_ok "Slash picker: /c prefix autocomplete" \
    detect_slash_picker "$(cat <<'PANE'
  Previous output here.

    /compact        Summarize conversation to free tokens
    /diff           Show the Git diff including untracked files
    /model          Choose the active model and reasoning effort
PANE
)"

# Highlighted ❯ selection marker on a different item
assert_ok "Slash picker: highlighted selection marker" \
    detect_slash_picker "$(cat <<'PANE'
  Working on your request...

    /feedback       Submit logs to Codex maintainers
  ❯ /init           Generate an AGENTS.md scaffold in the current directory
    /mcp            List configured Model Context Protocol tools
PANE
)"

# Full command list (many items)
assert_ok "Slash picker: full command list" \
    detect_slash_picker "$(cat <<'PANE'
    /agent            Switch the active agent thread
    /apps             Browse apps and insert them into your prompt
    /compact          Summarize conversation to free tokens
    /diff             Show the Git diff including untracked files
    /experimental     Toggle optional experimental features
    /feedback         Submit logs to Codex maintainers
    /init             Generate an AGENTS.md scaffold
    /model            Choose the active model and reasoning effort
    /permissions      Set what Codex can do without asking first
    /plan             Switch to plan mode
    /review           Ask Codex to review your working tree
    /status           Display session configuration and token usage
PANE
)"

# Picker visible with stale conversation context above (the real false-positive scenario)
assert_ok "Slash picker: picker with stale context above" \
    detect_slash_picker "$(cat <<'PANE'
  Would you like to run the following command?
  ls /tmp
  Yes, just this once
  (approved earlier)

  ❯ /permissions    Set what Codex can do without asking first
    /plan           Switch to plan mode and optionally send a prompt
    /personality    Choose a communication style for responses
PANE
)"

section "detect_slash_picker — false positive resistance"

# Normal permission prompt — no slash picker
assert_fail "Slash picker FP: normal permission prompt" \
    detect_slash_picker "$(cat <<'PANE'
  Would you like to run the following command?
  ls -la /tmp
  Yes, just this once
  No, and tell Codex what to do differently
PANE
)"

# File paths that start with / but aren't slash commands
assert_fail "Slash picker FP: file paths with slashes" \
    detect_slash_picker "$(cat <<'PANE'
  Reading /home/user/project/src/main.rs
  Writing /tmp/output.log
  /var/log/syslog checked
PANE
)"

# Single slash command mention in conversation (below threshold of 2)
assert_fail "Slash picker FP: single slash mention" \
    detect_slash_picker "$(cat <<'PANE'
  You can use /status to see token usage.
  Let me know if you need anything else.
PANE
)"

# Code output with /path patterns
assert_fail "Slash picker FP: code with path patterns" \
    detect_slash_picker "$(cat <<'PANE'
  import { readFile } from 'fs';
  const path = '/api/users/list';
  fetch('/api/data/query');
PANE
)"

# Inline discussion mentioning commands without picker format (no 2+ space gap)
assert_fail "Slash picker FP: inline discussion of commands" \
    detect_slash_picker "$(cat <<'PANE'
  Try using /plan to enter plan mode. The /model command
  will let you choose a model. You can also use /status.
PANE
)"

# Empty content
assert_fail "Slash picker FP: empty content" \
    detect_slash_picker ""

# Yes/No prompt without picker
assert_fail "Slash picker FP: Yes/No prompt" \
    detect_slash_picker "$(cat <<'PANE'
 Would you like to run the following command?
   ls /home/user/git/codex_yolo/
 Do you want to proceed?
 > 1. Yes, just this once
   2. No, and tell Codex what to do differently
PANE
)"

section "detect_slash_picker — combined veto scenarios"

# Slash picker should veto even when stale approval options are in the window
_test_picker_vetoes_stale_approval() {
    local content
    content="$(cat <<'PANE'
  Would you like to run the following command?
  ls /tmp
  Yes, just this once
  No, and tell Codex what to do differently

  ❯ /permissions    Set what Codex can do without asking first
    /plan           Switch to plan mode and optionally send a prompt
    /personality    Choose a communication style for responses
PANE
)"
    # Picker is detected (would veto)
    detect_slash_picker "$content" || return 1
    # Prompt is also detected (stale signal)
    detect_prompt "$content" >/dev/null || true
    return 0
}
assert_ok "Combined: slash picker vetoes stale approval prompt" _test_picker_vetoes_stale_approval

# Real prompt without picker should still work
_test_real_prompt_no_picker() {
    local content
    content="$(cat <<'PANE'
  Would you like to run the following command?
  git status
  Yes, just this once
  No, and tell Codex what to do differently
PANE
)"
    # No picker detected
    if detect_slash_picker "$content"; then
        return 1
    fi
    # Prompt is detected
    detect_prompt "$content" >/dev/null
}
assert_ok "Combined: real prompt without picker still detected" _test_real_prompt_no_picker

# Slash picker should veto even when stale elicitation is in the window
_test_picker_vetoes_stale_elicitation() {
    local content
    content="$(cat <<'PANE'
  Yes, provide the requested info
  No, but continue without it

    /permissions    Set what Codex can do without asking first
    /plan           Switch to plan mode and optionally send a prompt
PANE
)"
    detect_slash_picker "$content" || return 1
    return 0
}
assert_ok "Combined: slash picker vetoes stale elicitation" _test_picker_vetoes_stale_elicitation

###############################################################################
#                   PATTERN OUTPUT VALUES                                      #
###############################################################################

section "detect_prompt — Pattern output correctness"

# Command prompt: has question + approval + context
_out="$(detect_prompt "$(make_command_prompt "ls")")"
assert_eq "Pattern: command → question+approval+context" \
    "question+approval+context" "$_out"

# Edit prompt: has question + approval + context
_out="$(detect_prompt "$(make_edit_prompt "file.py")")"
assert_eq "Pattern: edit → question+approval+context" \
    "question+approval+context" "$_out"

# Tool prompt: has question + approval (Run the tool) + context (Decline)
_out="$(detect_prompt "$(make_tool_prompt "test" "may have side effects")")"
assert_eq "Pattern: tool → question+approval+context" \
    "question+approval+context" "$_out"

# Trust prompt: has question + approval + context (prompt injection warning)
_out="$(detect_prompt "$(make_trust_prompt)")"
assert_eq "Pattern: trust → question+approval+context" \
    "question+approval+context" "$_out"

# Full access prompt: has question + approval + context (Go back)
_out="$(detect_prompt "$(make_full_access_prompt)")"
assert_eq "Pattern: full access → question+approval+context" \
    "question+approval+context" "$_out"

# Minimal prompt with only question + approval (no context denial options)
_out="$(detect_prompt "$(cat <<'PANE'
  Would you like to run the following command?
  echo "hello"
  Yes, just this once
PANE
)")"
assert_eq "Pattern: minimal question+approval → question+approval" \
    "question+approval" "$_out"

###############################################################################
#                         COOLDOWN LOGIC                                      #
###############################################################################

section "in_cooldown — Pane cooldown logic"

# Fresh pane — never approved, should NOT be in cooldown
LAST_APPROVED=()
assert_fail "Cooldown: fresh pane is not in cooldown" \
    in_cooldown "%1"

# Just approved — should be in cooldown
LAST_APPROVED=(["%1"]="$(date +%s)")
assert_ok "Cooldown: just-approved pane is in cooldown" \
    in_cooldown "%1"

# Approved 10 seconds ago — should NOT be in cooldown (> 2s)
LAST_APPROVED=(["%1"]="$(($(date +%s) - 10))")
assert_fail "Cooldown: pane approved 10s ago is not in cooldown" \
    in_cooldown "%1"

# Approved exactly at threshold
LAST_APPROVED=(["%1"]="$(($(date +%s) - 2))")
assert_fail "Cooldown: pane at exactly 2s is not in cooldown" \
    in_cooldown "%1"

# Approved 1 second ago — should be in cooldown
LAST_APPROVED=(["%1"]="$(($(date +%s) - 1))")
assert_ok "Cooldown: pane approved 1s ago is in cooldown" \
    in_cooldown "%1"

# Different panes have independent cooldowns
LAST_APPROVED=(["%1"]="$(date +%s)" ["%2"]="$(($(date +%s) - 10))")
assert_ok "Cooldown: pane %1 just approved, in cooldown" \
    in_cooldown "%1"
assert_fail "Cooldown: pane %2 approved 10s ago, not in cooldown" \
    in_cooldown "%2"

###############################################################################
#                       BUILD_AGENT_CMD                                       #
###############################################################################

section "build_agent_cmd — Command construction"

CODEX_YOLO_PERMISSION_PROFILE=""
CODEX_YOLO_ASK_FOR_APPROVAL=0
CODEX_YOLO_APPROVALS_REVIEWER="user"
CODEX_YOLO_NETWORK_ACCESS=1
CODEX_YOLO_BYPASS_CODEX_SANDBOX=0
CODEX_YOLO_FORCE_CODEX_SANDBOX=0
CODEX_YOLO_FAKE_BWRAP_DIR=""
CODEX_YOLO_FAKE_BWRAP_ENABLED=0

_out="$(build_agent_cmd "" "fix the bug")"
assert_eq "build_agent_cmd: no model" \
    "codex --sandbox workspace-write -c 'sandbox_workspace_write.network_access=true' 'fix the bug'" "$_out"

_out="$(build_agent_cmd "o4-mini" "fix the bug")"
assert_eq "build_agent_cmd: with model" \
    "codex --sandbox workspace-write -c 'sandbox_workspace_write.network_access=true' --model o4-mini 'fix the bug'" "$_out"

_out="$(build_agent_cmd "gpt-4.1" "it's a test")"
assert_eq "build_agent_cmd: single-quote escaping" \
    "codex --sandbox workspace-write -c 'sandbox_workspace_write.network_access=true' --model gpt-4.1 'it'\\''s a test'" "$_out"

_out="$(build_agent_cmd "" "simple task")"
assert_contains "build_agent_cmd: starts with codex" "$_out" "codex"

_out="$(build_agent_cmd "o3" "task")"
assert_contains "build_agent_cmd: model flag present" "$_out" "--model o3"

_out="$(build_agent_cmd "" "task with \"double quotes\"")"
assert_eq "build_agent_cmd: double quotes preserved" \
    "codex --sandbox workspace-write -c 'sandbox_workspace_write.network_access=true' 'task with \"double quotes\"'" "$_out"

# Interactive mode (no task)
_out="$(build_agent_cmd "" "")"
assert_eq "build_agent_cmd: interactive mode" \
    "codex --sandbox workspace-write -c 'sandbox_workspace_write.network_access=true'" "$_out"

_out="$(build_agent_cmd "o4-mini" "")"
assert_eq "build_agent_cmd: interactive with model" \
    "codex --sandbox workspace-write -c 'sandbox_workspace_write.network_access=true' --model o4-mini" "$_out"

CODEX_YOLO_PERMISSION_PROFILE="codex-auto-review"
_out="$(build_agent_cmd "" "fix the bug")"
assert_eq "build_agent_cmd: permission profile" \
    "codex -c 'permission_profile=\"codex-auto-review\"' 'fix the bug'" "$_out"

CODEX_YOLO_PERMISSION_PROFILE=""

CODEX_YOLO_BYPASS_CODEX_SANDBOX=1
CODEX_YOLO_FORCE_CODEX_SANDBOX=0
_out="$(build_agent_cmd "" "fix the bug")"
assert_eq "build_agent_cmd: no Codex sandbox uses explicit bypass" \
    "codex --dangerously-bypass-approvals-and-sandbox 'fix the bug'" "$_out"

CODEX_YOLO_BYPASS_CODEX_SANDBOX=0
CODEX_YOLO_FORCE_CODEX_SANDBOX=1
_out="$(build_agent_cmd "o4-mini" "fix the bug")"
assert_eq "build_agent_cmd: forced Codex sandbox uses workspace-write" \
    "codex --sandbox workspace-write -c 'sandbox_workspace_write.network_access=true' --model o4-mini 'fix the bug'" "$_out"

CODEX_YOLO_BYPASS_CODEX_SANDBOX=0
CODEX_YOLO_FORCE_CODEX_SANDBOX=0

assert_contains "launcher: defaults reasoning effort to ultra" \
    "$(sed -n '/local session_name=.*effort=/p' "$SCRIPT_DIR/codex-yolo")" \
    'effort="ultra"'

# Reasoning effort rides along as a -c override, after the model
_out="$(build_agent_cmd "gpt-6.3-astra" "fix the bug" "ultra")"
assert_eq "build_agent_cmd: effort after model" \
    "codex --sandbox workspace-write -c 'sandbox_workspace_write.network_access=true' --model gpt-6.3-astra -c 'model_reasoning_effort=\"ultra\"' 'fix the bug'" "$_out"

_out="$(build_agent_cmd "" "task" "max")"
assert_eq "build_agent_cmd: effort without model" \
    "codex --sandbox workspace-write -c 'sandbox_workspace_write.network_access=true' -c 'model_reasoning_effort=\"max\"' 'task'" "$_out"

_out="$(build_agent_cmd "gpt-5.5" "" "xhigh")"
assert_eq "build_agent_cmd: effort in interactive mode" \
    "codex --sandbox workspace-write -c 'sandbox_workspace_write.network_access=true' --model gpt-5.5 -c 'model_reasoning_effort=\"xhigh\"'" "$_out"

_out="$(build_agent_cmd "gpt-5.5" "task" "")"
assert_eq "build_agent_cmd: empty effort omits the override" \
    "codex --sandbox workspace-write -c 'sandbox_workspace_write.network_access=true' --model gpt-5.5 'task'" "$_out"

# The waiting dir rides along as a pane-environment assignment so the
# PermissionRequest hook (static command, see common.sh) can find it
_out="$(build_agent_cmd "gpt-5.5" "task" "xhigh" "/tmp/cy.log.waiting")"
assert_eq "build_agent_cmd: waiting dir env + model + effort" \
    "CODEX_YOLO_WAITING_DIR='/tmp/cy.log.waiting' codex --sandbox workspace-write -c 'sandbox_workspace_write.network_access=true' --model gpt-5.5 -c 'model_reasoning_effort=\"xhigh\"' 'task'" "$_out"

_out="$(build_agent_cmd "" "" "" "/tmp/it's.waiting")"
assert_eq "build_agent_cmd: waiting dir single-quote escaping" \
    "CODEX_YOLO_WAITING_DIR='/tmp/it'\\''s.waiting' codex --sandbox workspace-write -c 'sandbox_workspace_write.network_access=true'" "$_out"

section "build_exec_agent_cmd — Worktree command construction"

CODEX_YOLO_ASK_FOR_APPROVAL=1
_out="$(build_exec_agent_cmd "" "fix the bug")"
assert_eq "build_exec_agent_cmd: approval flags precede exec subcommand" \
    "codex --sandbox workspace-write --ask-for-approval on-request -c 'approvals_reviewer=\"user\"' -c 'sandbox_workspace_write.network_access=true' exec 'fix the bug'" "$_out"
CODEX_YOLO_ASK_FOR_APPROVAL=0

_out="$(build_exec_agent_cmd "" "fix the bug")"
assert_eq "build_exec_agent_cmd: no model" \
    "codex exec --sandbox workspace-write -c 'sandbox_workspace_write.network_access=true' 'fix the bug'" "$_out"

_out="$(build_exec_agent_cmd "gpt-5" "fix the bug")"
assert_eq "build_exec_agent_cmd: with model" \
    "codex exec --sandbox workspace-write -c 'sandbox_workspace_write.network_access=true' --model gpt-5 'fix the bug'" "$_out"

_out="$(build_exec_agent_cmd "o3" "it's a test")"
assert_eq "build_exec_agent_cmd: single-quote escaping" \
    "codex exec --sandbox workspace-write -c 'sandbox_workspace_write.network_access=true' --model o3 'it'\\''s a test'" "$_out"

_out="$(build_exec_agent_cmd "" "task")"
assert_contains "build_exec_agent_cmd: uses codex exec" "$_out" "codex exec"

CODEX_YOLO_PERMISSION_PROFILE="full-access"
_out="$(build_exec_agent_cmd "" "fix the bug")"
assert_eq "build_exec_agent_cmd: permission profile" \
    "codex exec -c 'permission_profile=\"full-access\"' 'fix the bug'" "$_out"

CODEX_YOLO_PERMISSION_PROFILE=""

CODEX_YOLO_BYPASS_CODEX_SANDBOX=1
_out="$(build_exec_agent_cmd "" "fix the bug")"
assert_eq "build_exec_agent_cmd: no Codex sandbox uses explicit bypass" \
    "codex exec --sandbox workspace-write --dangerously-bypass-approvals-and-sandbox 'fix the bug'" "$_out"

CODEX_YOLO_BYPASS_CODEX_SANDBOX=0
CODEX_YOLO_FORCE_CODEX_SANDBOX=1
_out="$(build_exec_agent_cmd "gpt-5" "fix the bug")"
assert_eq "build_exec_agent_cmd: forced Codex sandbox keeps sandboxed exec" \
    "codex exec --sandbox workspace-write -c 'sandbox_workspace_write.network_access=true' --model gpt-5 'fix the bug'" "$_out"

CODEX_YOLO_BYPASS_CODEX_SANDBOX=0
CODEX_YOLO_FORCE_CODEX_SANDBOX=0

_out="$(build_exec_agent_cmd "gpt-5.5" "fix the bug" "xhigh")"
assert_eq "build_exec_agent_cmd: effort after model" \
    "codex exec --sandbox workspace-write -c 'sandbox_workspace_write.network_access=true' --model gpt-5.5 -c 'model_reasoning_effort=\"xhigh\"' 'fix the bug'" "$_out"

_out="$(build_exec_agent_cmd "gpt-6.3-astra" "fix the bug" "ultra")"
assert_eq "build_exec_agent_cmd: ultra effort for worktree resolver" \
    "codex exec --sandbox workspace-write -c 'sandbox_workspace_write.network_access=true' --model gpt-6.3-astra -c 'model_reasoning_effort=\"ultra\"' 'fix the bug'" "$_out"

_out="$(build_exec_agent_cmd "" "task" "")"
assert_eq "build_exec_agent_cmd: empty effort omits the override" \
    "codex exec --sandbox workspace-write -c 'sandbox_workspace_write.network_access=true' 'task'" "$_out"

CODEX_YOLO_FAKE_BWRAP_DIR=""
CODEX_YOLO_FAKE_BWRAP_ENABLED=0
CODEX_YOLO_PERMISSION_PROFILE=""

section "codex-yolo — Startup Auto-review reconciliation"

_test_should_reconcile_auto_review_interactive() {
    CODEX_YOLO_PERMISSION_PROFILE="codex-auto-review"
    codex_yolo_should_reconcile_auto_review 0 1 ""
}
assert_ok "startup reconciliation: enabled for standard interactive Auto-review" _test_should_reconcile_auto_review_interactive

_test_should_not_reconcile_for_task() {
    CODEX_YOLO_PERMISSION_PROFILE="codex-auto-review"
    ! codex_yolo_should_reconcile_auto_review 0 1 "fix the bug"
}
assert_ok "startup reconciliation: skips prompted task sessions" _test_should_not_reconcile_for_task

_test_should_not_reconcile_for_worktree() {
    CODEX_YOLO_PERMISSION_PROFILE="codex-auto-review"
    ! codex_yolo_should_reconcile_auto_review 1 1 ""
}
assert_ok "startup reconciliation: skips worktree mode" _test_should_not_reconcile_for_worktree

_test_should_not_reconcile_for_full_access() {
    CODEX_YOLO_PERMISSION_PROFILE="full-access"
    ! codex_yolo_should_reconcile_auto_review 0 1 ""
}
assert_ok "startup reconciliation: skips non-Auto-review profile" _test_should_not_reconcile_for_full_access

CODEX_YOLO_PERMISSION_PROFILE=""

section "control-pane — Slash command parsing"

_out="$(control_parse_interval "1h")"
assert_eq "control_parse_interval: 1h" "3600" "$_out"

_out="$(control_parse_interval "30m")"
assert_eq "control_parse_interval: 30m" "1800" "$_out"

_out="$(control_parse_interval "90s")"
assert_eq "control_parse_interval: 90s" "90" "$_out"

_out="$(control_parse_interval "1d")"
assert_eq "control_parse_interval: 1d" "86400" "$_out"

assert_fail "control_parse_interval: rejects missing amount" \
    control_parse_interval "h"

assert_fail "control_parse_interval: rejects unknown unit" \
    control_parse_interval "1x"

assert_fail "control_parse_interval: rejects zero interval" \
    control_parse_interval "0m"

_test_control_parse_loop_command() {
    local parsed
    parsed="$(control_parse_loop_command "/loop 1h Continue experiments and push best submission")" || return 1
    [[ "$parsed" == $'1h\t3600\tContinue experiments and push best submission' ]]
}
assert_ok "control_parse_loop_command: parses interval and prompt" _test_control_parse_loop_command

_test_control_parse_loop_preserves_prompt_spacing() {
    local parsed
    parsed="$(control_parse_loop_command "/loop 30m   Run tests, commit, and push if green")" || return 1
    [[ "$parsed" == $'30m\t1800\tRun tests, commit, and push if green' ]]
}
assert_ok "control_parse_loop_command: trims separator spaces" _test_control_parse_loop_preserves_prompt_spacing

_test_control_parse_loop_plan_command() {
    local parsed
    parsed="$(control_parse_loop_command "/loop 1h /plan Draft the next implementation plan")" || return 1
    [[ "$parsed" == $'1h\t3600\t/plan Draft the next implementation plan' ]]
}
assert_ok "control_parse_loop_command: parses looped /plan command" _test_control_parse_loop_plan_command

assert_ok "control_is_plan_command: detects /plan with prompt" \
    control_is_plan_command "/plan Draft the next implementation plan"

assert_fail "control_is_plan_command: rejects non-plan slash prefix" \
    control_is_plan_command "/planner Draft the next implementation plan"

assert_fail "control_parse_loop_command: rejects missing prompt" \
    control_parse_loop_command "/loop 1h"

assert_fail "control_parse_loop_command: rejects invalid interval" \
    control_parse_loop_command "/loop 1x retry"

_test_control_plan_collects_pasted_lines() {
    (
        local collected
        CODEX_YOLO_CONTROL_PLAN_PASTE=1
        CONTROL_PLAN_PASTE_GRACE=0.01
        collected="$(control_collect_plan_prompt "first line" <<'PANE'
second line

fourth line
PANE
)"
        [[ "$collected" == $'first line\nsecond line\n\nfourth line' ]]
    )
}
assert_ok "control_collect_plan_prompt: collects pasted multiline prompt" _test_control_plan_collects_pasted_lines

_test_control_plan_collects_unterminated_final_line() {
    (
        local collected
        CODEX_YOLO_CONTROL_PLAN_PASTE=1
        CONTROL_PLAN_PASTE_GRACE=0.01
        collected="$(printf 'second line\nImprove your best submission, submit the best local submission for this task' | control_collect_plan_prompt "first line")"
        [[ "$collected" == $'first line\nsecond line\nImprove your best submission, submit the best local submission for this task' ]]
    )
}
assert_ok "control_collect_plan_prompt: preserves pasted final line without trailing newline" _test_control_plan_collects_unterminated_final_line

_test_control_plan_does_not_collect_non_tty_by_default() {
    (
        local collected
        collected="$(control_collect_plan_prompt "first line" <<'PANE'
second line
PANE
)"
        [[ "$collected" == "first line" ]]
    )
}
assert_ok "control_collect_plan_prompt: leaves piped input line-by-line" _test_control_plan_does_not_collect_non_tty_by_default

_test_control_read_line_non_tty_fallback() {
    (
        local output line
        output="$(printf '/help\n' | {
            control_read_line line || exit 1
            printf 'LINE:%s' "$line"
        })"
        [[ "$output" == "codex-yolo> LINE:/help" ]]
    )
}
assert_ok "control_read_line: plain read fallback for non-TTY input" _test_control_read_line_non_tty_fallback

_test_control_loop_command_collects_pasted_prompt() {
    (
        local captured expected
        CODEX_YOLO_CONTROL_PLAN_PASTE=1
        CONTROL_PLAN_PASTE_GRACE=0.01

        control_start_loop() {
            printf '%s\t%s\t%s' "$1" "$2" "$3"
        }

        captured="$(control_handle_command "/loop 1h /plan https://example.com/competition" <<'PANE'
### Continue previous work
### Use Playwright
Good luck!
PANE
)"
        expected=$'1h\t3600\t/plan https://example.com/competition\n### Continue previous work\n### Use Playwright\nGood luck!'
        [[ "$captured" == "$expected" ]]
    )
}
assert_ok "control-pane: /loop command collects pasted multiline prompt" _test_control_loop_command_collects_pasted_prompt

_test_control_parse_queue_double_array() {
    control_parse_queue_items '["/status", "/clear", "plain prompt"]' || return 1
    [[ "${#CONTROL_QUEUE_PARSED_ITEMS[@]}" == "3" ]] && \
    [[ "${CONTROL_QUEUE_PARSED_ITEMS[0]}" == "/status" ]] && \
    [[ "${CONTROL_QUEUE_PARSED_ITEMS[1]}" == "/clear" ]] && \
    [[ "${CONTROL_QUEUE_PARSED_ITEMS[2]}" == "plain prompt" ]]
}
assert_ok "control_parse_queue_items: parses double-quoted array" _test_control_parse_queue_double_array

_test_control_parse_queue_single_array() {
    control_parse_queue_items "['item1', 'item2', '/plan item3']" || return 1
    [[ "${#CONTROL_QUEUE_PARSED_ITEMS[@]}" == "3" ]] && \
    [[ "${CONTROL_QUEUE_PARSED_ITEMS[0]}" == "item1" ]] && \
    [[ "${CONTROL_QUEUE_PARSED_ITEMS[2]}" == "/plan item3" ]]
}
assert_ok "control_parse_queue_items: parses single-quoted array" _test_control_parse_queue_single_array

_test_control_parse_queue_triple_double_array() {
    local input
    input=$'["""item1\nitem1""", """item2\nitem2"""]'
    control_parse_queue_items "$input" || return 1
    [[ "${#CONTROL_QUEUE_PARSED_ITEMS[@]}" == "2" ]] && \
    [[ "${CONTROL_QUEUE_PARSED_ITEMS[0]}" == $'item1\nitem1' ]] && \
    [[ "${CONTROL_QUEUE_PARSED_ITEMS[1]}" == $'item2\nitem2' ]]
}
assert_ok "control_parse_queue_items: parses triple double-quoted multiline array" _test_control_parse_queue_triple_double_array

_test_control_parse_queue_user_multiline_example() {
    local input
    input=$'["""/plan write a \nsnake game""",\n"""how does \nit work?"""]'
    control_parse_queue_items "$input" || return 1
    [[ "${#CONTROL_QUEUE_PARSED_ITEMS[@]}" == "2" ]] && \
    [[ "${CONTROL_QUEUE_PARSED_ITEMS[0]}" == $'/plan write a \nsnake game' ]] && \
    [[ "${CONTROL_QUEUE_PARSED_ITEMS[1]}" == $'how does \nit work?' ]]
}
assert_ok "control_parse_queue_items: parses multiline slash-command queue example" _test_control_parse_queue_user_multiline_example

_test_control_parse_queue_cr_pasted_multiline_example() {
    local input
    input=$'["""/plan\rwrite a plan""",\r"""execute\rthe plan"""]'
    control_parse_queue_items "$input" || return 1
    [[ "${#CONTROL_QUEUE_PARSED_ITEMS[@]}" == "2" ]] && \
    [[ "${CONTROL_QUEUE_PARSED_ITEMS[0]}" == $'/plan\nwrite a plan' ]] && \
    [[ "${CONTROL_QUEUE_PARSED_ITEMS[1]}" == $'execute\nthe plan' ]] && \
    control_is_plan_command "${CONTROL_QUEUE_PARSED_ITEMS[0]}"
}
assert_ok "control_parse_queue_items: normalizes CR-only pasted multiline queue" _test_control_parse_queue_cr_pasted_multiline_example

_test_control_parse_queue_triple_single_array() {
    local input
    input=$"['''item1
item1''', '''item2
item2''']"
    control_parse_queue_items "$input" || return 1
    [[ "${#CONTROL_QUEUE_PARSED_ITEMS[@]}" == "2" ]] && \
    [[ "${CONTROL_QUEUE_PARSED_ITEMS[0]}" == $'item1\nitem1' ]] && \
    [[ "${CONTROL_QUEUE_PARSED_ITEMS[1]}" == $'item2\nitem2' ]]
}
assert_ok "control_parse_queue_items: parses triple single-quoted multiline array" _test_control_parse_queue_triple_single_array

assert_fail "control_parse_queue_items: rejects bare comma list" \
    control_parse_queue_items "item1, item2"

assert_fail "control_parse_queue_items: rejects unquoted array items" \
    control_parse_queue_items "[item1, item2]"

assert_fail "control_parse_queue_items: rejects empty array" \
    control_parse_queue_items "[]"

assert_fail "control_parse_queue_items: rejects trailing comma" \
    control_parse_queue_items '["item1",]'

_test_control_queue_array_needs_more() {
    control_queue_array_needs_more $'["""/plan write a \nsnake game"""'
}
assert_ok "control_queue_array_needs_more: detects incomplete multiline array" _test_control_queue_array_needs_more

assert_fail "control_queue_array_needs_more: complete multiline array does not need more" \
    control_queue_array_needs_more $'["""/plan write a \nsnake game"""]'

_test_control_queue_command_collects_multiline_array() {
    (
        local captured expected
        CODEX_YOLO_CONTROL_PLAN_PASTE=0

        control_start_queue() {
            printf '%s\t%s\t%s\t%s' \
                "$1" \
                "${#CONTROL_QUEUE_PARSED_ITEMS[@]}" \
                "${CONTROL_QUEUE_PARSED_ITEMS[0]}" \
                "${CONTROL_QUEUE_PARSED_ITEMS[1]}"
        }

captured="$(control_handle_command '/queue ["""/plan write a ' <<'PANE'
snake game""",
"""how does
it work?"""]
PANE
)"
        expected=$'once\t2\t/plan write a \nsnake game\thow does\nit work?'
        [[ "$captured" == "$expected" ]]
    )
}
assert_ok "control-pane: /queue command collects multiline array continuations" _test_control_queue_command_collects_multiline_array

_test_control_loop_queue_collects_multiline_array() {
    (
        local captured expected
        CODEX_YOLO_CONTROL_PLAN_PASTE=0
        tmux() {
            case "$1" in
                list-windows)
                    printf 'agent-1\n'
                    ;;
            esac
        }
        control_start_queue() {
            printf '%s\t%s\t%s\t%s\t%s' \
                "$1" \
                "${#CONTROL_QUEUE_PARSED_ITEMS[@]}" \
                "$3" \
                "$4" \
                "${CONTROL_QUEUE_PARSED_ITEMS[0]}"
        }
        SESSION_NAME="sess"
        AUDIT_LOG="$(mktemp)"
        SESSION_MODE="standard"
        captured="$(control_start_loop "1h" "3600" '/queue ["""first' <<'PANE'
line""",
"""second
line"""]
PANE
)"
        rm -f "$AUDIT_LOG"
        expected=$'loop\t2\t1h\t3600\tfirst\nline'
        [[ "$captured" == "$expected" ]]
    )
}
assert_ok "control-pane: /loop /queue collects multiline array continuations" _test_control_loop_queue_collects_multiline_array

_test_control_queue_state_mutations() {
    (
        local state_dir items count second_item
        state_dir="$(mktemp -d)"
        items=("one" "two" "three")
        control_queue_init_state "$state_dir" items || exit 1
        QUEUE_STATE_DIRS[77]="$state_dir"
        QUEUE_PIDS[77]="$$"

        CONTROL_QUEUE_PARSED_ITEMS=("four")
        control_queue_add_items 77 CONTROL_QUEUE_PARSED_ITEMS >/dev/null || exit 1
        control_queue_edit_item 77 2 "two edited" >/dev/null || exit 1
        control_queue_remove_items 77 3-4 >/dev/null || exit 1
        control_queue_dequeue_item 77 >/dev/null || exit 1

        count="$(wc -l < "$state_dir/order")"
        second_item="$(cat "$state_dir/items/2")"
        unset "QUEUE_STATE_DIRS[77]" "QUEUE_PIDS[77]"
        rm -rf "$state_dir"

        [[ "$count" == "1" ]] && [[ "$second_item" == "two edited" ]]
    )
}
assert_ok "control_queue: add edit remove and dequeue pending items" _test_control_queue_state_mutations

_test_control_queue_rejects_running_edit() {
    (
        local state_dir items
        state_dir="$(mktemp -d)"
        items=("one" "two")
        control_queue_init_state "$state_dir" items || exit 1
        QUEUE_STATE_DIRS[78]="$state_dir"
        QUEUE_PIDS[78]="$$"
        printf 'running\n' > "$state_dir/status"
        printf '1\n' > "$state_dir/current_pos"
        printf '2\n' > "$state_dir/next_pos"

        if control_queue_edit_item 78 1 "nope" >/dev/null 2>&1; then
            rm -rf "$state_dir"
            exit 1
        fi
        unset "QUEUE_STATE_DIRS[78]" "QUEUE_PIDS[78]"
        rm -rf "$state_dir"
    )
}
assert_ok "control_queue: rejects editing running item" _test_control_queue_rejects_running_edit

_test_control_queue_edit_requires_one_item() {
    (
        local output
        control_queue_edit_item() {
            return 0
        }
        output="$(control_handle_queue_command 'edit 1 2 ["a", "b"]' 2>&1 || true)"
        [[ "$output" == *"requires exactly one"* ]]
    )
}
assert_ok "control-pane: /queue edit requires one array item" _test_control_queue_edit_requires_one_item

_test_control_send_queue_slash_arms_marker() {
    (
        local calls audit marker log marker_content
        calls="$(mktemp)"
        audit="$(mktemp)"
        marker="${audit}.slash-approval"

        tmux() {
            case "$1" in
                list-windows)
                    printf 'agent-1\n'
                    ;;
                display-message)
                    printf '%%9\n'
                    ;;
                send-keys)
                    printf '%s\n' "$*" >> "$calls"
                    ;;
            esac
        }

        CONTROL_SUBMIT_DELAY=0
        control_send_queue_item "sess" "$audit" "agent-1" "/clear" 3 1 >/dev/null || exit 1
        log="$(cat "$calls")"
        marker_content="$(cat "$marker")"
        rm -f "$calls" "$audit" "$marker"

        [[ "$log" == *"send-keys -t sess:agent-1 -l /clear"* ]] && \
        [[ "$log" == *"send-keys -t sess:agent-1 Enter"* ]] && \
        [[ "$marker_content" == %9$'\t'* ]]
    )
}
assert_ok "control_queue: slash item arms scoped approval marker" _test_control_send_queue_slash_arms_marker

_test_control_loop_queue_routes_to_queue_scheduler() {
    (
        local captured
        tmux() {
            case "$1" in
                list-windows)
                    printf 'agent-1\n'
                    ;;
            esac
        }
        control_start_queue() {
            printf '%s\t%s\t%s\t%s\t%s' "$1" "${#CONTROL_QUEUE_PARSED_ITEMS[@]}" "$3" "$4" "$6"
        }
        SESSION_NAME="sess"
        AUDIT_LOG="$(mktemp)"
        SESSION_MODE="standard"
        captured="$(control_start_loop "1h" "3600" '/queue ["a", "b"]')"
        rm -f "$AUDIT_LOG"
        [[ "$captured" == $'loop\t2\t1h\t3600\t/queue ["a", "b"]' ]]
    )
}
assert_ok "control-pane: /loop routes queued payloads to queue scheduler" _test_control_loop_queue_routes_to_queue_scheduler

_test_control_loop_queue_normalizes_cr_payload() {
    (
        SESSION_MODE="standard"
        SESSION_NAME="sess"
        AUDIT_LOG="$(mktemp)"
        NEXT_LOOP_ID=1
        NEXT_QUEUE_ID=1
        tmux() {
            case "$1" in
                list-windows)
                    printf 'agent-1\n'
                    ;;
            esac
        }
        control_start_queue() {
            local plan_item=0
            control_is_plan_command "${CONTROL_QUEUE_PARSED_ITEMS[0]}" && plan_item=1
            printf '%s\t%s\t%s\t%s\t%s' \
                "$1" \
                "${#CONTROL_QUEUE_PARSED_ITEMS[@]}" \
                "${CONTROL_QUEUE_PARSED_ITEMS[0]}" \
                "${CONTROL_QUEUE_PARSED_ITEMS[1]}" \
                "$plan_item"
        }

        captured="$(control_start_loop "1h" "3600" $'/queue ["""/plan\rfirst""",\r"""second\rline"""]')"
        rm -f "$AUDIT_LOG"
        [[ "$captured" == $'loop\t2\t/plan\nfirst\tsecond\nline\t1' ]]
    )
}
assert_ok "control-pane: /loop /queue normalizes CR-only pasted payload" _test_control_loop_queue_normalizes_cr_payload

_test_control_loop_queue_visible_and_cancelable_from_loops() {
    (
        local audit list_output cancel_output queues_output
        audit="$(mktemp)"

        tmux() {
            case "$1" in
                list-windows)
                    printf 'agent-1\n'
                    ;;
            esac
        }
        control_queue_worker() {
            while true; do
                sleep 1
            done
        }

        SESSION_NAME="sess"
        AUDIT_LOG="$audit"
        SESSION_MODE="standard"
        LOOP_PIDS=()
        LOOP_INTERVALS=()
        LOOP_SECONDS=()
        LOOP_PROMPTS=()
        LOOP_TARGETS=()
        LOOP_TYPES=()
        LOOP_QUEUE_IDS=()
        QUEUE_PIDS=()
        QUEUE_INTERVALS=()
        QUEUE_SECONDS=()
        QUEUE_TARGETS=()
        QUEUE_TYPES=()
        QUEUE_STATE_DIRS=()
        QUEUE_LOOP_IDS=()
        NEXT_LOOP_ID=1
        NEXT_QUEUE_ID=1

        CONTROL_QUEUE_PARSED_ITEMS=("/clear" "what time?")
        control_start_queue "loop" CONTROL_QUEUE_PARSED_ITEMS "15s" "15" "" '/queue ["/clear", "what time?"]' >/dev/null || exit 1
        list_output="$(control_list_loops)"
        cancel_output="$(control_cancel_loop 1)"
        queues_output="$(control_list_queues)"
        rm -f "$audit"

        [[ "$list_output" == *'#1 every 15s to agent-1: /queue ["/clear", "what time?"] (queue #1)'* ]] && \
        [[ "$cancel_output" == "canceled loop #1" ]] && \
        [[ "$queues_output" == "no active queues" ]]
    )
}
assert_ok "control-pane: looped queue appears in /loops and cancels via /loops cancel" _test_control_loop_queue_visible_and_cancelable_from_loops

_test_control_queue_worker_sends_items_in_order() {
    (
        local calls audit state_dir items log first_send second_send first_wait
        calls="$(mktemp)"
        audit="$(mktemp)"
        state_dir="$(mktemp -d)"
        items=("first" "second")
        control_queue_init_state "$state_dir" items || exit 1

        tmux() {
            case "$1" in
                has-session)
                    return 0
                    ;;
                list-windows)
                    printf 'agent-1\n'
                    ;;
                send-keys)
                    printf '%s\n' "$*" >> "$calls"
                    ;;
            esac
        }
        control_wait_for_agent_idle() {
            printf 'WAIT:%s\n' "$5" >> "$calls"
            return 0
        }

        CONTROL_SUBMIT_DELAY=0
        control_queue_worker "sess" "$audit" 5 "$state_dir" "agent-1" "" "" "once"
        log="$(cat "$calls")"
        first_send="$(printf '%s\n' "$log" | grep -n -- "-l first" | cut -d: -f1)"
        first_wait="$(printf '%s\n' "$log" | grep -n -- "WAIT:1" | cut -d: -f1)"
        second_send="$(printf '%s\n' "$log" | grep -n -- "-l second" | cut -d: -f1)"
        rm -f "$calls" "$audit"
        rm -rf "$state_dir"

        [[ -n "$first_send" && -n "$first_wait" && -n "$second_send" ]] && \
        (( first_send < first_wait && first_wait < second_send ))
    )
}
assert_ok "control_queue_worker: waits between queued items" _test_control_queue_worker_sends_items_in_order

_test_control_idle_detects_status_footer_after_prompt() {
    control_codex_idle_visible "$(cat <<'PANE'
╭────────────────────────────────────────────────────╮
│ >_ OpenAI Codex (v0.128.0)                         │
│                                                    │
│ model:     gpt-5.5 xhigh   fast   /model to change │
│ directory: ~                                       │
╰────────────────────────────────────────────────────╯


› Implement {feature}

  gpt-5.5 xhigh fast · ~ · Context 100% left · Context 0% used · 0 in · 0 out





PANE
)"
}
assert_ok "control_codex_idle_visible: detects prompt before Codex status footer" _test_control_idle_detects_status_footer_after_prompt

_test_control_idle_rejects_active_codex_status_footer() {
    ! control_codex_idle_visible "$(cat <<'PANE'
• Ran bash test_approver.sh "control-pane"
  └ All 24 tests passed

◦ Working (3m 07s • esc to interrupt)


› Explain this codebase

  gpt-5.5 xhigh fast · ~/codex-yolo · Context 74% left · Context 26% used · 860K in · 7.26K out
PANE
)"
}
assert_ok "control_codex_idle_visible: rejects active Codex footer layout" _test_control_idle_rejects_active_codex_status_footer

section "control-pane — Permissions Auto-review"

_permissions_page_current="$(cat <<'PANE'
Update Model Permissions

  Default
  Auto-review (current)
  Full Access (disabled)
PANE
)"

_permissions_page_default="$(cat <<'PANE'
Update Model Permissions

  Default (current)
  Auto-review
  Full Access (disabled)
PANE
)"

assert_ok "permissions page: detects Auto-review current" \
    control_permissions_auto_review_current "$_permissions_page_current"

assert_ok "permissions page: detects Auto-review needs changing" \
    control_permissions_needs_auto_review "$_permissions_page_default"

assert_fail "permissions page: current does not need changing" \
    control_permissions_needs_auto_review "$_permissions_page_current"

assert_fail "permissions page: refuses non-permissions pane" \
    control_permissions_needs_auto_review "normal chat output"

assert_ok "permissions busy: detects disabled while task in progress" \
    control_permissions_command_busy "_ '/permissions' is disabled while a task is in progress."

assert_fail "permissions busy: ignores unrelated task progress text" \
    control_permissions_command_busy "a task is in progress"

assert_ok "permissions startup: detects Codex TUI readiness" \
    control_codex_tui_visible "OpenAI Codex"$'\n'"model: gpt-5.5 /model to change"

assert_ok "permissions startup: detects first-run welcome gate" \
    control_codex_welcome_continue_visible "Welcome to Codex"$'\n'"Press enter to continue"

_codex_sign_in_prompt="$(cat <<'PANE'
Welcome to Codex, OpenAI's command-line coding agent

Sign in with ChatGPT to use Codex as part of your paid plan
or connect an API key for usage-based billing

> 1. Sign in with ChatGPT
     Usage included with Plus, Pro, Business, and Enterprise plans

  2. Sign in with Device Code
     Sign in from another device with a one-time code

  3. Provide your own API key
     Pay for what you use

Press enter to continue
PANE
)"

assert_ok "permissions startup: detects Codex sign-in chooser" \
    control_codex_sign_in_visible "$_codex_sign_in_prompt"

assert_fail "permissions startup: does not continue sign-in chooser" \
    control_codex_welcome_continue_visible "$_codex_sign_in_prompt"

_test_control_welcome_ignores_stale_scrollback() {
    local content
    content="$(cat <<'PANE'
Welcome to Codex
Press enter to continue

old scrollback line 1
old scrollback line 2
old scrollback line 3
old scrollback line 4
old scrollback line 5
old scrollback line 6
old scrollback line 7
old scrollback line 8
old scrollback line 9
old scrollback line 10
old scrollback line 11
old scrollback line 12
old scrollback line 13
old scrollback line 14
old scrollback line 15
old scrollback line 16
old scrollback line 17
old scrollback line 18
old scrollback line 19
old scrollback line 20
old scrollback line 21
old scrollback line 22
old scrollback line 23
old scrollback line 24
old scrollback line 25
old scrollback line 26
old scrollback line 27
old scrollback line 28
old scrollback line 29
old scrollback line 30
╭──────────────────────────────────────────────╮
│ >_ OpenAI Codex                              │
│ model:     gpt-5.5   fast   /model to change │
╰──────────────────────────────────────────────╯

› Improve documentation in @filename

  Ready
PANE
)"

    ! control_codex_welcome_continue_visible "$content"
}
assert_ok "permissions startup: ignores stale welcome scrollback" _test_control_welcome_ignores_stale_scrollback

_test_control_permissions_select_auto_review_keys() {
    (
        local calls log
        calls="$(mktemp)"

        tmux() {
            case "$1" in
                send-keys)
                    printf '%s\n' "$*" >> "$calls"
                    ;;
            esac
        }

        CONTROL_PERMISSIONS_AUTO_REVIEW_RESET_STEPS=3
        control_permissions_select_auto_review "sess:agent-1" || exit 1

        log="$(cat "$calls")"
        rm -f "$calls"

        [[ "$log" == *"send-keys -t sess:agent-1 Up Up Up Down Enter"* ]]
    )
}
assert_ok "permissions command: selects Auto-review without Home key" _test_control_permissions_select_auto_review_keys

_test_control_permissions_select_sequence() {
    (
        local calls audit log audit_log
        calls="$(mktemp)"
        audit="$(mktemp)"

        tmux() {
            case "$1" in
                list-windows)
                    printf 'agent-1\n'
                    ;;
                capture-pane)
                    if [[ -s "$calls" ]]; then
                        cat <<'PANE'
Update Model Permissions

  Default (current)
  Auto-review
  Full Access (disabled)
PANE
                    else
                        printf 'normal chat\n'
                    fi
                    ;;
                send-keys)
                    printf '%s\n' "$*" >> "$calls"
                    ;;
            esac
        }

        CONTROL_SUBMIT_DELAY=0
        CONTROL_PERMISSIONS_DELAY=0
        control_set_auto_review "sess" "$audit" "agent-1" >/dev/null || exit 1

        log="$(cat "$calls")"
        audit_log="$(cat "$audit")"
        rm -f "$calls" "$audit"

        [[ "$log" == *"send-keys -t sess:agent-1 -l /permissions"* ]] && \
        [[ "$log" == *"send-keys -t sess:agent-1 Enter"* ]] && \
        [[ "$log" == *"send-keys -t sess:agent-1 Up Up Up Up Up Up Down Enter"* ]] && \
        [[ "$log" == *"send-keys -t sess:agent-1 Escape"* ]] && \
        [[ "$audit_log" == *"PERMISSIONS auto-review selected: agent-1"* ]]
    )
}
assert_ok "permissions command: selects Auto-review row" _test_control_permissions_select_sequence

_test_control_permissions_already_current_escapes() {
    (
        local calls audit log audit_log
        calls="$(mktemp)"
        audit="$(mktemp)"

        tmux() {
            case "$1" in
                list-windows)
                    printf 'agent-1\n'
                    ;;
                capture-pane)
                    cat <<'PANE'
Update Model Permissions

  Default
  Auto-review (current)
  Full Access (disabled)
PANE
                    ;;
                send-keys)
                    printf '%s\n' "$*" >> "$calls"
                    ;;
            esac
        }

        CONTROL_SUBMIT_DELAY=0
        CONTROL_PERMISSIONS_DELAY=0
        control_set_auto_review "sess" "$audit" "agent-1" >/dev/null || exit 1

        log="$(cat "$calls")"
        audit_log="$(cat "$audit")"
        rm -f "$calls" "$audit"

        [[ "$log" != *"-l /permissions"* ]] && \
        [[ "$log" != *"Down Enter"* ]] && \
        [[ "$log" == *"send-keys -t sess:agent-1 Escape"* ]] && \
        [[ "$audit_log" == *"PERMISSIONS auto-review already current: agent-1"* ]]
    )
}
assert_ok "permissions command: exits when Auto-review already current" _test_control_permissions_already_current_escapes

_test_control_permissions_refuses_wrong_page() {
    (
        local calls audit log audit_log
        calls="$(mktemp)"
        audit="$(mktemp)"

        tmux() {
            case "$1" in
                list-windows)
                    printf 'agent-1\n'
                    ;;
                capture-pane)
                    printf 'normal chat\n'
                    ;;
                send-keys)
                    printf '%s\n' "$*" >> "$calls"
                    ;;
            esac
        }

        CONTROL_SUBMIT_DELAY=0
        CONTROL_PERMISSIONS_DELAY=0
        if control_set_auto_review "sess" "$audit" "agent-1" >/dev/null; then
            exit 1
        fi

        log="$(cat "$calls")"
        audit_log="$(cat "$audit")"
        rm -f "$calls" "$audit"

        [[ "$log" == *"send-keys -t sess:agent-1 -l /permissions"* ]] && \
        [[ "$log" == *"send-keys -t sess:agent-1 Enter"* ]] && \
        [[ "$log" != *"Down Enter"* ]] && \
        [[ "$audit_log" == *"PERMISSIONS auto-review page not visible: agent-1"* ]]
    )
}
assert_ok "permissions command: refuses when page is not visible" _test_control_permissions_refuses_wrong_page

_test_control_permissions_busy_returns_retry() {
    (
        local calls audit log audit_log rc
        calls="$(mktemp)"
        audit="$(mktemp)"

        tmux() {
            case "$1" in
                list-windows)
                    printf 'agent-1\n'
                    ;;
                capture-pane)
                    if [[ -s "$calls" ]]; then
                        printf "_ '/permissions' is disabled while a task is in progress.\n"
                    else
                        printf 'normal chat\n'
                    fi
                    ;;
                send-keys)
                    printf '%s\n' "$*" >> "$calls"
                    ;;
            esac
        }

        CONTROL_SUBMIT_DELAY=0
        CONTROL_PERMISSIONS_DELAY=0
        CONTROL_PERMISSIONS_OPEN_ATTEMPTS=1
        control_set_auto_review "sess" "$audit" "agent-1" >/dev/null
        rc=$?

        log="$(cat "$calls")"
        audit_log="$(cat "$audit")"
        rm -f "$calls" "$audit"

        [[ "$rc" == "2" ]] && \
        [[ "$log" == *"send-keys -t sess:agent-1 -l /permissions"* ]] && \
        [[ "$log" == *"send-keys -t sess:agent-1 Enter"* ]] && \
        [[ "$log" != *"Down Enter"* ]] && \
        [[ "$log" != *"Escape"* ]] && \
        [[ "$audit_log" == *"PERMISSIONS auto-review busy: agent-1"* ]]
    )
}
assert_ok "permissions command: reports busy as retryable" _test_control_permissions_busy_returns_retry

_test_control_permissions_startup_waits_until_ready() {
    (
        local calls audit counter log audit_log captures
        calls="$(mktemp)"
        audit="$(mktemp)"
        counter="$(mktemp)"
        printf '0' > "$counter"

        tmux() {
            case "$1" in
                list-windows)
                    printf 'agent-1\n'
                    ;;
                capture-pane)
                    captures="$(cat "$counter")"
                    captures=$((captures + 1))
                    printf '%s' "$captures" > "$counter"
                    if (( captures < 2 )); then
                        printf 'starting codex\n'
                    else
                        cat <<'PANE'
Update Model Permissions

  Default (current)
  Auto-review
  Full Access (disabled)
PANE
                    fi
                    ;;
                send-keys)
                    printf '%s\n' "$*" >> "$calls"
                    ;;
            esac
        }

        CONTROL_SUBMIT_DELAY=0
        CONTROL_PERMISSIONS_DELAY=0
        control_wait_set_auto_review "sess" "$audit" "agent-1" 3 0 >/dev/null || exit 1

        log="$(cat "$calls")"
        audit_log="$(cat "$audit")"
        rm -f "$calls" "$audit" "$counter"

        [[ "$log" == *"send-keys -t sess:agent-1 Up Up Up Up Up Up Down Enter"* ]] && \
        [[ "$audit_log" == *"PERMISSIONS auto-review startup waiting: agent-1"* ]] && \
        [[ "$audit_log" == *"PERMISSIONS auto-review startup ready: agent-1 attempt=2"* ]] && \
        [[ "$audit_log" == *"PERMISSIONS auto-review selected: agent-1"* ]]
    )
}
assert_ok "permissions startup: waits until permissions page is visible" _test_control_permissions_startup_waits_until_ready

_test_control_permissions_startup_continues_welcome_before_permissions() {
    (
        local calls audit counter log audit_log captures
        calls="$(mktemp)"
        audit="$(mktemp)"
        counter="$(mktemp)"
        printf '0' > "$counter"

        tmux() {
            case "$1" in
                list-windows)
                    printf 'agent-1\n'
                    ;;
                capture-pane)
                    captures="$(cat "$counter")"
                    captures=$((captures + 1))
                    printf '%s' "$captures" > "$counter"
                    if (( captures == 1 )); then
                        printf 'Welcome to Codex\nPress enter to continue\n'
                    else
                        cat <<'PANE'
Update Model Permissions

  Default (current)
  Auto-review
  Full Access (disabled)
PANE
                    fi
                    ;;
                send-keys)
                    printf '%s\n' "$*" >> "$calls"
                    ;;
            esac
        }

        CONTROL_SUBMIT_DELAY=0
        CONTROL_PERMISSIONS_DELAY=0
        control_wait_set_auto_review "sess" "$audit" "agent-1" 3 0 >/dev/null || exit 1

        log="$(cat "$calls")"
        audit_log="$(cat "$audit")"
        rm -f "$calls" "$audit" "$counter"

        [[ "$log" == *"send-keys -t sess:agent-1 Enter"* ]] && \
        [[ "$log" == *"send-keys -t sess:agent-1 Up Up Up Up Up Up Down Enter"* ]] && \
        [[ "$audit_log" == *"PERMISSIONS auto-review startup continuing welcome: agent-1 attempt=1"* ]] && \
        [[ "$audit_log" == *"PERMISSIONS auto-review selected: agent-1"* ]]
    )
}
assert_ok "permissions startup: continues welcome before selecting Auto-review" _test_control_permissions_startup_continues_welcome_before_permissions

_test_control_permissions_startup_waits_at_sign_in_without_keys() {
    (
        local calls audit log audit_log rc
        calls="$(mktemp)"
        audit="$(mktemp)"

        tmux() {
            case "$1" in
                list-windows)
                    printf 'agent-1\n'
                    ;;
                capture-pane)
                    cat <<'PANE'
Welcome to Codex, OpenAI's command-line coding agent

Sign in with ChatGPT to use Codex as part of your paid plan
or connect an API key for usage-based billing

> 1. Sign in with ChatGPT
     Usage included with Plus, Pro, Business, and Enterprise plans

  2. Sign in with Device Code
     Sign in from another device with a one-time code

  3. Provide your own API key
     Pay for what you use

Press enter to continue
PANE
                    ;;
                send-keys)
                    printf '%s\n' "$*" >> "$calls"
                    ;;
            esac
        }

        control_wait_set_auto_review "sess" "$audit" "agent-1" 3 0 >/dev/null
        rc=$?

        log="$(cat "$calls")"
        audit_log="$(cat "$audit")"
        rm -f "$calls" "$audit"

        [[ "$rc" == "1" ]] && \
        [[ -z "$log" ]] && \
        [[ "$audit_log" == *"PERMISSIONS auto-review startup sign-in required: agent-1 attempt=1"* ]] && \
        [[ "$audit_log" == *"PERMISSIONS auto-review startup timed out: agent-1"* ]] && \
        [[ "$audit_log" != *"PERMISSIONS auto-review startup continuing welcome"* ]]
    )
}
assert_ok "permissions startup: waits at sign-in chooser without keys" _test_control_permissions_startup_waits_at_sign_in_without_keys

_test_control_permissions_startup_resumes_after_manual_sign_in() {
    (
        local calls audit captures permissions_opened log audit_log capture_count command_count
        calls="$(mktemp)"
        audit="$(mktemp)"
        captures="$(mktemp)"
        permissions_opened="$(mktemp)"
        printf '0' > "$captures"
        printf '0' > "$permissions_opened"

        tmux() {
            local count opened
            case "$1" in
                list-windows)
                    printf 'agent-1\n'
                    ;;
                capture-pane)
                    opened="$(cat "$permissions_opened")"
                    if (( opened > 0 )); then
                        cat <<'PANE'
Update Model Permissions

  Default (current)
  Auto-review
  Full Access (disabled)
PANE
                        return
                    fi

                    count="$(cat "$captures")"
                    count=$((count + 1))
                    printf '%s' "$count" > "$captures"
                    case "$count" in
                        1)
                            cat <<'PANE'
Welcome to Codex, OpenAI's command-line coding agent

> 1. Sign in with ChatGPT
  2. Sign in with Device Code
  3. Provide your own API key
PANE
                            ;;
                        2)
                            printf 'Complete device-code sign-in in your browser\n'
                            ;;
                        3)
                            cat <<'PANE'
Welcome to Codex, OpenAI's command-line coding agent

_ Signed in with your ChatGPT account

Press enter to continue
PANE
                            ;;
                        *)
                            printf 'OpenAI Codex\nmodel: gpt-5.5 /model to change\n'
                            ;;
                    esac
                    ;;
                send-keys)
                    printf '%s\n' "$*" >> "$calls"
                    if [[ "$*" == *"-l /permissions"* ]]; then
                        printf '1' > "$permissions_opened"
                    fi
                    ;;
            esac
        }

        CONTROL_SUBMIT_DELAY=0
        CONTROL_PERMISSIONS_DELAY=0
        control_wait_set_auto_review "sess" "$audit" "agent-1" 8 0 >/dev/null || exit 1

        log="$(cat "$calls")"
        audit_log="$(cat "$audit")"
        capture_count="$(cat "$captures")"
        command_count="$(grep -c -- "-l /permissions" "$calls" 2>/dev/null || true)"
        rm -f "$calls" "$audit" "$captures" "$permissions_opened"

        [[ "$capture_count" == "5" ]] && \
        [[ "$command_count" == "1" ]] && \
        [[ "$log" == *"send-keys -t sess:agent-1 Enter"* ]] && \
        [[ "$log" == *"send-keys -t sess:agent-1 -l /permissions"* ]] && \
        [[ "$log" == *"send-keys -t sess:agent-1 Up Up Up Up Up Up Down Enter"* ]] && \
        [[ "$audit_log" == *"PERMISSIONS auto-review startup sign-in required: agent-1 attempt=1"* ]] && \
        [[ "$audit_log" == *"PERMISSIONS auto-review startup continuing welcome: agent-1 attempt=3"* ]] && \
        [[ "$audit_log" == *"PERMISSIONS auto-review selected: agent-1"* ]]
    )
}
assert_ok "permissions startup: resumes after manual sign-in" _test_control_permissions_startup_resumes_after_manual_sign_in

_test_control_permissions_startup_retries_busy() {
    (
        local calls audit command_count log audit_log commands busy
        calls="$(mktemp)"
        audit="$(mktemp)"
        commands="$(mktemp)"
        busy="$(mktemp)"
        printf '0' > "$commands"
        printf '0' > "$busy"

        tmux() {
            local count seen
            case "$1" in
                list-windows)
                    printf 'agent-1\n'
                    ;;
                capture-pane)
                    count="$(cat "$commands")"
                    seen="$(cat "$busy")"
                    if (( count == 0 )); then
                        printf 'OpenAI Codex\nmodel: gpt-5.5 /model to change\n'
                    elif (( count == 1 && seen == 0 )); then
                        printf '1' > "$busy"
                        printf "_ '/permissions' is disabled while a task is in progress.\n"
                    elif (( count == 1 )); then
                        printf "_ '/permissions' is disabled while a task is in progress.\n"
                        printf 'OpenAI Codex\nmodel: gpt-5.5 /model to change\n'
                    else
                        cat <<'PANE'
Update Model Permissions

  Default (current)
  Auto-review
  Full Access (disabled)
PANE
                    fi
                    ;;
                send-keys)
                    printf '%s\n' "$*" >> "$calls"
                    if [[ "$*" == *"-l /permissions"* ]]; then
                        count="$(cat "$commands")"
                        printf '%s' "$((count + 1))" > "$commands"
                    fi
                    ;;
            esac
        }

        CONTROL_SUBMIT_DELAY=0
        CONTROL_PERMISSIONS_DELAY=0
        CONTROL_PERMISSIONS_OPEN_ATTEMPTS=1
        CONTROL_PERMISSIONS_BUSY_RETRY_DELAY=0
        control_wait_set_auto_review "sess" "$audit" "agent-1" 3 0 >/dev/null || exit 1

        log="$(cat "$calls")"
        audit_log="$(cat "$audit")"
        command_count="$(cat "$commands")"
        rm -f "$calls" "$audit" "$commands" "$busy"

        [[ "$command_count" == "2" ]] && \
        [[ "$log" == *"send-keys -t sess:agent-1 Up Up Up Up Up Up Down Enter"* ]] && \
        [[ "$audit_log" == *"PERMISSIONS auto-review startup busy: agent-1 attempt=1"* ]] && \
        [[ "$audit_log" == *"PERMISSIONS auto-review selected: agent-1"* ]]
    )
}
assert_ok "permissions startup: retries when Codex reports task in progress" _test_control_permissions_startup_retries_busy

###############################################################################
#                       CONTROL PANE TMUX DISPATCH                            #
###############################################################################

section "control-pane — Tmux dispatch"

_CONTROL_SESSION="control-pane-test-$$"
_CONTROL_AUDIT="/tmp/codex-yolo-control-pane-test-$$.log"

_control_cleanup() {
    tmux kill-session -t "$_CONTROL_SESSION" 2>/dev/null || true
    rm -f "$_CONTROL_AUDIT" "${_CONTROL_AUDIT}.plan-approval" 2>/dev/null || true
}

_control_start_read_agent() {
    tmux new-session -d -s "$_CONTROL_SESSION" -n "agent-1" \
        "bash -lc 'printf \"READY\\n\"; while IFS= read -r line; do printf \"READ:%s\\n\" \"\$line\"; done'"
}

_control_capture_joined() {
    local target="$1" start="${2:--100}"
    tmux capture-pane -pJ -t "$target" -S "$start" 2>/dev/null
}

_control_debug_dump() {
    local label="$1"

    echo "DEBUG: $label"
    echo "DEBUG: tmux version: $(tmux -V 2>/dev/null || printf 'unavailable')"
    echo "DEBUG: session: $_CONTROL_SESSION"
    echo "DEBUG: windows:"
    tmux list-windows -t "$_CONTROL_SESSION" -F '#{window_index}:#{window_name}:active=#{window_active}' 2>&1 || true
    echo "DEBUG: panes:"
    tmux list-panes -a -t "$_CONTROL_SESSION" -F '#{session_name}:#{window_name}.#{pane_index} #{pane_id} active=#{pane_active} dead=#{pane_dead} command=#{pane_current_command}' 2>&1 || true
    echo "DEBUG: control pane capture:"
    tmux capture-pane -pt "$_CONTROL_SESSION:control" -S -120 2>&1 || true
    echo "DEBUG: agent pane capture:"
    tmux capture-pane -pt "$_CONTROL_SESSION:agent-1" -S -120 2>&1 || true
    echo "DEBUG: agent pane joined capture:"
    _control_capture_joined "$_CONTROL_SESSION:agent-1" -120 2>&1 || true
    echo "DEBUG: audit log:"
    if [[ -f "$_CONTROL_AUDIT" ]]; then
        sed 's/^/AUDIT: /' "$_CONTROL_AUDIT"
    else
        echo "DEBUG: audit log missing: $_CONTROL_AUDIT"
    fi
}

_control_wait_for_capture() {
    local target="$1" needle="$2" attempts="${3:-50}" delay="${4:-0.1}"
    local capture attempt

    for (( attempt=1; attempt<=attempts; attempt++ )); do
        capture="$(_control_capture_joined "$target" -100 || true)"
        [[ "$capture" == *"$needle"* ]] && return 0
        sleep "$delay"
    done

    echo "DEBUG: timed out waiting for target=$target attempts=$attempts delay=$delay"
    echo "DEBUG: missing needle: $needle"
    echo "DEBUG: last capture for $target:"
    printf '%s\n' "$capture"
    return 1
}

_control_start_control_window() {
    tmux new-window -t "$_CONTROL_SESSION" -n "control" \
        "bash '$SCRIPT_DIR/lib/control-pane.sh' '$_CONTROL_SESSION' '$_CONTROL_AUDIT' standard"
}

_test_control_readline_cursor_keys() {
    _control_cleanup
    : > "$_CONTROL_AUDIT"
    _control_start_read_agent || return 1
    _control_wait_for_capture "$_CONTROL_SESSION:agent-1" "READY" 50 0.1 || {
        _control_cleanup
        return 1
    }

    _control_start_control_window || {
        _control_debug_dump "failed to create control window"
        _control_cleanup
        return 1
    }
    _control_wait_for_capture "$_CONTROL_SESSION:control" "codex-yolo control ready" 50 0.1 || {
        _control_debug_dump "control pane did not become ready"
        _control_cleanup
        return 1
    }

    tmux send-keys -t "$_CONTROL_SESSION:control" -l "test"
    tmux send-keys -t "$_CONTROL_SESSION:control" Home
    tmux send-keys -t "$_CONTROL_SESSION:control" -l "/plan "
    tmux send-keys -t "$_CONTROL_SESSION:control" End
    tmux send-keys -t "$_CONTROL_SESSION:control" Left Left Left Left
    tmux send-keys -t "$_CONTROL_SESSION:control" -l "cursor "
    tmux send-keys -t "$_CONTROL_SESSION:control" Right Right Right Right
    tmux send-keys -t "$_CONTROL_SESSION:control" -l " done"
    tmux send-keys -t "$_CONTROL_SESSION:control" Enter

    _control_wait_for_capture "$_CONTROL_SESSION:agent-1" "READ:/plan cursor test done" 80 0.1 || {
        _control_debug_dump "agent pane did not receive readline-edited command"
        _control_cleanup
        return 1
    }

    local capture
    capture="$(_control_capture_joined "$_CONTROL_SESSION:agent-1" -100 || true)"
    _control_cleanup
    [[ "$capture" == *"READ:/plan cursor test done"* ]] && \
    [[ "$capture" != *"^[[D"* ]]
}
assert_ok "control-pane: readline handles Home End Left and Right keys" _test_control_readline_cursor_keys

_test_control_readline_history_up_down() {
    _control_cleanup
    : > "$_CONTROL_AUDIT"
    _control_start_read_agent || return 1
    _control_wait_for_capture "$_CONTROL_SESSION:agent-1" "READY" 50 0.1 || {
        _control_cleanup
        return 1
    }

    _control_start_control_window || {
        _control_debug_dump "failed to create control window"
        _control_cleanup
        return 1
    }
    _control_wait_for_capture "$_CONTROL_SESSION:control" "codex-yolo control ready" 50 0.1 || {
        _control_debug_dump "control pane did not become ready"
        _control_cleanup
        return 1
    }

    tmux send-keys -t "$_CONTROL_SESSION:control" -l "/plan first"
    tmux send-keys -t "$_CONTROL_SESSION:control" Enter
    _control_wait_for_capture "$_CONTROL_SESSION:agent-1" "READ:/plan first" 80 0.1 || {
        _control_debug_dump "agent pane did not receive first history command"
        _control_cleanup
        return 1
    }

    tmux send-keys -t "$_CONTROL_SESSION:control" Up
    tmux send-keys -t "$_CONTROL_SESSION:control" Enter
    _control_wait_for_capture "$_CONTROL_SESSION:agent-1" "READ:/plan first" 80 0.1 || {
        _control_debug_dump "agent pane did not receive recalled history command"
        _control_cleanup
        return 1
    }

    tmux send-keys -t "$_CONTROL_SESSION:control" Up Down
    tmux send-keys -t "$_CONTROL_SESSION:control" -l "/plan second"
    tmux send-keys -t "$_CONTROL_SESSION:control" Enter
    _control_wait_for_capture "$_CONTROL_SESSION:agent-1" "READ:/plan second" 80 0.1 || {
        _control_debug_dump "agent pane did not receive second history command"
        _control_cleanup
        return 1
    }

    local capture
    capture="$(_control_capture_joined "$_CONTROL_SESSION:agent-1" -100 || true)"
    local first_count
    first_count="$(printf '%s\n' "$capture" | grep -c 'READ:/plan first' 2>/dev/null || true)"
    _control_cleanup
    [[ "$first_count" == "2" ]] && \
    [[ "$capture" == *"READ:/plan second"* ]] && \
    [[ "$capture" != *"READ:/plan first/plan second"* ]]
}
assert_ok "control-pane: readline handles Up and Down history keys" _test_control_readline_history_up_down

_test_control_multiline_queue_paste_starts_queue() {
    _control_cleanup
    : > "$_CONTROL_AUDIT"
    _control_start_read_agent || return 1
    _control_wait_for_capture "$_CONTROL_SESSION:agent-1" "READY" 50 0.1 || {
        _control_cleanup
        return 1
    }

    _control_start_control_window || {
        _control_debug_dump "failed to create control window"
        _control_cleanup
        return 1
    }
    _control_wait_for_capture "$_CONTROL_SESSION:control" "codex-yolo control ready" 50 0.1 || {
        _control_debug_dump "control pane did not become ready"
        _control_cleanup
        return 1
    }

    local input paste_buffer
    input=$'/queue ["""/plan write a \nsnake game""",\n"""how does \nit work?"""]'
    paste_buffer="control-queue-paste-$$"
    printf '%s' "$input" | tmux load-buffer -b "$paste_buffer" - || {
        tmux delete-buffer -b "$paste_buffer" 2>/dev/null || true
        _control_debug_dump "failed to load queue paste buffer"
        _control_cleanup
        return 1
    }
    tmux paste-buffer -d -b "$paste_buffer" -t "$_CONTROL_SESSION:control" || {
        tmux delete-buffer -b "$paste_buffer" 2>/dev/null || true
        _control_debug_dump "failed to paste queue buffer into control pane"
        _control_cleanup
        return 1
    }
    tmux send-keys -t "$_CONTROL_SESSION:control" Enter

    _control_wait_for_capture "$_CONTROL_SESSION:control" "started queue #1" 80 0.1 || {
        _control_debug_dump "multiline queue paste did not start queue"
        _control_cleanup
        return 1
    }

    local capture
    capture="$(_control_capture_joined "$_CONTROL_SESSION:control" -100 || true)"
    _control_cleanup
    [[ "$capture" == *"started queue #1"* ]] && \
    [[ "$capture" != *"usage: /queue"* ]]
}
assert_ok "control-pane: pasted multiline /queue starts queue" _test_control_multiline_queue_paste_starts_queue

_test_control_send_prompt_uses_enter_key() {
    (
        local calls audit log
        calls="$(mktemp)"
        audit="$(mktemp)"

        tmux() {
            case "$1" in
                list-windows)
                    printf 'agent-1\n'
                    ;;
                send-keys)
                    printf '%s\n' "$*" >> "$calls"
                    ;;
            esac
        }

        CONTROL_SUBMIT_DELAY=0
        control_send_prompt "sess" "$audit" "agent-1" "hello world" 9 >/dev/null || exit 1
        log="$(cat "$calls")"
        rm -f "$calls" "$audit"

        [[ "$log" == *"send-keys -t sess:agent-1 -l hello world"* ]] && \
        [[ "$log" == *"send-keys -t sess:agent-1 Enter"* ]]
    )
}
assert_ok "control_send_prompt: submits with Enter key" _test_control_send_prompt_uses_enter_key

_test_control_send_prompt_to_agent() {
    _control_cleanup
    : > "$_CONTROL_AUDIT"
    _control_start_read_agent || return 1
    _control_wait_for_capture "$_CONTROL_SESSION:agent-1" "READY" 50 0.1 || {
        _control_cleanup
        return 1
    }

    local old_delay="$CONTROL_SUBMIT_DELAY"
    CONTROL_SUBMIT_DELAY=0.05
    control_send_prompt "$_CONTROL_SESSION" "$_CONTROL_AUDIT" "agent-1" "control dispatch test" 1 || return 1
    CONTROL_SUBMIT_DELAY="$old_delay"
    _control_wait_for_capture "$_CONTROL_SESSION:agent-1" "READ:control dispatch test" 50 0.1 || {
        CONTROL_SUBMIT_DELAY="$old_delay"
        _control_cleanup
        return 1
    }

    local capture
    capture="$(_control_capture_joined "$_CONTROL_SESSION:agent-1" -100 || true)"
    _control_cleanup
    [[ "$capture" == *"READ:control dispatch test"* ]]
}
assert_ok "control_send_prompt: sends prompt to agent-1" _test_control_send_prompt_to_agent

_test_control_plan_sends_prompt_and_marker() {
    (
        local calls audit marker log audit_log marker_content
        calls="$(mktemp)"
        audit="$(mktemp)"
        marker="${audit}.plan-approval"

        tmux() {
            case "$1" in
                list-windows)
                    printf 'agent-1\n'
                    ;;
                display-message)
                    printf '%%7\n'
                    ;;
                send-keys)
                    printf '%s\n' "$*" >> "$calls"
                    ;;
            esac
        }

        SESSION_NAME="sess"
        AUDIT_LOG="$audit"
        SESSION_MODE="standard"
        CONTROL_SUBMIT_DELAY=0
        control_start_plan "fix auth first" >/dev/null || exit 1

        log="$(cat "$calls")"
        audit_log="$(cat "$audit")"
        marker_content="$(cat "$marker")"
        rm -f "$calls" "$audit" "$marker"

        [[ "$log" == *"send-keys -t sess:agent-1 -l /plan fix auth first"* ]] && \
        [[ "$log" == *"send-keys -t sess:agent-1 Enter"* ]] && \
        [[ "$marker_content" == %7$'\t'* ]] && \
        [[ "$audit_log" == *"PLAN sent to agent-1: /plan fix auth first"* ]]
    )
}
assert_ok "control-pane: /plan sends prompt and marker" _test_control_plan_sends_prompt_and_marker

_test_control_plan_sends_multiline_prompt() {
    (
        local calls audit marker payload log expected_payload
        calls="$(mktemp)"
        audit="$(mktemp)"
        marker="${audit}.plan-approval"
        payload="$(mktemp)"

        tmux() {
            case "$1" in
                list-windows)
                    printf 'agent-1\n'
                    ;;
                display-message)
                    printf '%%7\n'
                    ;;
                load-buffer)
                    printf '%s\n' "$*" >> "$calls"
                    cat > "$payload"
                    ;;
                paste-buffer)
                    printf '%s\n' "$*" >> "$calls"
                    ;;
                send-keys)
                    printf '%s\n' "$*" >> "$calls"
                    ;;
            esac
        }

        SESSION_NAME="sess"
        AUDIT_LOG="$audit"
        SESSION_MODE="standard"
        CONTROL_SUBMIT_DELAY=0
        CONTROL_MULTILINE_PASTE_DELAY=0
        control_start_plan $'first line\nsecond line\n\nfourth line' >/dev/null || exit 1

        log="$(cat "$calls")"
        expected_payload=$'/plan first line\nsecond line\n\nfourth line'
        [[ "$(cat "$payload")" == "$expected_payload" ]] || exit 1
        rm -f "$calls" "$audit" "$marker" "$payload"

        [[ "$log" == *"load-buffer -b codex-yolo-paste-"* ]] && \
        [[ "$log" == *"paste-buffer -dpr -b codex-yolo-paste-"* ]] && \
        [[ "$log" == *"-t sess:agent-1"* ]] && \
        [[ "$log" == *"send-keys -t sess:agent-1 Enter"* ]]
    )
}
assert_ok "control-pane: /plan sends multiline prompt" _test_control_plan_sends_multiline_prompt

_test_control_plan_normalizes_cr_prompt_before_paste() {
    (
        local calls audit marker payload log expected_payload
        calls="$(mktemp)"
        audit="$(mktemp)"
        marker="${audit}.plan-approval"
        payload="$(mktemp)"

        tmux() {
            case "$1" in
                list-windows)
                    printf 'agent-1\n'
                    ;;
                display-message)
                    printf '%%7\n'
                    ;;
                load-buffer)
                    printf '%s\n' "$*" >> "$calls"
                    cat > "$payload"
                    ;;
                paste-buffer)
                    printf '%s\n' "$*" >> "$calls"
                    ;;
                send-keys)
                    printf '%s\n' "$*" >> "$calls"
                    ;;
            esac
        }

        SESSION_NAME="sess"
        AUDIT_LOG="$audit"
        SESSION_MODE="standard"
        CONTROL_SUBMIT_DELAY=0
        CONTROL_MULTILINE_PASTE_DELAY=0
        control_start_plan $'first line\rsecond line\r\rfourth line' >/dev/null || exit 1

        log="$(cat "$calls")"
        expected_payload=$'/plan first line\nsecond line\n\nfourth line'
        [[ "$(cat "$payload")" == "$expected_payload" ]] || exit 1
        rm -f "$calls" "$audit" "$marker" "$payload"

        [[ "$log" == *"load-buffer -b codex-yolo-paste-"* ]] && \
        [[ "$log" == *"paste-buffer -dpr -b codex-yolo-paste-"* ]] && \
        [[ "$log" == *"send-keys -t sess:agent-1 Enter"* ]]
    )
}
assert_ok "control-pane: /plan normalizes CR pasted prompt before paste" _test_control_plan_normalizes_cr_prompt_before_paste

_test_control_plan_command_collects_unterminated_paste() {
    (
        local calls audit marker payload log url continuation expected
        calls="$(mktemp)"
        audit="$(mktemp)"
        marker="${audit}.plan-approval"
        payload="$(mktemp)"

        tmux() {
            case "$1" in
                list-windows)
                    printf 'agent-1\n'
                    ;;
                display-message)
                    printf '%%7\n'
                    ;;
                load-buffer)
                    printf '%s\n' "$*" >> "$calls"
                    cat > "$payload"
                    ;;
                paste-buffer)
                    printf '%s\n' "$*" >> "$calls"
                    ;;
                send-keys)
                    printf '%s\n' "$*" >> "$calls"
                    ;;
            esac
        }

        SESSION_NAME="sess"
        AUDIT_LOG="$audit"
        SESSION_MODE="standard"
        CODEX_YOLO_CONTROL_PLAN_PASTE=1
        CONTROL_PLAN_PASTE_GRACE=0.01
        CONTROL_SUBMIT_DELAY=0
        CONTROL_MULTILINE_PASTE_DELAY=0

        url="https://example.com/projects/arc-task"
        continuation=$'### Inspect the web reference\n### Review the local archive contents\nImprove your best submission, submit the best local submission for this task'
        control_handle_command "/plan $url" < <(printf '%s' "$continuation") >/dev/null || exit 1

        log="$(cat "$calls")"
        expected=$'/plan '"$url"$'\n### Inspect the web reference\n### Review the local archive contents\nImprove your best submission, submit the best local submission for this task'
        [[ "$(cat "$payload")" == "$expected" ]] || exit 1
        rm -f "$calls" "$audit" "$marker" "$payload"

        [[ "$log" == *"load-buffer -b codex-yolo-paste-"* ]] && \
        [[ "$log" == *"paste-buffer -dpr -b codex-yolo-paste-"* ]] && \
        [[ "$log" == *"-t sess:agent-1"* ]] && \
        [[ "$log" == *"send-keys -t sess:agent-1 Enter"* ]]
    )
}
assert_ok "control-pane: /plan command preserves pasted final line without trailing newline" _test_control_plan_command_collects_unterminated_paste

_test_control_plan_interactive_paste_without_final_newline() {
    _control_cleanup
    : > "$_CONTROL_AUDIT"
    _control_start_read_agent || return 1
    _control_wait_for_capture "$_CONTROL_SESSION:agent-1" "READY" 50 0.1 || {
        _control_debug_dump "agent did not become ready before interactive paste test"
        _control_cleanup
        return 1
    }

    tmux new-window -t "$_CONTROL_SESSION" -n "control" \
        "CODEX_YOLO_CONTROL_PLAN_PASTE=1 CODEX_YOLO_CONTROL_PLAN_PASTE_GRACE=1 CODEX_YOLO_CONTROL_SUBMIT_DELAY=0.05 bash '$SCRIPT_DIR/lib/control-pane.sh' '$_CONTROL_SESSION' '$_CONTROL_AUDIT' standard" || {
            _control_debug_dump "failed to create control window"
            _control_cleanup
            return 1
        }
    _control_wait_for_capture "$_CONTROL_SESSION:control" "codex-yolo control ready" 50 0.1 || {
        _control_debug_dump "control pane did not become ready"
        _control_cleanup
        return 1
    }

    local input capture paste_buffer
    input=$'/plan https://example.com/projects/arc-task\n### Inspect the web reference\n### Review the local archive contents\nImprove your best submission, submit the best local submission for this task'
    paste_buffer="control-plan-paste-$$"
    printf '%s' "$input" | tmux load-buffer -b "$paste_buffer" - || {
        tmux delete-buffer -b "$paste_buffer" 2>/dev/null || true
        _control_debug_dump "failed to load tmux paste buffer"
        _control_cleanup
        return 1
    }
    tmux paste-buffer -d -b "$paste_buffer" -t "$_CONTROL_SESSION:control" || {
        tmux delete-buffer -b "$paste_buffer" 2>/dev/null || true
        _control_debug_dump "failed to paste tmux buffer into control pane"
        _control_cleanup
        return 1
    }
    _control_wait_for_capture "$_CONTROL_SESSION:agent-1" "READ:Improve your best submission, submit the best local submission for this task" 120 0.1 || {
        _control_debug_dump "agent pane did not receive final pasted line"
        _control_cleanup
        return 1
    }

    capture="$(_control_capture_joined "$_CONTROL_SESSION:agent-1" -100 || true)"
    if [[ "$capture" == *"READ:/plan https://example.com/projects/arc-task"* ]] && \
       [[ "$capture" == *"READ:### Inspect the web reference"* ]] && \
       [[ "$capture" == *"READ:### Review the local archive contents"* ]] && \
       [[ "$capture" == *"READ:Improve your best submission, submit the best local submission for this task"* ]]; then
        _control_cleanup
        return 0
    fi

    echo "DEBUG: final capture assertion failed"
    _control_debug_dump "final interactive paste assertion mismatch"
    _control_cleanup
    return 1
}
assert_ok "control-pane: interactive /plan paste preserves final line without trailing newline" _test_control_plan_interactive_paste_without_final_newline

_test_control_plan_without_prompt() {
    (
        local calls audit marker log
        calls="$(mktemp)"
        audit="$(mktemp)"
        marker="${audit}.plan-approval"

        tmux() {
            case "$1" in
                list-windows)
                    printf 'agent-1\n'
                    ;;
                display-message)
                    printf '%%7\n'
                    ;;
                send-keys)
                    printf '%s\n' "$*" >> "$calls"
                    ;;
            esac
        }

        SESSION_NAME="sess"
        AUDIT_LOG="$audit"
        SESSION_MODE="standard"
        CONTROL_SUBMIT_DELAY=0
        control_handle_command "/plan" >/dev/null || exit 1

        log="$(cat "$calls")"
        rm -f "$calls" "$audit" "$marker"

        [[ "$log" == *"send-keys -t sess:agent-1 -l /plan"* ]] && \
        [[ "$log" == *"send-keys -t sess:agent-1 Enter"* ]]
    )
}
assert_ok "control-pane: /plan without prompt sends slash command" _test_control_plan_without_prompt

_test_control_plan_removes_marker_on_send_failure() {
    (
        local calls audit marker
        calls="$(mktemp)"
        audit="$(mktemp)"
        marker="${audit}.plan-approval"

        tmux() {
            case "$1" in
                list-windows)
                    printf 'agent-1\n'
                    ;;
                display-message)
                    printf '%%7\n'
                    ;;
                send-keys)
                    printf '%s\n' "$*" >> "$calls"
                    return 1
                    ;;
            esac
        }

        SESSION_NAME="sess"
        AUDIT_LOG="$audit"
        SESSION_MODE="standard"
        CONTROL_SUBMIT_DELAY=0
        if control_start_plan "will fail" >/dev/null; then
            exit 1
        fi

        rm -f "$calls" "$audit"
        [[ ! -f "$marker" ]]
    )
}
assert_ok "control-pane: /plan removes marker on send failure" _test_control_plan_removes_marker_on_send_failure

_test_control_loop_plan_sends_prompt_and_marker() {
    (
        local calls audit marker log audit_log marker_content
        calls="$(mktemp)"
        audit="$(mktemp)"
        marker="${audit}.plan-approval"

        tmux() {
            case "$1" in
                list-windows)
                    printf 'agent-1\n'
                    ;;
                display-message)
                    printf '%%7\n'
                    ;;
                send-keys)
                    printf '%s\n' "$*" >> "$calls"
                    ;;
            esac
        }

        CONTROL_SUBMIT_DELAY=0
        control_send_loop_plan "sess" "$audit" "agent-1" "/plan loop plan" 3 >/dev/null || exit 1

        log="$(cat "$calls")"
        audit_log="$(cat "$audit")"
        marker_content="$(cat "$marker")"
        rm -f "$calls" "$audit" "$marker"

        [[ "$log" == *"send-keys -t sess:agent-1 -l /plan loop plan"* ]] && \
        [[ "$log" == *"send-keys -t sess:agent-1 Enter"* ]] && \
        [[ "$marker_content" == %7$'\t'* ]] && \
        [[ "$audit_log" == *"LOOP #3 plan sent to agent-1: /plan loop plan"* ]]
    )
}
assert_ok "control-pane: looped /plan sends prompt and marker" _test_control_loop_plan_sends_prompt_and_marker

_test_control_loop_plan_removes_marker_on_send_failure() {
    (
        local calls audit marker rc
        calls="$(mktemp)"
        audit="$(mktemp)"
        marker="${audit}.plan-approval"

        tmux() {
            case "$1" in
                list-windows)
                    printf 'agent-1\n'
                    ;;
                display-message)
                    printf '%%7\n'
                    ;;
                send-keys)
                    printf '%s\n' "$*" >> "$calls"
                    return 1
                    ;;
            esac
        }

        CONTROL_SUBMIT_DELAY=0
        control_send_loop_plan "sess" "$audit" "agent-1" "/plan will fail" 4 >/dev/null
        rc=$?

        rm -f "$calls" "$audit"
        [[ "$rc" != "0" ]] && [[ ! -f "$marker" ]]
    )
}
assert_ok "control-pane: looped /plan removes marker on send failure" _test_control_loop_plan_removes_marker_on_send_failure

_test_control_loop_worker_plan_rearms_each_iteration() {
    (
        local calls audit marker counter log audit_log send_count arm_count marker_content
        calls="$(mktemp)"
        audit="$(mktemp)"
        marker="${audit}.plan-approval"
        counter="$(mktemp)"
        printf '0' > "$counter"

        tmux() {
            local count
            case "$1" in
                has-session)
                    count="$(cat "$counter")"
                    if (( count < 2 )); then
                        printf '%s' "$((count + 1))" > "$counter"
                        return 0
                    fi
                    return 1
                    ;;
                list-windows)
                    printf 'agent-1\n'
                    ;;
                display-message)
                    printf '%s\n' "$*" >> "$calls"
                    printf '%%7\n'
                    ;;
                send-keys)
                    printf '%s\n' "$*" >> "$calls"
                    ;;
            esac
        }

        CONTROL_SUBMIT_DELAY=0
        control_loop_worker "sess" "$audit" "8" "0" "0s" "agent-1" "/plan repeat plan" "plan"

        log="$(cat "$calls")"
        audit_log="$(cat "$audit")"
        marker_content="$(cat "$marker")"
        send_count="$(printf '%s\n' "$log" | grep -c -- "send-keys -t sess:agent-1 -l /plan repeat plan" 2>/dev/null || true)"
        arm_count="$(printf '%s\n' "$log" | grep -c -- "display-message -p -t sess:agent-1" 2>/dev/null || true)"
        rm -f "$calls" "$audit" "$marker" "$counter"

        [[ "$send_count" == "2" ]] && \
        [[ "$arm_count" == "2" ]] && \
        [[ "$marker_content" == %7$'\t'* ]] && \
        [[ "$audit_log" == *"LOOP #8 worker stopped"* ]]
    )
}
assert_ok "control-pane: looped /plan rearms marker each iteration" _test_control_loop_worker_plan_rearms_each_iteration

_test_control_plan_rejects_worktree_mode() {
    (
        local calls audit
        calls="$(mktemp)"
        audit="$(mktemp)"

        tmux() {
            case "$1" in
                send-keys)
                    printf '%s\n' "$*" >> "$calls"
                    ;;
            esac
        }

        SESSION_NAME="sess"
        AUDIT_LOG="$audit"
        SESSION_MODE="worktree"
        if control_start_plan "nope" >/dev/null; then
            exit 1
        fi

        [[ ! -s "$calls" ]]
        local rc=$?
        rm -f "$calls" "$audit" "${audit}.plan-approval"
        return "$rc"
    )
}
assert_ok "control-pane: /plan is disabled in worktree mode" _test_control_plan_rejects_worktree_mode

_test_control_plan_to_agent() {
    _control_cleanup
    : > "$_CONTROL_AUDIT"
    _control_start_read_agent || return 1
    _control_wait_for_capture "$_CONTROL_SESSION:agent-1" "READY" 50 0.1 || {
        _control_cleanup
        return 1
    }

    SESSION_NAME="$_CONTROL_SESSION"
    AUDIT_LOG="$_CONTROL_AUDIT"
    SESSION_MODE="standard"

    local old_delay="$CONTROL_SUBMIT_DELAY"
    CONTROL_SUBMIT_DELAY=0.05
    control_start_plan "control plan dispatch test" || {
        CONTROL_SUBMIT_DELAY="$old_delay"
        _control_cleanup
        return 1
    }
    CONTROL_SUBMIT_DELAY="$old_delay"
    _control_wait_for_capture "$_CONTROL_SESSION:agent-1" "READ:/plan control plan dispatch test" 50 0.1 || {
        _control_cleanup
        return 1
    }

    local capture marker
    capture="$(tmux capture-pane -pt "$_CONTROL_SESSION:agent-1" -S -100 2>/dev/null)"
    marker="${_CONTROL_AUDIT}.plan-approval"
    _control_cleanup
    rm -f "$marker"
    [[ "$capture" == *"READ:/plan control plan dispatch test"* ]]
}
assert_ok "control-pane: /plan dispatches to agent-1" _test_control_plan_to_agent

_test_control_loop_dispatches_immediately() {
    _control_cleanup
    : > "$_CONTROL_AUDIT"
    _control_start_read_agent || return 1
    _control_wait_for_capture "$_CONTROL_SESSION:agent-1" "READY" 50 0.1 || {
        _control_cleanup
        return 1
    }

    SESSION_NAME="$_CONTROL_SESSION"
    AUDIT_LOG="$_CONTROL_AUDIT"
    SESSION_MODE="standard"
    LOOP_PIDS=()
    LOOP_INTERVALS=()
    LOOP_SECONDS=()
    LOOP_PROMPTS=()
    LOOP_TARGETS=()
    LOOP_TYPES=()
    NEXT_LOOP_ID=1

    local old_delay="$CONTROL_SUBMIT_DELAY"
    CONTROL_SUBMIT_DELAY=0.05
    control_start_loop "5s" "5" "immediate loop dispatch test" || {
        CONTROL_SUBMIT_DELAY="$old_delay"
        _control_cleanup
        return 1
    }
    _control_wait_for_capture "$_CONTROL_SESSION:agent-1" "READ:immediate loop dispatch test" 50 0.1 || {
        control_cancel_loop 1 >/dev/null 2>&1 || true
        CONTROL_SUBMIT_DELAY="$old_delay"
        _control_cleanup
        return 1
    }
    control_cancel_loop 1 >/dev/null 2>&1 || true
    CONTROL_SUBMIT_DELAY="$old_delay"

    local capture
    capture="$(tmux capture-pane -pt "$_CONTROL_SESSION:agent-1" -S -100 2>/dev/null)"
    _control_cleanup
    [[ "$capture" == *"READ:immediate loop dispatch test"* ]]
}
assert_ok "control-pane: /loop dispatches immediately" _test_control_loop_dispatches_immediately

_test_control_loop_dispatches_prompt() {
    _control_cleanup
    : > "$_CONTROL_AUDIT"
    _control_start_read_agent || return 1
    _control_wait_for_capture "$_CONTROL_SESSION:agent-1" "READY" 50 0.1 || {
        _control_cleanup
        return 1
    }

    {
        printf '/loop 2s loop dispatch test\n'
        sleep 0.5
        printf '/loops cancel 1\n'
    } | CODEX_YOLO_CONTROL_SUBMIT_DELAY=0.05 timeout 4 bash "$SCRIPT_DIR/lib/control-pane.sh" "$_CONTROL_SESSION" "$_CONTROL_AUDIT" standard >/dev/null 2>&1 || true

    local capture
    capture="$(tmux capture-pane -pt "$_CONTROL_SESSION:agent-1" -S -100 2>/dev/null)"
    _control_cleanup
    [[ "$capture" == *"READ:loop dispatch test"* ]]
}
assert_ok "control-pane: /loop dispatches on interval" _test_control_loop_dispatches_prompt

_test_control_loop_dispatches_plan_prompt() {
    _control_cleanup
    : > "$_CONTROL_AUDIT"
    _control_start_read_agent || return 1
    _control_wait_for_capture "$_CONTROL_SESSION:agent-1" "READY" 50 0.1 || {
        _control_cleanup
        return 1
    }

    {
        printf '/loop 2s /plan loop plan dispatch test\n'
        sleep 0.5
        printf '/loops cancel 1\n'
    } | CODEX_YOLO_CONTROL_SUBMIT_DELAY=0.05 timeout 4 bash "$SCRIPT_DIR/lib/control-pane.sh" "$_CONTROL_SESSION" "$_CONTROL_AUDIT" standard >/dev/null 2>&1 || true

    local capture marker_content
    capture="$(tmux capture-pane -pt "$_CONTROL_SESSION:agent-1" -S -100 2>/dev/null)"
    marker_content="$(cat "${_CONTROL_AUDIT}.plan-approval" 2>/dev/null || true)"
    _control_cleanup
    [[ "$capture" == *"READ:/plan loop plan dispatch test"* ]] && \
    [[ "$marker_content" == %* ]]
}
assert_ok "control-pane: /loop dispatches /plan with approval marker" _test_control_loop_dispatches_plan_prompt

_test_control_inject_once_help() {
    _control_cleanup
    : > "$_CONTROL_AUDIT"
    _control_start_read_agent || return 1
    _control_start_control_window || {
        _control_debug_dump "failed to create control window"
        _control_cleanup
        return 1
    }
    _control_wait_for_capture "$_CONTROL_SESSION:control" "codex-yolo control ready" 50 0.1 || {
        _control_debug_dump "control pane did not become ready"
        _control_cleanup
        return 1
    }

    bash "$SCRIPT_DIR/lib/control-pane.sh" "$_CONTROL_SESSION" "$_CONTROL_AUDIT" inject-once "/help" \
        >/dev/null 2>&1 || {
        _control_debug_dump "inject-once /help failed"
        _control_cleanup
        return 1
    }

    _control_wait_for_capture "$_CONTROL_SESSION:control" "Available commands" 50 0.1 || {
        _control_debug_dump "control window did not render /help output"
        _control_cleanup
        return 1
    }

    local audit_content
    audit_content="$(cat "$_CONTROL_AUDIT" 2>/dev/null || true)"
    _control_cleanup
    [[ "$audit_content" == *"INJECT one-shot: /help"* ]]
}
assert_ok "control-pane: inject-once injects /help into control pane" _test_control_inject_once_help

_test_control_inject_once_plan_single_line() {
    _control_cleanup
    : > "$_CONTROL_AUDIT"
    _control_start_read_agent || return 1
    _control_wait_for_capture "$_CONTROL_SESSION:agent-1" "READY" 50 0.1 || {
        _control_cleanup
        return 1
    }
    _control_start_control_window || {
        _control_debug_dump "failed to create control window"
        _control_cleanup
        return 1
    }
    _control_wait_for_capture "$_CONTROL_SESSION:control" "codex-yolo control ready" 50 0.1 || {
        _control_debug_dump "control pane did not become ready"
        _control_cleanup
        return 1
    }

    bash "$SCRIPT_DIR/lib/control-pane.sh" "$_CONTROL_SESSION" "$_CONTROL_AUDIT" inject-once \
        "/plan inject single line" >/dev/null 2>&1 || {
        _control_debug_dump "inject-once /plan failed"
        _control_cleanup
        return 1
    }

    _control_wait_for_capture "$_CONTROL_SESSION:agent-1" "READ:/plan inject single line" 80 0.1 || {
        _control_debug_dump "agent did not receive /plan via inject-once"
        _control_cleanup
        return 1
    }

    local audit_content marker_content
    audit_content="$(cat "$_CONTROL_AUDIT" 2>/dev/null || true)"
    marker_content="$(cat "${_CONTROL_AUDIT}.plan-approval" 2>/dev/null || true)"
    _control_cleanup
    [[ "$audit_content" == *"INJECT one-shot: /plan inject single line"* ]] && \
    [[ "$audit_content" == *"PLAN sent to agent-1"* ]] && \
    [[ "$marker_content" == %* ]]
}
assert_ok "control-pane: inject-once dispatches single-line /plan" _test_control_inject_once_plan_single_line

_test_control_inject_once_plan_multiline() {
    _control_cleanup
    : > "$_CONTROL_AUDIT"
    _control_start_read_agent || return 1
    _control_wait_for_capture "$_CONTROL_SESSION:agent-1" "READY" 50 0.1 || {
        _control_cleanup
        return 1
    }
    _control_start_control_window || {
        _control_debug_dump "failed to create control window"
        _control_cleanup
        return 1
    }
    _control_wait_for_capture "$_CONTROL_SESSION:control" "codex-yolo control ready" 50 0.1 || {
        _control_debug_dump "control pane did not become ready"
        _control_cleanup
        return 1
    }

    bash "$SCRIPT_DIR/lib/control-pane.sh" "$_CONTROL_SESSION" "$_CONTROL_AUDIT" inject-once \
        $'/plan multi line first\nmulti line second' >/dev/null 2>&1 || {
        _control_debug_dump "inject-once multi-line /plan failed"
        _control_cleanup
        return 1
    }

    _control_wait_for_capture "$_CONTROL_SESSION:agent-1" "READ:multi line second" 80 0.1 || {
        _control_debug_dump "agent did not receive multi-line /plan second line"
        _control_cleanup
        return 1
    }

    local capture
    capture="$(_control_capture_joined "$_CONTROL_SESSION:agent-1" -100 || true)"
    _control_cleanup
    [[ "$capture" == *"READ:/plan multi line first"* ]] && \
    [[ "$capture" == *"READ:multi line second"* ]]
}
assert_ok "control-pane: inject-once dispatches multi-line /plan" _test_control_inject_once_plan_multiline

_test_control_inject_once_loop_schedules() {
    _control_cleanup
    : > "$_CONTROL_AUDIT"
    _control_start_read_agent || return 1
    _control_wait_for_capture "$_CONTROL_SESSION:agent-1" "READY" 50 0.1 || {
        _control_cleanup
        return 1
    }
    _control_start_control_window || {
        _control_debug_dump "failed to create control window"
        _control_cleanup
        return 1
    }
    _control_wait_for_capture "$_CONTROL_SESSION:control" "codex-yolo control ready" 50 0.1 || {
        _control_debug_dump "control pane did not become ready"
        _control_cleanup
        return 1
    }

    bash "$SCRIPT_DIR/lib/control-pane.sh" "$_CONTROL_SESSION" "$_CONTROL_AUDIT" inject-once \
        "/loop 30s inject loop prompt" >/dev/null 2>&1 || {
        _control_debug_dump "inject-once /loop failed"
        _control_cleanup
        return 1
    }

    _control_wait_for_capture "$_CONTROL_SESSION:agent-1" "READ:inject loop prompt" 80 0.1 || {
        _control_debug_dump "agent did not receive /loop initial fire"
        _control_cleanup
        return 1
    }

    local audit_content
    audit_content="$(cat "$_CONTROL_AUDIT" 2>/dev/null || true)"
    _control_cleanup
    [[ "$audit_content" == *"INJECT one-shot: /loop 30s inject loop prompt"* ]] && \
    [[ "$audit_content" == *"LOOP #1 scheduled"* ]] && \
    [[ "$audit_content" == *"LOOP #1 sent to agent-1"* ]]
}
assert_ok "control-pane: inject-once schedules /loop and fires immediately" _test_control_inject_once_loop_schedules

_test_control_inject_once_rejects_empty() {
    _control_cleanup
    : > "$_CONTROL_AUDIT"
    _control_start_read_agent || return 1
    _control_start_control_window || {
        _control_cleanup
        return 1
    }
    _control_wait_for_capture "$_CONTROL_SESSION:control" "codex-yolo control ready" 50 0.1 || {
        _control_cleanup
        return 1
    }

    local rc=0
    bash "$SCRIPT_DIR/lib/control-pane.sh" "$_CONTROL_SESSION" "$_CONTROL_AUDIT" inject-once "" \
        >/dev/null 2>&1 || rc=$?

    local audit_content
    audit_content="$(cat "$_CONTROL_AUDIT" 2>/dev/null || true)"
    _control_cleanup
    (( rc != 0 )) && [[ "$audit_content" == *"INJECT skipped: empty command"* ]]
}
assert_ok "control-pane: inject-once rejects empty command" _test_control_inject_once_rejects_empty

_test_control_inject_once_waits_for_auto_review() {
    _control_cleanup
    : > "$_CONTROL_AUDIT"
    _control_start_read_agent || return 1
    _control_start_control_window || {
        _control_debug_dump "failed to create control window"
        _control_cleanup
        return 1
    }
    _control_wait_for_capture "$_CONTROL_SESSION:control" "codex-yolo control ready" 50 0.1 || {
        _control_debug_dump "control pane did not become ready"
        _control_cleanup
        return 1
    }

    local injector_log
    injector_log="$(mktemp)"
    CODEX_YOLO_INJECT_AWAIT_AUTO_REVIEW=1 \
    CODEX_YOLO_INJECT_AUTO_REVIEW_ATTEMPTS=200 \
    CODEX_YOLO_INJECT_AUTO_REVIEW_DELAY=0.05 \
    CODEX_YOLO_INJECT_POST_AUTO_REVIEW_GRACE=0 \
        bash "$SCRIPT_DIR/lib/control-pane.sh" "$_CONTROL_SESSION" "$_CONTROL_AUDIT" inject-once "/help" \
        >"$injector_log" 2>&1 &
    local injector_pid=$!

    sleep 0.6
    local mid_audit
    mid_audit="$(cat "$_CONTROL_AUDIT" 2>/dev/null || true)"
    if [[ "$mid_audit" == *"INJECT one-shot: /help"* ]]; then
        kill "$injector_pid" 2>/dev/null || true
        wait "$injector_pid" 2>/dev/null || true
        rm -f "$injector_log"
        _control_debug_dump "inject-once fired before auto-review sentinel"
        _control_cleanup
        return 1
    fi
    if [[ "$mid_audit" != *"INJECT awaiting auto-review reconciliation"* ]]; then
        kill "$injector_pid" 2>/dev/null || true
        wait "$injector_pid" 2>/dev/null || true
        rm -f "$injector_log"
        _control_debug_dump "inject-once did not log auto-review wait"
        _control_cleanup
        return 1
    fi

    echo "[$(date '+%Y-%m-%d %H:%M:%S')] CONTROL PERMISSIONS auto-review selected: agent-1" >> "$_CONTROL_AUDIT"

    wait "$injector_pid"
    local injector_rc=$?
    rm -f "$injector_log"

    _control_wait_for_capture "$_CONTROL_SESSION:control" "Available commands" 50 0.1 || {
        _control_debug_dump "control window did not render /help after auto-review sentinel"
        _control_cleanup
        return 1
    }

    local audit_content
    audit_content="$(cat "$_CONTROL_AUDIT" 2>/dev/null || true)"
    _control_cleanup
    (( injector_rc == 0 )) && \
    [[ "$audit_content" == *"INJECT awaiting auto-review reconciliation"* ]] && \
    [[ "$audit_content" == *"INJECT auto-review reconciliation done"* ]] && \
    [[ "$audit_content" == *"INJECT one-shot: /help"* ]]
}
assert_ok "control-pane: inject-once awaits auto-review when env var is set" _test_control_inject_once_waits_for_auto_review

_test_control_wait_auto_review_completion_matches_sentinels() {
    (
        source "$SCRIPT_DIR/lib/control-pane.sh" 2>/dev/null || true
        local tmp
        tmp="$(mktemp)"
        CONTROL_INJECT_AUTO_REVIEW_ATTEMPTS=4
        CONTROL_INJECT_AUTO_REVIEW_DELAY=0.05

        : > "$tmp"
        echo "PERMISSIONS auto-review startup waiting: agent-1" >> "$tmp"
        echo "PERMISSIONS auto-review startup busy: agent-1 attempt=3" >> "$tmp"
        control_wait_auto_review_completion "$tmp" && { rm -f "$tmp"; exit 1; }

        echo "PERMISSIONS auto-review selected: agent-1" >> "$tmp"
        control_wait_auto_review_completion "$tmp" || { rm -f "$tmp"; exit 2; }

        : > "$tmp"
        echo "PERMISSIONS auto-review already current: agent-1" >> "$tmp"
        control_wait_auto_review_completion "$tmp" || { rm -f "$tmp"; exit 3; }

        : > "$tmp"
        echo "PERMISSIONS auto-review startup timed out: agent-1" >> "$tmp"
        control_wait_auto_review_completion "$tmp" || { rm -f "$tmp"; exit 4; }

        rm -f "$tmp"
        exit 0
    )
}
assert_ok "control-pane: control_wait_auto_review_completion matches terminal sentinels only" _test_control_wait_auto_review_completion_matches_sentinels

_test_codex_yolo_rejects_command_without_slash() {
    local output rc=0
    output="$(bash "$SCRIPT_DIR/codex-yolo" -c "no-slash" 2>&1)" || rc=$?
    (( rc != 0 )) && [[ "$output" == *"must start with '/'"* ]]
}
assert_ok "codex-yolo: -c rejects argument without leading slash" _test_codex_yolo_rejects_command_without_slash

_test_codex_yolo_rejects_duplicate_command() {
    local output rc=0
    output="$(bash "$SCRIPT_DIR/codex-yolo" -c "/help" -c "/loops" 2>&1)" || rc=$?
    (( rc != 0 )) && [[ "$output" == *"Only one -c"* ]]
}
assert_ok "codex-yolo: -c rejects duplicate occurrences" _test_codex_yolo_rejects_duplicate_command

_control_cleanup

section "configure_codex_permissions — Permission profile defaults"

_test_configure_permissions_auto_uses_ask_for_approval() {
    CODEX_YOLO_FULL_ACCESS_ALLOWED=1
    CODEX_YOLO_PERMISSION_PROFILE=""
    CODEX_YOLO_ASK_FOR_APPROVAL=0
    CODEX_YOLO_BYPASS_CODEX_SANDBOX=0

    configure_codex_permissions auto >/dev/null 2>&1 || return 1

    local result=1
    [[ -z "$CODEX_YOLO_PERMISSION_PROFILE" ]] && \
    [[ "$CODEX_YOLO_ASK_FOR_APPROVAL" == "1" ]] && \
    result=0

    CODEX_YOLO_FULL_ACCESS_ALLOWED=""
    CODEX_YOLO_PERMISSION_PROFILE=""
    CODEX_YOLO_ASK_FOR_APPROVAL=0
    CODEX_YOLO_BYPASS_CODEX_SANDBOX=0
    return $result
}

_test_configure_permissions_container_without_sandbox_suppresses_manual_flags() {
    CODEX_YOLO_FULL_ACCESS_ALLOWED=1
    CODEX_YOLO_BYPASS_CODEX_SANDBOX=1
    CODEX_YOLO_CONTAINER_DETECTED=1
    CODEX_YOLO_PERMISSION_PROFILE=""
    CODEX_YOLO_ASK_FOR_APPROVAL=0

    configure_codex_permissions auto >/dev/null 2>&1 || return 1

    local result=1
    [[ -z "$CODEX_YOLO_PERMISSION_PROFILE" ]] && \
    [[ "$CODEX_YOLO_ASK_FOR_APPROVAL" == "1" ]] && \
    [[ -z "$(codex_yolo_permission_config_arg)" ]] && \
    ! codex_yolo_should_reconcile_auto_review 0 1 "" && \
    result=0

    CODEX_YOLO_FULL_ACCESS_ALLOWED=""
    CODEX_YOLO_BYPASS_CODEX_SANDBOX=0
    CODEX_YOLO_CONTAINER_DETECTED=""
    CODEX_YOLO_PERMISSION_PROFILE=""
    CODEX_YOLO_ASK_FOR_APPROVAL=0
    return $result
}

_test_configure_permissions_auto_ignores_full_access_availability() {
    CODEX_YOLO_FULL_ACCESS_ALLOWED=0
    CODEX_YOLO_PERMISSION_PROFILE=""
    CODEX_YOLO_ASK_FOR_APPROVAL=0
    CODEX_YOLO_BYPASS_CODEX_SANDBOX=0

    configure_codex_permissions auto >/dev/null 2>&1 || return 1

    local result=1
    [[ -z "$CODEX_YOLO_PERMISSION_PROFILE" ]] && \
    [[ "$CODEX_YOLO_ASK_FOR_APPROVAL" == "1" ]] && \
    result=0

    CODEX_YOLO_FULL_ACCESS_ALLOWED=""
    CODEX_YOLO_PERMISSION_PROFILE=""
    CODEX_YOLO_ASK_FOR_APPROVAL=0
    CODEX_YOLO_BYPASS_CODEX_SANDBOX=0
    return $result
}

_test_configure_permissions_auto_review_alias() {
    CODEX_YOLO_PERMISSION_PROFILE=""
    CODEX_YOLO_ASK_FOR_APPROVAL=0
    CODEX_YOLO_APPROVALS_REVIEWER="user"
    configure_codex_permissions auto-review >/dev/null 2>&1 && \
    [[ "$CODEX_YOLO_PERMISSION_PROFILE" == "codex-auto-review" ]] && \
    [[ "$CODEX_YOLO_ASK_FOR_APPROVAL" == "1" ]] && \
    [[ "$CODEX_YOLO_APPROVALS_REVIEWER" == "auto_review" ]]
}

_test_full_access_disabled_by_requirements_cache() {
    local fake_home
    fake_home="$(mktemp -d)"
    mkdir -p "$fake_home/.codex"
    cat > "$fake_home/.codex/cloud-requirements-cache.json" <<'JSON'
{"signed_payload":{"contents":"allowed_sandbox_modes = [\"read-only\", \"workspace-write\"]\n"}}
JSON

    local old_home="$HOME" result=1
    HOME="$fake_home"
    CODEX_YOLO_FULL_ACCESS_ALLOWED=""

    if ! codex_yolo_full_access_allowed; then
        result=0
    fi

    HOME="$old_home"
    rm -rf "$fake_home"
    return $result
}

_test_full_access_disabled_by_approval_requirements_cache() {
    local fake_home
    fake_home="$(mktemp -d)"
    mkdir -p "$fake_home/.codex"
    cat > "$fake_home/.codex/cloud-requirements-cache.json" <<'JSON'
{"signed_payload":{"contents":"allowed_sandbox_modes = [\"danger-full-access\"]\nallowed_approval_policies = [\"on-request\", \"on-failure\"]\n"}}
JSON

    local old_home="$HOME" result=1
    HOME="$fake_home"
    CODEX_YOLO_FULL_ACCESS_ALLOWED=""

    if ! codex_yolo_full_access_allowed; then
        result=0
    fi

    HOME="$old_home"
    rm -rf "$fake_home"
    return $result
}

_test_configure_permissions_auto_uses_ask_when_approval_never_disabled() {
    local fake_home
    fake_home="$(mktemp -d)"
    mkdir -p "$fake_home/.codex"
    cat > "$fake_home/.codex/cloud-requirements-cache.json" <<'JSON'
{"signed_payload":{"contents":"allowed_sandbox_modes = [\"danger-full-access\"]\napproval_policy = \"on-request\"\n"}}
JSON

    local old_home="$HOME" result=1
    HOME="$fake_home"
    CODEX_YOLO_FULL_ACCESS_ALLOWED=""
    CODEX_YOLO_PERMISSION_PROFILE=""
    CODEX_YOLO_ASK_FOR_APPROVAL=0

    configure_codex_permissions auto >/dev/null 2>&1 || result=2
    if [[ "$result" != "2" && -z "$CODEX_YOLO_PERMISSION_PROFILE" && "$CODEX_YOLO_ASK_FOR_APPROVAL" == "1" ]]; then
        result=0
    fi

    HOME="$old_home"
    CODEX_YOLO_PERMISSION_PROFILE=""
    CODEX_YOLO_ASK_FOR_APPROVAL=0
    rm -rf "$fake_home"
    return $result
}

_test_permission_config_arg() {
    configure_codex_permissions auto-review >/dev/null 2>&1
    CODEX_YOLO_BYPASS_CODEX_SANDBOX=0
    CODEX_YOLO_NETWORK_ACCESS=1
    local output
    output="$(codex_yolo_permission_config_arg)"
    CODEX_YOLO_PERMISSION_PROFILE=""
    CODEX_YOLO_ASK_FOR_APPROVAL=0
    CODEX_YOLO_APPROVALS_REVIEWER="user"
    [[ "$output" == "--sandbox workspace-write --ask-for-approval on-request -c 'approvals_reviewer=\"auto_review\"' -c 'sandbox_workspace_write.network_access=true' " ]]
}

assert_ok "configure_codex_permissions: auto uses Ask for approval" _test_configure_permissions_auto_uses_ask_for_approval
assert_ok "configure_codex_permissions: no-sandbox suppresses manual flags" _test_configure_permissions_container_without_sandbox_suppresses_manual_flags
assert_ok "configure_codex_permissions: auto ignores Full Access availability" _test_configure_permissions_auto_ignores_full_access_availability
assert_ok "configure_codex_permissions: accepts auto-review alias" _test_configure_permissions_auto_review_alias
assert_ok "codex_yolo_full_access_allowed: honors requirements cache" _test_full_access_disabled_by_requirements_cache
assert_ok "codex_yolo_full_access_allowed: honors approval policy requirements cache" _test_full_access_disabled_by_approval_requirements_cache
assert_ok "configure_codex_permissions: auto uses Ask when approval never is disabled" _test_configure_permissions_auto_uses_ask_when_approval_never_disabled
assert_ok "codex_yolo_permission_config_arg: emits Auto-review and network overrides" _test_permission_config_arg

section "configure_codex_sandbox — Sandbox fallback"

_make_codex_sandbox_stub() {
    local dir="$1" exit_code="$2" message="${3:-bwrap: No permissions to create new namespace}"
    cat > "$dir/codex" <<EOF
#!/usr/bin/env bash
if [[ "\$1 \$2 \$3" == "sandbox linux true" ]]; then
    if [[ "$exit_code" -eq 0 ]]; then
        exit 0
    fi
    echo "$message" >&2
    exit "$exit_code"
fi
exit 0
EOF
    chmod +x "$dir/codex"
}

_test_configure_auto_sandbox_supported() {
    local stub_dir old_path result
    stub_dir="$(mktemp -d)"
    _make_codex_sandbox_stub "$stub_dir" 0
    old_path="$PATH"
    PATH="$stub_dir:$PATH"
    CODEX_YOLO_TEST_UNAME_S=Linux
    CODEX_YOLO_CONTAINER_DETECTED=0
    CODEX_YOLO_SANDBOX_PROBE_RESULT=""
    CODEX_YOLO_SANDBOX_PROBE_MESSAGE=""

    configure_codex_sandbox auto >/dev/null 2>&1
    result=$?

    PATH="$old_path"
    unset CODEX_YOLO_TEST_UNAME_S
    unset CODEX_YOLO_CONTAINER_DETECTED
    rm -rf "$stub_dir"

    (( result == 0 )) && \
    (( CODEX_YOLO_BYPASS_CODEX_SANDBOX == 0 )) && \
    (( CODEX_YOLO_FORCE_CODEX_SANDBOX == 0 ))
}

_test_configure_auto_sandbox_unsupported() {
    local stub_dir old_path result
    stub_dir="$(mktemp -d)"
    _make_codex_sandbox_stub "$stub_dir" 1
    old_path="$PATH"
    PATH="$stub_dir:$PATH"
    CODEX_YOLO_TEST_UNAME_S=Linux
    CODEX_YOLO_CONTAINER_DETECTED=0
    CODEX_YOLO_SANDBOX_PROBE_RESULT=""
    CODEX_YOLO_SANDBOX_PROBE_MESSAGE=""

    configure_codex_sandbox auto >/dev/null 2>&1
    result=$?

    PATH="$old_path"
    unset CODEX_YOLO_TEST_UNAME_S
    unset CODEX_YOLO_CONTAINER_DETECTED
    rm -rf "$stub_dir"

    (( result == 0 )) && \
    (( CODEX_YOLO_BYPASS_CODEX_SANDBOX == 1 )) && \
    (( CODEX_YOLO_FORCE_CODEX_SANDBOX == 0 ))
}

_test_configure_auto_container_failure_uses_fake_bwrap() {
    local message="$1" stub_dir old_path result fake_dir
    stub_dir="$(mktemp -d)"
    _make_codex_sandbox_stub "$stub_dir" 1 "$message"
    fake_dir="$stub_dir/fake-bwrap"
    old_path="$PATH"
    PATH="$stub_dir:$PATH"
    CODEX_YOLO_TEST_UNAME_S=Linux
    CODEX_YOLO_CONTAINER_DETECTED=1
    CODEX_YOLO_SANDBOX_PROBE_RESULT=""
    CODEX_YOLO_SANDBOX_PROBE_MESSAGE=""
    CODEX_YOLO_FAKE_BWRAP_DIR="$fake_dir"
    CODEX_YOLO_FAKE_BWRAP_ENABLED=0

    configure_codex_sandbox auto >/dev/null 2>&1
    result=$?

    PATH="$old_path"
    unset CODEX_YOLO_TEST_UNAME_S
    unset CODEX_YOLO_CONTAINER_DETECTED

    local ok=1
    (( result == 0 )) && \
    (( CODEX_YOLO_BYPASS_CODEX_SANDBOX == 1 )) && \
    (( CODEX_YOLO_FAKE_BWRAP_ENABLED == 1 )) && \
    [[ -x "$fake_dir/bwrap" ]] && ok=0

    rm -rf "$stub_dir"
    return $ok
}

_test_fake_bwrap_execs_command_after_separator() {
    local dir output
    dir="$(mktemp -d)"
    CODEX_YOLO_FAKE_BWRAP_DIR="$dir"
    CODEX_YOLO_FAKE_BWRAP_ENABLED=0

    codex_yolo_enable_fake_bwrap >/dev/null 2>&1 || {
        rm -rf "$dir"
        return 1
    }

    output="$("$dir/bwrap" --ro-bind / / -- bash -lc 'printf ok')" || {
        rm -rf "$dir"
        return 1
    }

    rm -rf "$dir"
    [[ "$output" == "ok" ]]
}

_test_build_agent_cmd_prefixes_fake_bwrap_path() {
    CODEX_YOLO_FAKE_BWRAP_DIR="/tmp/codex-yolo-test-bwrap"
    CODEX_YOLO_BYPASS_CODEX_SANDBOX=1
    CODEX_YOLO_FORCE_CODEX_SANDBOX=0

    local output
    output="$(build_agent_cmd "" "fix the bug")"

    CODEX_YOLO_FAKE_BWRAP_DIR=""
    CODEX_YOLO_BYPASS_CODEX_SANDBOX=0

    [[ "$output" == "PATH='/tmp/codex-yolo-test-bwrap':\"\$PATH\" codex --dangerously-bypass-approvals-and-sandbox 'fix the bug'" ]]
}

_test_configure_no_sandbox_option() {
    configure_codex_sandbox off >/dev/null 2>&1 && \
    (( CODEX_YOLO_BYPASS_CODEX_SANDBOX == 1 )) && \
    (( CODEX_YOLO_FORCE_CODEX_SANDBOX == 0 ))
}

_test_configure_force_sandbox_option() {
    configure_codex_sandbox force >/dev/null 2>&1 && \
    (( CODEX_YOLO_BYPASS_CODEX_SANDBOX == 0 )) && \
    (( CODEX_YOLO_FORCE_CODEX_SANDBOX == 1 ))
}

assert_ok "configure_codex_sandbox: auto keeps sandbox when probe succeeds" _test_configure_auto_sandbox_supported
assert_ok "configure_codex_sandbox: auto bypasses sandbox when probe fails" _test_configure_auto_sandbox_unsupported
assert_ok "bwrap matcher: accepts exact Docker namespace error" \
    codex_yolo_bwrap_namespace_error "bwrap: No permissions to create new namespace"
assert_ok "configure_codex_sandbox: Docker namespace error uses fake bwrap" \
    _test_configure_auto_container_failure_uses_fake_bwrap "bwrap: No permissions to create new namespace"
assert_ok "configure_codex_sandbox: any container probe failure uses fake bwrap" \
    _test_configure_auto_container_failure_uses_fake_bwrap "sandbox helper failed without a known bwrap message"
assert_ok "fake bwrap: executes command after separator" _test_fake_bwrap_execs_command_after_separator
assert_ok "build_agent_cmd: prefixes fake bwrap path" _test_build_agent_cmd_prefixes_fake_bwrap_path
assert_ok "configure_codex_sandbox: --no-codex-sandbox bypasses sandbox" _test_configure_no_sandbox_option
assert_ok "configure_codex_sandbox: --force-codex-sandbox forces sandbox" _test_configure_force_sandbox_option

CODEX_YOLO_BYPASS_CODEX_SANDBOX=0
CODEX_YOLO_FORCE_CODEX_SANDBOX=0
CODEX_YOLO_SANDBOX_PROBE_RESULT=""
CODEX_YOLO_SANDBOX_PROBE_MESSAGE=""
CODEX_YOLO_CONTAINER_DETECTED=""
CODEX_YOLO_FAKE_BWRAP_DIR=""
CODEX_YOLO_FAKE_BWRAP_ENABLED=0

###############################################################################
#                       ENSURE_CODEX_CONFIG                                   #
###############################################################################

section "ensure_codex_config — Codex config setup"

_test_config_creates_dir() {
    local fake_home
    fake_home="$(mktemp -d)"
    # No .codex dir at all
    HOME="$fake_home" ensure_codex_config 2>/dev/null

    local result=1
    [[ -d "$fake_home/.codex" ]] && result=0
    rm -rf "$fake_home"
    return $result
}

_test_config_creates_toml() {
    local fake_home
    fake_home="$(mktemp -d)"
    HOME="$fake_home" ensure_codex_config 2>/dev/null

    local result=1
    [[ -f "$fake_home/.codex/config.toml" ]] && result=0
    rm -rf "$fake_home"
    return $result
}

_test_config_creates_runtime_defaults() {
    local fake_home
    fake_home="$(mktemp -d)"
    HOME="$fake_home" ensure_codex_config 2>/dev/null

    local config_file="$fake_home/.codex/config.toml" result=1
    if grep -q '^approval_policy = "on-request"$' "$config_file" && \
       grep -q '^sandbox_mode = "workspace-write"$' "$config_file" && \
       awk '
           /^\[features\]$/ { in_features = 1; next }
           /^\[/ { in_features = 0 }
           in_features && /^shell_tool = true$/ { shell_tool = 1 }
           in_features && /^code_mode_host = true$/ { code_mode_host = 1 }
           END { exit shell_tool && code_mode_host ? 0 : 1 }
       ' "$config_file" && \
       ! grep -q '^unified_exec[[:space:]]*=' "$config_file"; then
        result=0
    fi
    rm -rf "$fake_home"
    return $result
}

_test_config_reconciles_runtime_defaults() {
    local fake_home
    fake_home="$(mktemp -d)"
    mkdir -p "$fake_home/.codex"
    cat > "$fake_home/.codex/config.toml" <<'EOF'
approval_policy = "never"
sandbox_mode = "read-only"
model = "gpt-5.5"

[features]
shell_tool = false
unified_exec = false
code_mode_host = false
apps = true

[tui]
status_line = ["current-dir"]
EOF

    HOME="$fake_home" CODEX_YOLO_NO_BELL=1 CODEX_YOLO_NO_PERMISSION_HOOK=1 ensure_codex_config 2>/dev/null

    local config_file="$fake_home/.codex/config.toml" result=1
    if [[ "$(grep -c '^approval_policy = "on-request"$' "$config_file")" == "1" ]] && \
       [[ "$(grep -c '^sandbox_mode = "workspace-write"$' "$config_file")" == "1" ]] && \
       [[ "$(grep -c '^\[features\]$' "$config_file")" == "1" ]] && \
       [[ "$(grep -c '^shell_tool = true$' "$config_file")" == "1" ]] && \
       [[ "$(grep -c '^unified_exec = false$' "$config_file")" == "1" ]] && \
       ! grep -q '^unified_exec = true$' "$config_file" && \
       [[ "$(grep -c '^code_mode_host = true$' "$config_file")" == "1" ]] && \
       grep -q '^apps = true$' "$config_file" && \
       grep -q '^model = "gpt-5.5"$' "$config_file"; then
        result=0
    fi
    rm -rf "$fake_home"
    return $result
}

_test_config_removes_legacy_unified_exec_override() {
    local fake_home
    fake_home="$(mktemp -d)"
    mkdir -p "$fake_home/.codex"
    cat > "$fake_home/.codex/config.toml" <<'EOF'
[features]
unified_exec = true # written by an older codex-yolo release
EOF

    HOME="$fake_home" CODEX_YOLO_NO_BELL=1 CODEX_YOLO_NO_PERMISSION_HOOK=1 ensure_codex_config 2>/dev/null

    local config_file="$fake_home/.codex/config.toml" result=1
    if ! grep -q '^unified_exec[[:space:]]*=' "$config_file" && \
       grep -q '^shell_tool = true$' "$config_file" && \
       grep -q '^code_mode_host = true$' "$config_file"; then
        result=0
    fi
    rm -rf "$fake_home"
    return $result
}

_test_config_creates_tui_status_line() {
    local fake_home
    fake_home="$(mktemp -d)"
    HOME="$fake_home" ensure_codex_config 2>/dev/null

    local result content
    content="$(cat "$fake_home/.codex/config.toml")"
    result=1
    [[ "$content" == *"[tui]"* ]] && \
    [[ "$content" == *"$(codex_yolo_tui_status_line)"* ]] && result=0
    rm -rf "$fake_home"
    return $result
}

_test_config_idempotent() {
    local fake_home
    fake_home="$(mktemp -d)"
    mkdir -p "$fake_home/.codex"
    echo 'approval_policy = "on-request"' > "$fake_home/.codex/config.toml"

    local before after
    HOME="$fake_home" ensure_codex_config 2>/dev/null
    before="$(cat "$fake_home/.codex/config.toml")"
    HOME="$fake_home" ensure_codex_config 2>/dev/null
    after="$(cat "$fake_home/.codex/config.toml")"
    rm -rf "$fake_home"

    [[ "$before" == "$after" ]]
}

_test_config_appends_tui_status_line_to_existing_config() {
    local fake_home
    fake_home="$(mktemp -d)"
    mkdir -p "$fake_home/.codex"
    cat > "$fake_home/.codex/config.toml" <<'EOF'
approval_policy = "untrusted"
sandbox_mode = "read-only"
model = "o4-mini"
EOF

    HOME="$fake_home" ensure_codex_config 2>/dev/null

    local result
    result="$(cat "$fake_home/.codex/config.toml")"
    rm -rf "$fake_home"

    [[ "$result" == *"approval_policy"* ]] && \
    [[ "$result" == *"model"* ]] && \
    [[ "$result" == *"[tui]"* ]] && \
    [[ "$result" == *"$(codex_yolo_tui_status_line)"* ]]
}

_test_config_inserts_status_line_into_existing_tui() {
    local fake_home
    fake_home="$(mktemp -d)"
    mkdir -p "$fake_home/.codex"
    cat > "$fake_home/.codex/config.toml" <<'EOF'
model = "o4-mini"

[tui]
show_raw_agent_reasoning = true

[profiles.fast]
model = "gpt-5.4-mini"
EOF

    HOME="$fake_home" ensure_codex_config 2>/dev/null

    local config_file result tui_count
    config_file="$fake_home/.codex/config.toml"
    tui_count="$(grep -c '^\[tui\]$' "$config_file" || true)"
    result=1
    if [[ "$tui_count" == "1" ]] && codex_yolo_config_has_tui_status_line "$config_file"; then
        result=0
    fi
    rm -rf "$fake_home"
    return $result
}

_test_config_preserves_existing_status_line() {
    local fake_home
    fake_home="$(mktemp -d)"
    mkdir -p "$fake_home/.codex"
    cat > "$fake_home/.codex/config.toml" <<'EOF'
approval_policy = "on-request"
sandbox_mode = "workspace-write"

[features]
shell_tool = true
unified_exec = false
code_mode_host = true

[tui]
status_line = ["current-dir"]
EOF

    local before after
    before="$(cat "$fake_home/.codex/config.toml")"
    HOME="$fake_home" CODEX_YOLO_NO_BELL=1 CODEX_YOLO_NO_PERMISSION_HOOK=1 ensure_codex_config 2>/dev/null
    after="$(cat "$fake_home/.codex/config.toml")"
    rm -rf "$fake_home"

    [[ "$before" == "$after" ]]
}

assert_ok "ensure_codex_config: creates .codex directory" _test_config_creates_dir
assert_ok "ensure_codex_config: creates config.toml" _test_config_creates_toml
assert_ok "ensure_codex_config: creates runtime defaults" _test_config_creates_runtime_defaults
assert_ok "ensure_codex_config: reconciles runtime defaults" _test_config_reconciles_runtime_defaults
assert_ok "ensure_codex_config: removes legacy unified_exec override" _test_config_removes_legacy_unified_exec_override
assert_ok "ensure_codex_config: creates TUI status line" _test_config_creates_tui_status_line
assert_ok "ensure_codex_config: idempotent after configuring TUI" _test_config_idempotent
assert_ok "ensure_codex_config: appends TUI status line to existing config" _test_config_appends_tui_status_line_to_existing_config
assert_ok "ensure_codex_config: inserts status line into existing TUI table" _test_config_inserts_status_line_into_existing_tui
assert_ok "ensure_codex_config: preserves existing TUI status line" _test_config_preserves_existing_status_line

###############################################################################
#              STOP BELL HOOK — JSON output + explicit review             #
###############################################################################

section "ensure_codex_config — Stop bell hook"

_test_bell_installed() {
    local fake_home; fake_home="$(mktemp -d)"
    HOME="$fake_home" ensure_codex_config 2>/dev/null
    local content; content="$(cat "$fake_home/.codex/config.toml")"
    rm -rf "$fake_home"
    [[ "$content" == *"[[hooks.Stop]]"* ]] && \
    [[ "$content" == *"$CODEX_YOLO_STOP_BELL_COMMAND"* ]]
}

# New and changed commands must use Codex's review flow. PermissionRequest's
# existing behavior is independent, so identify Stop keys rather than all hashes.
_test_bell_requires_review() {
    local fake_home; fake_home="$(mktemp -d)"
    HOME="$fake_home" ensure_codex_config 2>/dev/null
    local content; content="$(cat "$fake_home/.codex/config.toml")"
    rm -rf "$fake_home"
    [[ "$content" != *":stop:"* ]]
}

_test_bell_idempotent() {
    local fake_home; fake_home="$(mktemp -d)"
    HOME="$fake_home" ensure_codex_config 2>/dev/null
    cp "$fake_home/.codex/config.toml" "$fake_home/before"
    HOME="$fake_home" ensure_codex_config 2>/dev/null
    local result=0
    cmp -s "$fake_home/before" "$fake_home/.codex/config.toml" || result=1
    rm -rf "$fake_home"
    return "$result"
}

_test_bell_existing_untrusted_stays_untrusted() {
    local fake_home; fake_home="$(mktemp -d)"; mkdir -p "$fake_home/.codex"
    codex_yolo_stop_bell_block > "$fake_home/.codex/config.toml"
    HOME="$fake_home" ensure_codex_config 2>/dev/null
    local content; content="$(cat "$fake_home/.codex/config.toml")"
    rm -rf "$fake_home"
    [[ "$content" == *"$CODEX_YOLO_STOP_BELL_COMMAND"* ]] && \
    [[ "$content" != *":stop:"* ]]
}

_test_bell_opt_out() {
    local fake_home; fake_home="$(mktemp -d)"
    HOME="$fake_home" CODEX_YOLO_NO_BELL=1 ensure_codex_config 2>/dev/null
    local content; content="$(cat "$fake_home/.codex/config.toml")"
    rm -rf "$fake_home"
    [[ "$content" != *"[[hooks.Stop]]"* ]] && [[ "$content" != *":stop:"* ]]
}

_test_bell_opt_out_preserves_legacy_command() {
    local fake_home; fake_home="$(mktemp -d)"; mkdir -p "$fake_home/.codex"
    {
        printf '[[hooks.Stop]]\n[[hooks.Stop.hooks]]\n'
        printf "type = \"command\"\ncommand = '%s'\ntimeout = 30\n" "$CODEX_YOLO_LEGACY_STOP_BELL_COMMAND"
    } > "$fake_home/.codex/config.toml"
    HOME="$fake_home" CODEX_YOLO_NO_BELL=1 ensure_codex_config 2>/dev/null
    local content; content="$(cat "$fake_home/.codex/config.toml")"
    rm -rf "$fake_home"
    [[ "$content" == *"$CODEX_YOLO_LEGACY_STOP_BELL_COMMAND"* ]] && \
    [[ "$content" != *"$CODEX_YOLO_STOP_BELL_COMMAND"* ]]
}

_test_bell_preserves_foreign_stop_hook() {
    local fake_home; fake_home="$(mktemp -d)"; mkdir -p "$fake_home/.codex"
    cat > "$fake_home/.codex/config.toml" <<'EOF'
[[hooks.Stop]]

[[hooks.Stop.hooks]]
type = "command"
command = 'echo custom'
timeout = 5
EOF
    HOME="$fake_home" ensure_codex_config 2>/dev/null
    local content; content="$(cat "$fake_home/.codex/config.toml")"
    rm -rf "$fake_home"
    [[ "$content" == *"echo custom"* ]] && \
    [[ "$content" != *"$CODEX_YOLO_STOP_BELL_COMMAND"* ]] && \
    [[ "$content" != *":stop:"* ]]
}

assert_ok "stop bell: installs hooks.Stop bell hook" _test_bell_installed
assert_ok "stop bell: new command requires normal hook review" _test_bell_requires_review
assert_ok "stop bell: idempotent (entire generated config unchanged)" _test_bell_idempotent
assert_ok "stop bell: existing untrusted command remains untrusted" _test_bell_existing_untrusted_stays_untrusted
assert_ok "stop bell: CODEX_YOLO_NO_BELL=1 opts out of hook + trust" _test_bell_opt_out
assert_ok "stop bell: opt-out also skips legacy migration" _test_bell_opt_out_preserves_legacy_command
assert_ok "stop bell: leaves a foreign Stop hook untrusted/untouched" _test_bell_preserves_foreign_stop_hook
if command -v python3 >/dev/null 2>&1; then
    assert_ok "stop bell: exact migration, trust preservation, TOML and tty output" \
        python3 "$SCRIPT_DIR/test_stop_bell.py"
else
    assert_skip "stop bell: exact migration, trust preservation, TOML and tty output" "python3 unavailable"
fi

###############################################################################
#     PERMISSION-MARKER HOOK — install + pre-trust + hook command behavior    #
###############################################################################

section "ensure_codex_config — PermissionRequest marker hook"

_test_perm_hook_installed() {
    local fake_home; fake_home="$(mktemp -d)"
    HOME="$fake_home" ensure_codex_config 2>/dev/null
    local content; content="$(cat "$fake_home/.codex/config.toml")"
    rm -rf "$fake_home"
    [[ "$content" == *"[[hooks.PermissionRequest]]"* ]] && \
    [[ "$content" == *"CODEX_YOLO_WAITING_DIR"* ]]
}

_test_perm_hook_pretrusted() {
    local fake_home; fake_home="$(mktemp -d)"
    HOME="$fake_home" ensure_codex_config 2>/dev/null
    local cfg="$fake_home/.codex/config.toml" content
    content="$(cat "$cfg")"
    rm -rf "$fake_home"
    [[ "$content" == *"$CODEX_YOLO_PERMISSION_HOOK_TRUSTED_HASH"* ]] && \
    [[ "$content" == *"[hooks.state.\"$cfg:permission_request:0:0\"]"* ]]
}

_test_perm_hook_idempotent() {
    local fake_home; fake_home="$(mktemp -d)"
    HOME="$fake_home" ensure_codex_config 2>/dev/null
    HOME="$fake_home" ensure_codex_config 2>/dev/null
    local cfg="$fake_home/.codex/config.toml" hooks trust
    hooks="$(grep -c '^\[\[hooks.PermissionRequest\]\]$' "$cfg")"
    trust="$(grep -c "$CODEX_YOLO_PERMISSION_HOOK_TRUSTED_HASH" "$cfg")"
    rm -rf "$fake_home"
    [[ "$hooks" == "1" && "$trust" == "1" ]]
}

_test_perm_hook_opt_out() {
    local fake_home; fake_home="$(mktemp -d)"
    HOME="$fake_home" CODEX_YOLO_NO_PERMISSION_HOOK=1 ensure_codex_config 2>/dev/null
    local content; content="$(cat "$fake_home/.codex/config.toml")"
    rm -rf "$fake_home"
    [[ "$content" != *"[[hooks.PermissionRequest]]"* ]] && \
    [[ "$content" != *"$CODEX_YOLO_PERMISSION_HOOK_TRUSTED_HASH"* ]]
}

# A user's own PermissionRequest hook is left untouched, and we do NOT inject
# a trust entry for a hook we don't own (:0:0 would target theirs).
_test_perm_hook_preserves_foreign_hook() {
    local fake_home; fake_home="$(mktemp -d)"; mkdir -p "$fake_home/.codex"
    cat > "$fake_home/.codex/config.toml" <<'EOF'
[[hooks.PermissionRequest]]

[[hooks.PermissionRequest.hooks]]
type = "command"
command = 'echo custom-perm'
timeout = 5
EOF
    HOME="$fake_home" ensure_codex_config 2>/dev/null
    local content; content="$(cat "$fake_home/.codex/config.toml")"
    rm -rf "$fake_home"
    [[ "$content" == *"echo custom-perm"* ]] && \
    [[ "$content" != *"CODEX_YOLO_WAITING_DIR"* ]] && \
    [[ "$content" != *"$CODEX_YOLO_PERMISSION_HOOK_TRUSTED_HASH"* ]]
}

# The full config (TUI table + both hooks + both trust entries) must stay
# valid TOML — a parse error would brick every codex launch.
_test_perm_hook_config_valid_toml() {
    command -v python3 >/dev/null 2>&1 || return 0
    python3 -c 'import tomllib' 2>/dev/null || return 0
    local fake_home; fake_home="$(mktemp -d)"
    HOME="$fake_home" ensure_codex_config 2>/dev/null
    local result=0
    python3 -c 'import tomllib,sys; tomllib.load(open(sys.argv[1],"rb"))' \
        "$fake_home/.codex/config.toml" || result=1
    rm -rf "$fake_home"
    return $result
}

assert_ok "perm hook: installs hooks.PermissionRequest marker hook" _test_perm_hook_installed
assert_ok "perm hook: pre-trusts the marker hook (no startup modal)" _test_perm_hook_pretrusted
assert_ok "perm hook: idempotent (no duplicate hook/trust)" _test_perm_hook_idempotent
assert_ok "perm hook: CODEX_YOLO_NO_PERMISSION_HOOK=1 opts out" _test_perm_hook_opt_out
assert_ok "perm hook: leaves a foreign PermissionRequest hook untouched" _test_perm_hook_preserves_foreign_hook
assert_ok "perm hook: resulting config parses as TOML" _test_perm_hook_config_valid_toml

section "permission-marker hook command — marker writes"

# Exercise the hook command exactly like Codex does: JSON payload on stdin,
# TMUX_PANE + CODEX_YOLO_WAITING_DIR in the environment.
_run_perm_hook_cmd() {  # $1 = stdin payload, $2 = TMUX_PANE, $3 = waiting dir
    printf '%s' "$1" | TMUX_PANE="$2" CODEX_YOLO_WAITING_DIR="$3" \
        sh -c "$CODEX_YOLO_PERMISSION_HOOK_COMMAND"
}

_perm_payload='{"hook_event_name":"PermissionRequest","model":"gpt-5.5","permission_mode":"default","tool_name":"Bash","tool_input":{"command":"uname -a"}}'

_hook_tmp="$(mktemp -d)"

assert_ok "perm hook cmd: PermissionRequest payload exits 0" \
    _run_perm_hook_cmd "$_perm_payload" '%7' "$_hook_tmp"
assert_ok "perm hook cmd: writes marker named after pane" \
    test -f "$_hook_tmp/%7"
assert_ok "perm hook cmd: marker line 1 holds an epoch timestamp" \
    bash -c "head -n1 '$_hook_tmp/%7' | grep -qE '^[0-9]+\$'"
assert_ok "perm hook cmd: marker line 2 holds the payload" \
    grep -q '"tool_name":"Bash"' "$_hook_tmp/%7"
# No temp file is left behind by the atomic write
assert_eq "perm hook cmd: atomic write leaves only the pane marker" \
    "%7" "$(ls "$_hook_tmp")"

# Non-PermissionRequest payloads (defensive: the hook is registered only for
# PermissionRequest, but must not write markers if ever fed anything else)
rm -f "$_hook_tmp"/* 2>/dev/null
assert_ok "perm hook cmd: Stop payload exits 0" \
    _run_perm_hook_cmd '{"hook_event_name":"Stop","last_assistant_message":"done"}' '%7' "$_hook_tmp"
assert_fail "perm hook cmd: Stop payload writes no marker" \
    test -f "$_hook_tmp/%7"

# Outside a codex-yolo session there is no waiting dir — still exits 0
# (hooks must not surface errors into the Codex session).
rm -f "$_hook_tmp"/* 2>/dev/null
assert_ok "perm hook cmd: no CODEX_YOLO_WAITING_DIR exits 0" \
    _run_perm_hook_cmd "$_perm_payload" '%7' ''
assert_eq "perm hook cmd: no CODEX_YOLO_WAITING_DIR writes nothing" \
    "" "$(ls "$_hook_tmp" 2>/dev/null)"

# Outside tmux there is no pane to mark — still exits 0.
assert_ok "perm hook cmd: no TMUX_PANE exits 0" \
    _run_perm_hook_cmd "$_perm_payload" '' "$_hook_tmp"
assert_eq "perm hook cmd: no TMUX_PANE writes nothing" \
    "" "$(ls "$_hook_tmp" 2>/dev/null)"

# The command must stay a valid single-quoted TOML literal: single quotes
# inside it would truncate the string and corrupt the config.
assert_fail "perm hook cmd: contains no single quotes (TOML literal safety)" \
    bash -c "printf '%s' \"\$CODEX_YOLO_PERMISSION_HOOK_COMMAND\" | grep -qF \"'\""

rm -rf "$_hook_tmp"

###############################################################################
#                 BEST-MODEL AUTO-SELECTION (resolve_best_model)              #
###############################################################################

section "resolve_best_model — best-model auto-selection"

assert_contains "resolve_best_model: default candidates start with GPT-6.3-Astra" \
    "$(sed -n '/^CODEX_YOLO_MODEL_CANDIDATES=/p' "$SCRIPT_DIR/lib/common.sh")" \
    'gpt-6.3-astra gpt-6.2-astra gpt-6-astra gpt-5.6-sol gpt-5.6-terra gpt-5.6-luna gpt-5.5'

_rbm_tmp="$(mktemp -d)"
# Pin the knobs this section asserts against (a user-exported
# CODEX_YOLO_MODEL_CANDIDATES would otherwise change candidate order and
# fail correct code); restored after the section.
_rbm_prev_candidates="$CODEX_YOLO_MODEL_CANDIDATES"
_rbm_prev_ttl="$CODEX_YOLO_MODEL_CACHE_TTL"
CODEX_YOLO_MODEL_CANDIDATES="gpt-6.3-astra gpt-6.2-astra gpt-6-astra gpt-5.6-sol gpt-5.6-terra gpt-5.6-luna gpt-5.5"
CODEX_YOLO_MODEL_CACHE_TTL=86400
model_cache_file() { echo "$_rbm_tmp/model-cache"; }

# Probe stub: a model is "available" iff listed in _RBM_AVAILABLE
codex_yolo_probe_model() {
    [[ " $_RBM_AVAILABLE " == *" $1 "* ]]
}

_RBM_AVAILABLE="gpt-6.3-astra gpt-6.2-astra gpt-6-astra gpt-5.6-sol gpt-5.6-terra gpt-5.6-luna gpt-5.5"
_out="$(resolve_best_model 2>/dev/null)"
assert_eq "resolve_best_model: picks gpt-6.3-astra when available" "gpt-6.3-astra" "$_out"

assert_eq "resolve_best_model: caches the winner" \
    "gpt-6.3-astra" "$(head -1 "$_rbm_tmp/model-cache")"
assert_eq "resolve_best_model: caches candidate order" \
    "$CODEX_YOLO_MODEL_CANDIDATES" "$(sed -n '2p' "$_rbm_tmp/model-cache")"

_RBM_AVAILABLE="gpt-5.6-terra"
_out="$(resolve_best_model 2>/dev/null)"
assert_eq "resolve_best_model: fresh cache short-circuits probing" \
    "gpt-6.3-astra" "$_out"

rm -f "$_rbm_tmp/model-cache"
_RBM_AVAILABLE="gpt-6.2-astra gpt-6-astra gpt-5.6-sol"
_out="$(resolve_best_model 2>/dev/null)"
assert_eq "resolve_best_model: falls back to GPT-6.2-Astra when GPT-6.3 is unavailable" "gpt-6.2-astra" "$_out"

rm -f "$_rbm_tmp/model-cache"
_RBM_AVAILABLE="gpt-6-astra gpt-5.6-sol"
_out="$(resolve_best_model 2>/dev/null)"
assert_eq "resolve_best_model: falls back to GPT-6-Astra when newer Astra models are unavailable" "gpt-6-astra" "$_out"

rm -f "$_rbm_tmp/model-cache"
_RBM_AVAILABLE="gpt-5.6-sol gpt-5.6-terra"
_out="$(resolve_best_model 2>/dev/null)"
assert_eq "resolve_best_model: falls back to sol when all Astra models are unavailable" "gpt-5.6-sol" "$_out"

rm -f "$_rbm_tmp/model-cache"
_RBM_AVAILABLE="gpt-5.6-terra"
_out="$(resolve_best_model 2>/dev/null)"
assert_eq "resolve_best_model: falls back to terra" "gpt-5.6-terra" "$_out"

rm -f "$_rbm_tmp/model-cache"
_RBM_AVAILABLE="gpt-5.6-luna gpt-5.5"
_out="$(resolve_best_model 2>/dev/null)"
assert_eq "resolve_best_model: falls back to luna" "gpt-5.6-luna" "$_out"

rm -f "$_rbm_tmp/model-cache"
_RBM_AVAILABLE="gpt-5.5"
_out="$(resolve_best_model 2>/dev/null)"
assert_eq "resolve_best_model: falls back to gpt-5.5" "gpt-5.5" "$_out"

rm -f "$_rbm_tmp/model-cache"
_RBM_AVAILABLE=""
_out="$(resolve_best_model 2>/dev/null)"
assert_eq "resolve_best_model: empty when no candidate works" "" "$_out"

assert_ok "resolve_best_model: returns 0 even when no candidate works" \
    resolve_best_model 2>/dev/null

# An expired cache is re-probed
rm -f "$_rbm_tmp/model-cache"
_RBM_AVAILABLE="gpt-5.6-terra"
resolve_best_model >/dev/null 2>&1   # caches gpt-5.6-terra
CODEX_YOLO_MODEL_CACHE_TTL=0
_RBM_AVAILABLE="gpt-6.3-astra"
_out="$(resolve_best_model 2>/dev/null)"
assert_eq "resolve_best_model: expired cache re-probes" "gpt-6.3-astra" "$_out"
CODEX_YOLO_MODEL_CACHE_TTL=86400

# A cached model that is no longer in the candidate list is discarded —
# changing CODEX_YOLO_MODEL_CANDIDATES takes effect immediately
rm -f "$_rbm_tmp/model-cache"
_RBM_AVAILABLE="gpt-6.3-astra gpt-6.2-astra gpt-6-astra gpt-5.6-sol gpt-5.6-terra gpt-5.6-luna gpt-5.5"
resolve_best_model >/dev/null 2>&1   # caches gpt-6.3-astra
CODEX_YOLO_MODEL_CANDIDATES="gpt-5.6-sol gpt-5.6-terra gpt-5.6-luna gpt-5.5"
_out="$(resolve_best_model 2>/dev/null)"
assert_eq "resolve_best_model: cached model outside candidates re-probes" "gpt-5.6-sol" "$_out"
CODEX_YOLO_MODEL_CANDIDATES="gpt-6.3-astra gpt-6.2-astra gpt-6-astra gpt-5.6-sol gpt-5.6-terra gpt-5.6-luna gpt-5.5"

# Reordering the same candidates invalidates the cache even though its winner
# remains in the list, allowing a newly preferred model to win immediately.
_RBM_AVAILABLE="gpt-6.3-astra gpt-6.2-astra gpt-6-astra gpt-5.6-sol gpt-5.6-terra gpt-5.6-luna gpt-5.5"
resolve_best_model >/dev/null 2>&1   # re-caches Astra under the full list
CODEX_YOLO_MODEL_CANDIDATES="gpt-5.6-sol gpt-6.3-astra gpt-6.2-astra gpt-6-astra gpt-5.6-terra gpt-5.6-luna gpt-5.5"
_out="$(resolve_best_model 2>/dev/null)"
assert_eq "resolve_best_model: reordered candidates invalidate cache" "gpt-5.6-sol" "$_out"
CODEX_YOLO_MODEL_CANDIDATES="gpt-6.3-astra gpt-6.2-astra gpt-6-astra gpt-5.6-sol gpt-5.6-terra gpt-5.6-luna gpt-5.5"

# A fresh cache from the previous default list must not hide GPT-6.3-Astra.
printf '%s\n%s\n' 'gpt-6.2-astra' \
    'gpt-6.2-astra gpt-6-astra gpt-5.6-sol gpt-5.6-terra gpt-5.6-luna gpt-5.5' \
    > "$_rbm_tmp/model-cache"
_RBM_AVAILABLE="gpt-6.3-astra gpt-6.2-astra gpt-6-astra"
_out="$(resolve_best_model 2>/dev/null)"
assert_eq "resolve_best_model: upgrading defaults replaces a fresh older Astra cache" "gpt-6.3-astra" "$_out"

# One-line caches from older codex-yolo versions have no candidate fingerprint
# and are re-probed once under the new cache format.
printf '%s\n' 'gpt-6.3-astra' > "$_rbm_tmp/model-cache"
_RBM_AVAILABLE="gpt-5.6-sol gpt-5.6-terra"
_out="$(resolve_best_model 2>/dev/null)"
assert_eq "resolve_best_model: legacy cache is refreshed" "gpt-5.6-sol" "$_out"

assert_eq "compatible effort: Ultra stays enabled for GPT-6.3-Astra" "ultra" \
    "$(codex_yolo_compatible_effort gpt-6.3-astra ultra)"
assert_eq "compatible effort: Luna caps default Ultra at max" "max" \
    "$(codex_yolo_compatible_effort gpt-5.6-luna ultra)"
assert_eq "compatible effort: GPT-5.5 caps default Ultra at xhigh" "xhigh" \
    "$(codex_yolo_compatible_effort gpt-5.5 ultra)"
assert_eq "compatible effort: Codex Spark caps default Ultra at xhigh" "xhigh" \
    "$(codex_yolo_compatible_effort gpt-5.3-codex-spark ultra)"

rm -rf "$_rbm_tmp"
unset _RBM_AVAILABLE
CODEX_YOLO_MODEL_CANDIDATES="$_rbm_prev_candidates"
CODEX_YOLO_MODEL_CACHE_TTL="$_rbm_prev_ttl"

###############################################################################
#         control pane — Codex hook-review modal detection (>=0.136)         #
###############################################################################

section "control pane — hook-review modal"

_HOOK_DETAIL=$'  Stop hooks\n  1 hook needs review before it can run.\n\n  [!] Hook 1 \xc2\xb7 new\n  Press t to trust; esc to go back'
_HOOK_MENU=$'  Hooks need review\n  1 hook is new or changed.\n\n\xe2\x80\xba 1. Review hooks\n  2. Trust all and continue\n  3. Continue without trusting (hooks won\x27t run)\n  Press enter to confirm or esc to go back'
_HOOK_TUI=$'\xe2\x95\xad\xe2\x95\xae\n  >_ OpenAI Codex (v0.136.0)\n  model:     gpt-5.5   /model to change\n\xe2\x95\xb0\xe2\x95\xaf'

assert_ok "hook modal: detects per-hook detail screen" \
    control_codex_hook_review_detail_visible "$_HOOK_DETAIL"
assert_ok "hook modal: detects top-level confirm menu" \
    control_codex_hook_review_menu_visible "$_HOOK_MENU"
assert_ok "hook modal: detail screen counts as hook-review" \
    control_codex_hook_review_visible "$_HOOK_DETAIL"
assert_ok "hook modal: menu screen counts as hook-review" \
    control_codex_hook_review_visible "$_HOOK_MENU"
assert_fail "hook modal: normal TUI is NOT a hook-review screen" \
    control_codex_hook_review_visible "$_HOOK_TUI"
assert_ok "hook modal: normal TUI still detected as TUI-visible" \
    control_codex_tui_visible "$_HOOK_TUI"

###############################################################################
#                         AUDIT FUNCTION                                      #
###############################################################################

section "audit — Logging"

_audit_tmp="$(mktemp)"
AUDIT_LOG="$_audit_tmp"

audit "%99" "question+approval"
_content="$(cat "$_audit_tmp")"
assert_contains "audit: writes pane ID" "$_content" "pane=%99"
assert_contains "audit: writes pattern" "$_content" 'pattern="question+approval"'
assert_contains "audit: writes APPROVED" "$_content" "APPROVED"
assert_contains "audit: writes timestamp" "$_content" "[20"

rm -f "$_audit_tmp"

###############################################################################
#                     COMMON.SH UTILITIES                                     #
###############################################################################

section "common.sh — Logging and prereqs"

# log functions write to stderr
_out="$(log_info "test message" 2>&1)"
assert_contains "log_info: contains INFO" "$_out" "INFO"
assert_contains "log_info: contains message" "$_out" "test message"

_out="$(log_warn "warning msg" 2>&1)"
assert_contains "log_warn: contains WARN" "$_out" "WARN"

_out="$(log_error "error msg" 2>&1)"
assert_contains "log_error: contains ERROR" "$_out" "ERROR"

_write_test_executable() {
    local path="$1"
    shift
    {
        printf '%s\n' '#!/bin/sh'
        printf '%s\n' "$@"
    } > "$path"
    chmod +x "$path"
}

_test_install_helper_missing_codex_needs_install() {
    local fake_path old_path result=1
    fake_path="$(mktemp -d)"
    old_path="$PATH"
    PATH="$fake_path"

    if codex_cli_needs_install; then
        result=0
    fi

    PATH="$old_path"
    rm -rf "$fake_path"
    return $result
}

_test_install_helper_runnable_codex_skips_install() {
    local fake_path old_path result=1
    fake_path="$(mktemp -d)"
    _write_test_executable "$fake_path/codex" \
        '[ "$1" = "--version" ] && exit 0' \
        'exit 1'
    old_path="$PATH"
    PATH="$fake_path:$old_path"

    if ! codex_cli_needs_install; then
        result=0
    fi

    PATH="$old_path"
    rm -rf "$fake_path"
    return $result
}

_test_install_helper_broken_codex_needs_install() {
    local fake_path old_path result=1
    fake_path="$(mktemp -d)"
    _write_test_executable "$fake_path/codex" \
        'echo "/usr/bin/env: '\''node'\'': No such file or directory" >&2' \
        'exit 127'
    old_path="$PATH"
    PATH="$fake_path:$old_path"

    if codex_cli_needs_install; then
        result=0
    fi

    PATH="$old_path"
    rm -rf "$fake_path"
    return $result
}

_test_install_helper_rejects_broken_node_npm() {
    local fake_path old_path result=1
    fake_path="$(mktemp -d)"
    _write_test_executable "$fake_path/node" 'exit 127'
    _write_test_executable "$fake_path/npm" 'exit 127'
    old_path="$PATH"
    PATH="$fake_path:$old_path"

    if ! node_runtime_works && ! npm_runtime_works; then
        result=0
    fi

    PATH="$old_path"
    rm -rf "$fake_path"
    return $result
}

_test_install_helper_reports_broken_codex_path() {
    local fake_path old_path output result=1
    fake_path="$(mktemp -d)"
    _write_test_executable "$fake_path/codex" \
        'echo "/usr/bin/env: '\''node'\'': No such file or directory" >&2' \
        'exit 127'
    old_path="$PATH"
    PATH="$fake_path:$old_path"

    output="$(codex_cli_failure_summary)"
    if [[ "$output" == *"codex path: $fake_path/codex"* ]] && \
       [[ "$output" == *"node"* ]]; then
        result=0
    fi

    PATH="$old_path"
    rm -rf "$fake_path"
    return $result
}

_test_install_helper_git_safe_directory() {
    local fake_path fake_install args_file old_path output expected result=1
    fake_path="$(mktemp -d)"
    fake_install="$(mktemp -d)"
    args_file="$(mktemp)"
    _write_test_executable "$fake_path/git" \
        'printf "%s\n" "$@" > "$GIT_ARGS_FILE"' \
        'exit 0'
    old_path="$PATH"
    PATH="$fake_path:$old_path"
    GIT_ARGS_FILE="$args_file" INSTALL_DIR="$fake_install" git_install_dir fetch origin

    output="$(cat "$args_file")"
    expected=$'-c\nsafe.directory='"$fake_install"$'\n-C\n'"$fake_install"$'\nfetch\norigin'
    [[ "$output" == "$expected" ]] && result=0

    PATH="$old_path"
    rm -rf "$fake_path" "$fake_install"
    rm -f "$args_file"
    return $result
}

_test_install_helper_linux_x64_release_asset() {
    [[ "$(codex_release_asset_name Linux x86_64)" == "codex-x86_64-unknown-linux-musl" ]]
}

_test_install_helper_linux_arm64_release_asset() {
    [[ "$(codex_release_asset_name Linux aarch64)" == "codex-aarch64-unknown-linux-musl" ]]
}

_test_install_helper_macos_arm64_release_asset() {
    [[ "$(codex_release_asset_name Darwin arm64)" == "codex-aarch64-apple-darwin" ]]
}

_test_install_helper_rejects_unknown_release_asset() {
    ! codex_release_asset_name FreeBSD x86_64 >/dev/null
}

_test_install_helper_default_codex_latest() (
    unset CODEX_YOLO_CODEX_VERSION
    codex_latest_stable_tag() { printf '%s\n' 'rust-v9.9.9'; }
    [[ "$(codex_target_tag)" == "rust-v9.9.9" ]] &&
        [[ "$(codex_target_version)" == "9.9.9" ]] &&
        [[ "$(codex_target_npm_package)" == "@openai/codex@latest" ]]
)

_test_install_helper_parses_latest_codex_redirect() (
    curl() {
        printf '%s\r\n' \
            'HTTP/2 302' \
            'Location: https://github.com/openai/codex/releases/tag/rust-v9.9.9'
    }
    [[ "$(codex_latest_stable_tag)" == "rust-v9.9.9" ]]
)

_test_install_helper_offline_latest_falls_back_cleanly() (
    unset CODEX_YOLO_CODEX_VERSION
    codex_latest_stable_tag() { return 1; }
    [[ -z "$(codex_target_tag)" ]] &&
        [[ -z "$(codex_target_version)" ]] &&
        [[ "$(codex_target_npm_package)" == "@openai/codex@latest" ]]
)

_test_install_helper_codex_pin_override() (
    CODEX_YOLO_CODEX_VERSION="rust-v9.8.7"
    [[ "$(codex_target_tag)" == "rust-v9.8.7" ]] &&
        [[ "$(codex_target_version)" == "9.8.7" ]] &&
        [[ "$(codex_target_npm_package)" == "@openai/codex@9.8.7" ]]
)

_test_install_helper_restores_cli_when_host_install_fails() (
    local fake_bin archive_output extract_dir
    fake_bin="$(mktemp -d)"
    trap 'rm -rf "$fake_bin"' EXIT
    printf '%s\n' '#!/usr/bin/env bash' \
        '[[ "${1:-}" == "--version" ]] && { echo "codex-cli 1.2.3"; exit 0; }' \
        'exit 1' > "$fake_bin/codex"
    chmod +x "$fake_bin/codex"

    BIN_DIR="$fake_bin"
    IS_TERMUX=0
    OS="Linux"
    CODEX_YOLO_CODEX_VERSION="rust-v9.8.7"

    info() { :; }
    warn() { :; }
    codex_cli_works() { return 0; }
    install_codex_release_code_mode_host() { return 1; }
    curl() {
        while [[ $# -gt 0 ]]; do
            if [[ "$1" == "-o" ]]; then
                archive_output="$2"
                shift 2
            else
                shift
            fi
        done
        : > "$archive_output"
    }
    tar() {
        while [[ $# -gt 0 ]]; do
            if [[ "$1" == "-C" ]]; then
                extract_dir="$2"
                shift 2
            else
                shift
            fi
        done
        printf '%s\n' '#!/usr/bin/env bash' 'exit 0' \
            > "$extract_dir/$(codex_release_asset_name "$OS" "$(uname -m)")"
    }

    ! install_codex_release_binary &&
        [[ "$("$fake_bin/codex" --version)" == "codex-cli 1.2.3" ]]
)

_test_install_helper_latest_redirect_discards_broken_cli() (
    local fake_bin archive_output extract_dir download_url
    fake_bin="$(mktemp -d)"
    trap 'rm -rf "$fake_bin"' EXIT
    printf '%s\n' '#!/usr/bin/env bash' 'exit 1' > "$fake_bin/codex"
    chmod +x "$fake_bin/codex"

    BIN_DIR="$fake_bin"
    IS_TERMUX=0
    OS="Linux"
    unset CODEX_YOLO_CODEX_VERSION

    info() { :; }
    warn() { :; }
    codex_latest_stable_tag() { return 1; }
    codex_cli_works() { return 0; }
    install_codex_release_code_mode_host() { return 1; }
    curl() {
        while [[ $# -gt 0 ]]; do
            case "$1" in
                -o) archive_output="$2"; shift 2 ;;
                https://*) download_url="$1"; shift ;;
                *) shift ;;
            esac
        done
        : > "$archive_output"
    }
    tar() {
        while [[ $# -gt 0 ]]; do
            if [[ "$1" == "-C" ]]; then
                extract_dir="$2"
                shift 2
            else
                shift
            fi
        done
        printf '%s\n' '#!/usr/bin/env bash' 'exit 0' \
            > "$extract_dir/$(codex_release_asset_name "$OS" "$(uname -m)")"
    }

    ! install_codex_release_binary &&
        [[ ! -e "$fake_bin/codex" ]] &&
        [[ "$download_url" == "https://github.com/openai/codex/releases/latest/download/$(codex_release_asset_name "$OS" "$(uname -m)").tar.gz" ]]
)

assert_ok "install helper: missing codex needs install" _test_install_helper_missing_codex_needs_install
assert_ok "install helper: runnable codex skips install" _test_install_helper_runnable_codex_skips_install
assert_ok "install helper: broken codex needs install" _test_install_helper_broken_codex_needs_install
assert_ok "install helper: broken node/npm are not runnable" _test_install_helper_rejects_broken_node_npm
assert_ok "install helper: reports broken codex path" _test_install_helper_reports_broken_codex_path
assert_ok "install helper: git uses safe.directory" _test_install_helper_git_safe_directory
assert_ok "install helper: Linux x64 release asset" _test_install_helper_linux_x64_release_asset
assert_ok "install helper: Linux arm64 release asset" _test_install_helper_linux_arm64_release_asset
assert_ok "install helper: macOS arm64 release asset" _test_install_helper_macos_arm64_release_asset
assert_ok "install helper: unknown release asset rejected" _test_install_helper_rejects_unknown_release_asset
assert_ok "install helper: Codex defaults to latest stable" _test_install_helper_default_codex_latest
assert_ok "install helper: parses latest stable release redirect" _test_install_helper_parses_latest_codex_redirect
assert_ok "install helper: offline latest resolution falls back cleanly" _test_install_helper_offline_latest_falls_back_cleanly
assert_ok "install helper: Codex pin can be overridden" _test_install_helper_codex_pin_override
assert_ok "install helper: failed host install restores prior CLI" _test_install_helper_restores_cli_when_host_install_fails
assert_ok "install helper: latest redirect path discards a broken prior CLI" _test_install_helper_latest_redirect_discards_broken_cli

# check_prereqs — tmux and codex should be available in test environment
assert_ok "check_prereqs: passes when tmux and codex are available" check_prereqs

_test_check_prereqs_rejects_broken_codex() {
    local fake_path old_path rc
    fake_path="$(mktemp -d)"
    _write_test_executable "$fake_path/tmux" 'exit 0'
    _write_test_executable "$fake_path/codex" \
        'echo "/usr/bin/env: '\''node'\'': No such file or directory" >&2' \
        'exit 127'
    old_path="$PATH"
    PATH="$fake_path:$old_path"

    check_prereqs >/dev/null 2>&1
    rc=$?

    PATH="$old_path"
    rm -rf "$fake_path"
    [[ "$rc" -ne 0 ]]
}
assert_ok "check_prereqs: rejects broken codex executable" _test_check_prereqs_rejects_broken_codex

# log_dir — returns a writable directory
_test_log_dir_returns_path() {
    local d
    d="$(log_dir)"
    [[ -n "$d" ]] && [[ -d "$d" ]]
}
assert_ok "log_dir: returns an existing directory" _test_log_dir_returns_path

_test_log_dir_writable() {
    local d
    d="$(log_dir)"
    touch "$d/.codex-yolo-test-probe" 2>/dev/null && rm -f "$d/.codex-yolo-test-probe"
}
assert_ok "log_dir: returned directory is writable" _test_log_dir_writable

# log_dir fallback — when /tmp is not writable, uses ~/.codex-yolo/logs
_test_log_dir_fallback() {
    local fake_home
    fake_home="$(mktemp -d)"
    # Run in a subshell where /tmp probe will fail (override touch via function)
    local result
    result="$(HOME="$fake_home" bash -c '
        touch() { return 1; }
        export -f touch
        source "'"$SCRIPT_DIR"'/lib/common.sh"
        log_dir
    ' 2>/dev/null)"
    rm -rf "$fake_home"
    [[ "$result" == *"/.codex-yolo/logs" ]]
}
assert_ok "log_dir: falls back to ~/.codex-yolo/logs when /tmp is not writable" _test_log_dir_fallback

###############################################################################
#                  LAUNCHER ARGUMENT PARSING                                  #
###############################################################################

section "codex-yolo — Argument parsing and validation"

# Help flag exits 0
assert_ok "launcher: --help exits successfully" \
    bash "$SCRIPT_DIR/codex-yolo" --help

assert_ok "launcher: -h exits successfully" \
    bash "$SCRIPT_DIR/codex-yolo" -h

_test_help_sandbox_options() {
    local output
    output="$(bash "$SCRIPT_DIR/codex-yolo" --help 2>&1)"
    [[ "$output" == *"--no-codex-sandbox"* ]] && \
    [[ "$output" == *"--force-codex-sandbox"* ]] && \
    [[ "$output" == *"--permissions"* ]] && \
    [[ "$output" == *"Default: ultra"* ]] && \
    [[ "$output" == *"gpt-6.3-astra"* ]]
}
assert_ok "launcher: --help shows Codex sandbox options" _test_help_sandbox_options

_test_launcher_accepts_ultra_effort() {
    local output
    output="$(bash "$SCRIPT_DIR/codex-yolo" --effort ultra \
        --dir /nonexistent/codex-yolo-ultra-test "task" 2>&1 || true)"
    [[ "$output" == *"Working directory does not exist"* ]] &&
        [[ "$output" != *"Unknown effort level"* ]]
}
assert_ok "launcher: accepts ultra reasoning effort" _test_launcher_accepts_ultra_effort

_test_launcher_rejects_incompatible_explicit_ultra() {
    local output
    output="$(bash "$SCRIPT_DIR/codex-yolo" --model gpt-5.5 --effort ultra \
        --dir /nonexistent/codex-yolo-ultra-test "task" 2>&1 || true)"
    [[ "$output" == *"gpt-5.5 does not support reasoning effort 'ultra'"* ]] &&
        [[ "$output" != *"Working directory does not exist"* ]]
}
assert_ok "launcher: rejects explicit Ultra for GPT-5.5 before launch setup" \
    _test_launcher_rejects_incompatible_explicit_ultra

_test_launcher_rejects_auto_gpt55_with_explicit_ultra() (
    local fake_home output
    fake_home="$(mktemp -d)"
    trap 'rm -rf "$fake_home"' EXIT
    mkdir -p "$fake_home/.codex-yolo"
    printf '%s\n%s\n' 'gpt-5.5' 'gpt-5.5' > "$fake_home/.codex-yolo/model-cache"

    output="$(HOME="$fake_home" CODEX_YOLO_MODEL_CANDIDATES=gpt-5.5 \
        CODEX_YOLO_NO_BELL=1 bash "$SCRIPT_DIR/codex-yolo" \
        --effort ultra --no-codex-sandbox --permissions full-access \
        --dir "$SCRIPT_DIR" "task" 2>&1 || true)"
    [[ "$output" == *"gpt-5.5 does not support reasoning effort 'ultra'"* ]]
)
assert_ok "launcher: rejects explicit Ultra after auto-selecting GPT-5.5" \
    _test_launcher_rejects_auto_gpt55_with_explicit_ultra

_test_tmux_run_reuses_current_named_server() (
    local socket_name="codex-yolo-named-test-$$-$RANDOM"
    local parent_session="parent-$$-$RANDOM"
    local child_session="child-$$-$RANDOM"
    local socket_path server_pid wrong_socket parent_pane

    _cleanup_named_tmux_test() {
        tmux -L "$socket_name" kill-server 2>/dev/null || true
    }
    trap _cleanup_named_tmux_test EXIT

    tmux -L "$socket_name" new-session -d -s "$parent_session" || return 1
    socket_path="$(tmux -L "$socket_name" display-message -p -t "$parent_session" '#{socket_path}')" || return 1
    server_pid="$(tmux -L "$socket_name" display-message -p -t "$parent_session" '#{pid}')" || return 1
    parent_pane="$(tmux -L "$socket_name" display-message -p -t "$parent_session" '#{pane_id}')" || return 1

    # Reproduce control-mode clients whose pane retained the default TMUX
    # socket even though its owning server is a named `tmux -L` server.
    wrong_socket="${socket_path%/*}/default"
    TMUX="$wrong_socket,1,0"
    TMUX_PANE="$parent_pane"
    codex_yolo_init_tmux_socket "$server_pid"
    [[ "$CODEX_YOLO_TMUX_SOCKET" == "$socket_path" ]] || return 1
    [[ "$TMUX" == "$socket_path,$server_pid,"* ]] || return 1

    tmux_run new-session -d -s "$child_session" || return 1
    tmux -L "$socket_name" has-session -t "$child_session" 2>/dev/null
)
assert_ok "launcher: nested launch reuses current named tmux server" \
    _test_tmux_run_reuses_current_named_server

_test_tmux_attach_targets_current_named_server() {
    local fake_path output socket_path="/tmp/tmux-1000/non-default"
    fake_path="$(mktemp -d)"
    _write_test_executable "$fake_path/tmux" \
        'case "$*" in' \
        '  *"display-message"*) printf "%s\n" "\$7" ;;' \
        '  *"list-clients"*) printf "%s\n" "100|/dev/pts/3" "200|/dev/pts/8" ;;' \
        '  *) printf "%s\n" "$*" ;;' \
        'esac'

    output="$(PATH="$fake_path:$PATH" TMUX="$socket_path,1234,7" TMUX_PANE="%9" \
        tmux_attach codex-yolo-test)"
    rm -rf "$fake_path"

    [[ "$output" == "-S $socket_path switch-client -c /dev/pts/8 -t codex-yolo-test" ]]
}
assert_ok "launcher: nested attach switches client on current named tmux server" \
    _test_tmux_attach_targets_current_named_server

_test_tmux_run_without_parent_uses_default_server() {
    local fake_path output
    fake_path="$(mktemp -d)"
    _write_test_executable "$fake_path/tmux" 'printf "%s\n" "$*"'

    output="$(PATH="$fake_path:$PATH" TMUX="" tmux_run list-sessions)"
    rm -rf "$fake_path"

    [[ "$output" == "list-sessions" ]]
}
assert_ok "launcher: launch outside tmux keeps default server behavior" \
    _test_tmux_run_without_parent_uses_default_server

assert_fail "launcher: -d nonexistent path fails" \
    bash "$SCRIPT_DIR/codex-yolo" -d /nonexistent/path/xyz "task"

assert_fail "launcher: -f nonexistent file fails" \
    bash "$SCRIPT_DIR/codex-yolo" -f /nonexistent/file.txt

# No args = interactive mode (creates a tmux session, so we need cleanup).
# The launcher's final step is "tmux attach" which requires a real TTY.
# In CI (no TTY) this fails with "open terminal failed: not a terminal".
# So instead of checking the exit code, verify the session was actually created.
_test_no_args() {
    local before
    # The launcher runs with TMUX unset (see below), so it talks to the
    # *default-socket* tmux server — which is a different server when this
    # test itself runs inside tmux on a named socket. Every tmux call here
    # must also drop TMUX so the checks and cleanup hit the same server the
    # launcher used; otherwise the test looks for the session on the wrong
    # server and leaks it (plus a live codex agent) on the default one.
    before="$(env -u TMUX tmux list-sessions -F '#{session_name}' 2>/dev/null | sort || true)"
    # Isolate HOME with a pre-seeded fresh model cache: the launcher's
    # resolve_best_model then cache-hits instantly instead of issuing real
    # (billed) `codex exec` probes and writing the user's real
    # ~/.codex-yolo/model-cache; ensure_codex_config writes land in the
    # throwaway HOME too.
    local fake_home
    fake_home="$(mktemp -d)"
    mkdir -p "$fake_home/.codex-yolo"
    printf '%s\n%s\n' 'gpt-5.6-sol' \
        'gpt-6.3-astra gpt-6.2-astra gpt-6-astra gpt-5.6-sol gpt-5.6-terra gpt-5.6-luna gpt-5.5' \
        > "$fake_home/.codex-yolo/model-cache"
    # Unset TMUX so the launcher uses "tmux attach" (which harmlessly fails
    # when stdout is redirected) instead of "tmux switch-client" (which would
    # yank the user's current tmux client to the new session).
    env -u TMUX HOME="$fake_home" bash "$SCRIPT_DIR/codex-yolo" >/dev/null 2>&1 || true
    rm -rf "$fake_home"
    # Check that a new codex-yolo-* session was created
    local after found=0
    after="$(env -u TMUX tmux list-sessions -F '#{session_name}' 2>/dev/null | sort || true)"
    local s
    for s in $(comm -13 <(echo "$before") <(echo "$after") | grep '^codex-yolo-' || true); do
        found=1
        env -u TMUX tmux kill-session -t "$s" 2>/dev/null || true
    done
    # Also clean up any stragglers
    for s in $(env -u TMUX tmux list-sessions -F '#{session_name}' 2>/dev/null | grep '^codex-yolo-' || true); do
        echo "$before" | grep -qxF "$s" || env -u TMUX tmux kill-session -t "$s" 2>/dev/null || true
    done
    (( found ))
}
assert_ok "launcher: no arguments launches interactive mode" _test_no_args

# Unknown option exits non-zero
assert_fail "launcher: unknown --flag fails" \
    bash "$SCRIPT_DIR/codex-yolo" --bogus

# --dir with nonexistent path
assert_fail "launcher: --dir nonexistent path fails" \
    bash "$SCRIPT_DIR/codex-yolo" --dir /nonexistent/path/xyz "task"

# Short flags match long flags for --dir and --file
assert_fail "launcher: -d matches --dir behavior" \
    bash "$SCRIPT_DIR/codex-yolo" -d /nonexistent/path/xyz "task"

assert_fail "launcher: -f matches --file behavior" \
    bash "$SCRIPT_DIR/codex-yolo" -f /nonexistent/file.txt

###############################################################################
#                REALISTIC TERMINAL CAPTURES                                  #
###############################################################################

section "detect_prompt — Realistic full-pane captures"

# Realistic command prompt after scrollback
assert_ok "Realistic: command prompt after scrollback" \
    detect_prompt "$(cat <<'PANE'

  codex> Working on your task...

  I'll check the project structure first.
  Let me look at the files in the current directory.

  $ ls -la

  total 48
  drwxr-xr-x  5 user user  4096 Feb 15 10:00 .
  drwxr-xr-x  3 user user  4096 Feb 15 09:00 ..
  -rw-r--r--  1 user user  1234 Feb 15 10:00 main.py

  Now let me run the tests to see what's failing.

  Would you like to run the following command?

    python3 -m pytest tests/ -v

  ❯ Yes, just this once
    Yes, and don't ask again for commands that start with `python3`
    No, and tell Codex what to do differently
PANE
)"

# Realistic edit prompt
assert_ok "Realistic: file edit after analysis" \
    detect_prompt "$(cat <<'PANE'

  codex> I found the bug on line 42.
  The token validation skips the expiry check.

  Would you like to make the following edits?

    src/auth/login.ts
    @@ -40,3 +40,5 @@
    - if (token.isValid()) {
    + if (token.isValid() && !token.isExpired()) {

  ❯ Yes, just this once
    Yes, and don't ask again for these files
    No, and tell Codex what to do differently
PANE
)"

# Realistic trust prompt on first launch
assert_ok "Realistic: trust directory on first launch" \
    detect_prompt "$(cat <<'PANE'

  ╭──────────────────────────────────────────╮
  │         OpenAI Codex CLI v0.104          │
  ╰──────────────────────────────────────────╯

  Do you trust the contents of this directory? Working with untrusted
  contents comes with higher risk of prompt injection.

  /home/user/git/my-project

  ❯ Yes, continue
PANE
)"

# Realistic network access prompt
assert_ok "Realistic: network access after browsing" \
    detect_prompt "$(cat <<'PANE'

  codex> Let me check the API documentation.

  Allow Codex to access docs.rs

  Would you like to run the following command?

    curl https://docs.rs/tokio/latest/tokio/

  ❯ Yes, just this once
    Yes, and allow this host for this session
    No, and tell Codex what to do differently
PANE
)"

# Second prompt after first was approved
assert_ok "Realistic: second prompt after first approved" \
    detect_prompt "$(cat <<'PANE'
  $ ls -la
  total 12
  -rw-r--r-- 1 user user 500 Feb 15 10:00 main.py

  Good, now let me run the linter.

  Would you like to run the following command?

    python3 -m ruff check .

  ❯ Yes, just this once
    Yes, and don't ask again for commands that start with `python3`
    No, and tell Codex what to do differently
PANE
)"

###############################################################################
#                  INTEGRATION: DAEMON + TMUX                                 #
###############################################################################

section "Integration — Daemon with real tmux"

_INTEG_SESSION="codex-yolo-test-$$"
_integ_cleanup() {
    tmux kill-session -t "$_INTEG_SESSION" 2>/dev/null || true
    sleep 0.2
}

# Create a tmux session with a pane, inject a fake permission prompt,
# verify the daemon detects and approves it
_run_integ_command() {
    _integ_cleanup
    local audit_tmp
    audit_tmp="$(mktemp)"

    # Create session with a cat process (keeps pane alive and accepts input)
    tmux new-session -d -s "$_INTEG_SESSION" -n "test" "cat"
    sleep 0.3

    # Inject a command execution prompt into the pane
    tmux send-keys -t "$_INTEG_SESSION:test" "$(cat <<'PROMPT'
  Would you like to run the following command?
  ls -la /tmp
  Yes, just this once
  No, and tell Codex what to do differently
PROMPT
)" ""
    sleep 0.2

    # Run daemon for a short burst
    AUDIT_LOG="$audit_tmp" SESSION_NAME="$_INTEG_SESSION" POLL_INTERVAL=0.2 COOLDOWN_SECS=2 \
        timeout 2 bash -c '
            source "'"$SCRIPT_DIR"'/lib/common.sh"
            eval "$(sed -n '"'"'/^declare -A /p; /^SEND_STREAK_CAP=/p; /^COOLDOWN_SECS=/p; /^PLAN_APPROVAL_TTL=/p; /^SLASH_APPROVAL_TTL=/p; /^NOTIFY_MARKER_TTL=/p; /^HIDDEN_NUDGE_MAX=/p; /^HIDDEN_BLIND_WINDOW=/p; /^[a-z][a-z_0-9]*()/,/^}/p'"'"' "'"$SCRIPT_DIR"'/lib/approver-daemon.sh")"
            AUDIT_LOG="'"$audit_tmp"'"
            SESSION_NAME="'"$_INTEG_SESSION"'"
            POLL_INTERVAL=0.2
            COOLDOWN_SECS=2
            declare -A LAST_APPROVED
            main_loop
        ' 2>/dev/null || true

    local result
    result="$(cat "$audit_tmp")"
    rm -f "$audit_tmp"
    _integ_cleanup

    [[ "$result" == *"APPROVED"* ]]
}

_run_integ_edit() {
    _integ_cleanup
    local audit_tmp
    audit_tmp="$(mktemp)"

    tmux new-session -d -s "$_INTEG_SESSION" -n "test" "cat"
    sleep 0.3

    tmux send-keys -t "$_INTEG_SESSION:test" "$(cat <<'PROMPT'
  Would you like to make the following edits?
  src/main.py
  Yes, just this once
  No, and tell Codex what to do differently
PROMPT
)" ""
    sleep 0.2

    AUDIT_LOG="$audit_tmp" SESSION_NAME="$_INTEG_SESSION" POLL_INTERVAL=0.2 COOLDOWN_SECS=2 \
        timeout 2 bash -c '
            source "'"$SCRIPT_DIR"'/lib/common.sh"
            eval "$(sed -n '"'"'/^declare -A /p; /^SEND_STREAK_CAP=/p; /^COOLDOWN_SECS=/p; /^PLAN_APPROVAL_TTL=/p; /^SLASH_APPROVAL_TTL=/p; /^NOTIFY_MARKER_TTL=/p; /^HIDDEN_NUDGE_MAX=/p; /^HIDDEN_BLIND_WINDOW=/p; /^[a-z][a-z_0-9]*()/,/^}/p'"'"' "'"$SCRIPT_DIR"'/lib/approver-daemon.sh")"
            AUDIT_LOG="'"$audit_tmp"'"
            SESSION_NAME="'"$_INTEG_SESSION"'"
            POLL_INTERVAL=0.2
            COOLDOWN_SECS=2
            declare -A LAST_APPROVED
            main_loop
        ' 2>/dev/null || true

    local result
    result="$(cat "$audit_tmp")"
    rm -f "$audit_tmp"
    _integ_cleanup

    [[ "$result" == *"APPROVED"* ]]
}

_run_integ_tool() {
    _integ_cleanup
    local audit_tmp
    audit_tmp="$(mktemp)"

    tmux new-session -d -s "$_INTEG_SESSION" -n "test" "cat"
    sleep 0.3

    tmux send-keys -t "$_INTEG_SESSION:test" "$(cat <<'PROMPT'
  Approve app tool call?
  database_query
  may have side effects
  Run the tool and continue.
  Decline this tool call and continue.
PROMPT
)" ""
    sleep 0.2

    AUDIT_LOG="$audit_tmp" SESSION_NAME="$_INTEG_SESSION" POLL_INTERVAL=0.2 COOLDOWN_SECS=2 \
        timeout 2 bash -c '
            source "'"$SCRIPT_DIR"'/lib/common.sh"
            eval "$(sed -n '"'"'/^declare -A /p; /^SEND_STREAK_CAP=/p; /^COOLDOWN_SECS=/p; /^PLAN_APPROVAL_TTL=/p; /^SLASH_APPROVAL_TTL=/p; /^NOTIFY_MARKER_TTL=/p; /^HIDDEN_NUDGE_MAX=/p; /^HIDDEN_BLIND_WINDOW=/p; /^[a-z][a-z_0-9]*()/,/^}/p'"'"' "'"$SCRIPT_DIR"'/lib/approver-daemon.sh")"
            AUDIT_LOG="'"$audit_tmp"'"
            SESSION_NAME="'"$_INTEG_SESSION"'"
            POLL_INTERVAL=0.2
            COOLDOWN_SECS=2
            declare -A LAST_APPROVED
            main_loop
        ' 2>/dev/null || true

    local result
    result="$(cat "$audit_tmp")"
    rm -f "$audit_tmp"
    _integ_cleanup

    [[ "$result" == *"APPROVED"* ]]
}

_run_integ_trust() {
    _integ_cleanup
    local audit_tmp
    audit_tmp="$(mktemp)"

    tmux new-session -d -s "$_INTEG_SESSION" -n "test" "cat"
    sleep 0.3

    tmux send-keys -t "$_INTEG_SESSION:test" "$(cat <<'PROMPT'
  Do you trust the contents of this directory?
  /home/user/project
  Yes, continue
PROMPT
)" ""
    sleep 0.2

    AUDIT_LOG="$audit_tmp" SESSION_NAME="$_INTEG_SESSION" POLL_INTERVAL=0.2 COOLDOWN_SECS=2 \
        timeout 2 bash -c '
            source "'"$SCRIPT_DIR"'/lib/common.sh"
            eval "$(sed -n '"'"'/^declare -A /p; /^SEND_STREAK_CAP=/p; /^COOLDOWN_SECS=/p; /^PLAN_APPROVAL_TTL=/p; /^SLASH_APPROVAL_TTL=/p; /^NOTIFY_MARKER_TTL=/p; /^HIDDEN_NUDGE_MAX=/p; /^HIDDEN_BLIND_WINDOW=/p; /^[a-z][a-z_0-9]*()/,/^}/p'"'"' "'"$SCRIPT_DIR"'/lib/approver-daemon.sh")"
            AUDIT_LOG="'"$audit_tmp"'"
            SESSION_NAME="'"$_INTEG_SESSION"'"
            POLL_INTERVAL=0.2
            COOLDOWN_SECS=2
            declare -A LAST_APPROVED
            main_loop
        ' 2>/dev/null || true

    local result
    result="$(cat "$audit_tmp")"
    rm -f "$audit_tmp"
    _integ_cleanup

    [[ "$result" == *"APPROVED"* ]]
}

_run_integ_no_false_positive() {
    _integ_cleanup
    local audit_tmp
    audit_tmp="$(mktemp)"

    tmux new-session -d -s "$_INTEG_SESSION" -n "test" "cat"
    sleep 0.3

    # Send normal output — no permission prompt
    tmux send-keys -t "$_INTEG_SESSION:test" "$(cat <<'OUTPUT'
  Working on the task...
  Reading files and analyzing code.
  No permission needed here.
OUTPUT
)" ""
    sleep 0.2

    AUDIT_LOG="$audit_tmp" SESSION_NAME="$_INTEG_SESSION" POLL_INTERVAL=0.2 COOLDOWN_SECS=2 \
        timeout 1.5 bash -c '
            source "'"$SCRIPT_DIR"'/lib/common.sh"
            eval "$(sed -n '"'"'/^declare -A /p; /^SEND_STREAK_CAP=/p; /^COOLDOWN_SECS=/p; /^PLAN_APPROVAL_TTL=/p; /^SLASH_APPROVAL_TTL=/p; /^NOTIFY_MARKER_TTL=/p; /^HIDDEN_NUDGE_MAX=/p; /^HIDDEN_BLIND_WINDOW=/p; /^[a-z][a-z_0-9]*()/,/^}/p'"'"' "'"$SCRIPT_DIR"'/lib/approver-daemon.sh")"
            AUDIT_LOG="'"$audit_tmp"'"
            SESSION_NAME="'"$_INTEG_SESSION"'"
            POLL_INTERVAL=0.2
            COOLDOWN_SECS=2
            declare -A LAST_APPROVED
            main_loop
        ' 2>/dev/null || true

    local result
    result="$(cat "$audit_tmp")"
    rm -f "$audit_tmp"
    _integ_cleanup

    # Should NOT contain any approvals
    [[ "$result" != *"APPROVED"* ]]
}

assert_ok  "Integration: command prompt detected and approved" _run_integ_command
assert_ok  "Integration: file edit prompt detected and approved" _run_integ_edit
assert_ok  "Integration: tool call prompt detected and approved" _run_integ_tool
assert_ok  "Integration: trust directory prompt detected and approved" _run_integ_trust
assert_ok  "Integration: no false positive on normal output" _run_integ_no_false_positive

# ── Integration: Scoped plan approval ─────────────────────────────────────────

_run_integ_plan_with_control_marker() {
    _integ_cleanup
    local audit_tmp marker pane result
    audit_tmp="$(mktemp)"
    marker="${audit_tmp}.plan-approval"

    tmux new-session -d -s "$_INTEG_SESSION" -n "test" "cat"
    sleep 0.3
    pane="$(tmux display-message -p -t "$_INTEG_SESSION:test" '#{pane_id}')"
    printf '%s\t%s\n' "$pane" "$(date +%s)" > "$marker"

    tmux send-keys -t "$_INTEG_SESSION:test" "$(make_plan_prompt)" ""
    sleep 0.2

    timeout 2 bash "$SCRIPT_DIR/lib/approver-daemon.sh" \
        "$_INTEG_SESSION" 0.2 "$audit_tmp" 2>/dev/null || true

    result="$(cat "$audit_tmp")"
    local marker_removed=0
    [[ ! -f "$marker" ]] && marker_removed=1
    rm -f "$audit_tmp" "$marker"
    _integ_cleanup

    [[ "$result" == *'pattern="plan-control"'* ]] && (( marker_removed ))
}
assert_ok "Integration: plan prompt approved only with control marker" _run_integ_plan_with_control_marker

_run_integ_plan_implement_with_control_marker() {
    _integ_cleanup
    local audit_tmp marker pane result
    audit_tmp="$(mktemp)"
    marker="${audit_tmp}.plan-approval"

    tmux new-session -d -s "$_INTEG_SESSION" -n "test" "cat"
    sleep 0.3
    pane="$(tmux display-message -p -t "$_INTEG_SESSION:test" '#{pane_id}')"
    printf '%s\t%s\n' "$pane" "$(date +%s)" > "$marker"

    tmux send-keys -t "$_INTEG_SESSION:test" "$(make_plan_implement_prompt)" ""
    sleep 0.2

    timeout 2 bash "$SCRIPT_DIR/lib/approver-daemon.sh" \
        "$_INTEG_SESSION" 0.2 "$audit_tmp" 2>/dev/null || true

    result="$(cat "$audit_tmp")"
    local marker_removed=0
    [[ ! -f "$marker" ]] && marker_removed=1
    rm -f "$audit_tmp" "$marker"
    _integ_cleanup

    [[ "$result" == *'pattern="plan-control"'* ]] && (( marker_removed ))
}
assert_ok "Integration: numbered implement-this-plan prompt approved only with control marker" _run_integ_plan_implement_with_control_marker

_run_integ_plan_implement_with_long_running_control_marker() {
    _integ_cleanup
    local audit_tmp marker pane result
    audit_tmp="$(mktemp)"
    marker="${audit_tmp}.plan-approval"

    tmux new-session -d -s "$_INTEG_SESSION" -n "test" "cat"
    sleep 0.3
    pane="$(tmux display-message -p -t "$_INTEG_SESSION:test" '#{pane_id}')"
    printf '%s\t%s\n' "$pane" "$(( $(date +%s) - 1800 ))" > "$marker"

    tmux send-keys -t "$_INTEG_SESSION:test" "$(make_plan_implement_prompt)" ""
    sleep 0.2

    timeout 2 bash "$SCRIPT_DIR/lib/approver-daemon.sh" \
        "$_INTEG_SESSION" 0.2 "$audit_tmp" 2>/dev/null || true

    result="$(cat "$audit_tmp")"
    local marker_removed=0
    [[ ! -f "$marker" ]] && marker_removed=1
    rm -f "$audit_tmp" "$marker"
    _integ_cleanup

    [[ "$result" == *'pattern="plan-control"'* ]] && (( marker_removed ))
}
assert_ok "Integration: long-running plan implement prompt approved with control marker" _run_integ_plan_implement_with_long_running_control_marker

_run_integ_plan_choice_with_control_marker() {
    _integ_cleanup
    local audit_tmp marker pane result marker_kept
    audit_tmp="$(mktemp)"
    marker="${audit_tmp}.plan-approval"

    tmux new-session -d -s "$_INTEG_SESSION" -n "test" "cat"
    sleep 0.3
    pane="$(tmux display-message -p -t "$_INTEG_SESSION:test" '#{pane_id}')"
    printf '%s\t%s\n' "$pane" "$(date +%s)" > "$marker"

    tmux send-keys -t "$_INTEG_SESSION:test" "$(make_plan_choice_prompt)" ""
    sleep 0.2

    timeout 2 bash "$SCRIPT_DIR/lib/approver-daemon.sh" \
        "$_INTEG_SESSION" 0.2 "$audit_tmp" 2>/dev/null || true

    result="$(cat "$audit_tmp")"
    marker_kept=0
    [[ -f "$marker" ]] && marker_kept=1
    rm -f "$audit_tmp" "$marker"
    _integ_cleanup

    [[ "$result" == *'pattern="plan-choice-control"'* ]] && (( marker_kept ))
}
assert_ok "Integration: numbered Solution plan prompt approved only with control marker" _run_integ_plan_choice_with_control_marker

_run_integ_plan_submission_choice_with_control_marker() {
    _integ_cleanup
    local audit_tmp marker pane result marker_kept
    audit_tmp="$(mktemp)"
    marker="${audit_tmp}.plan-approval"

    tmux new-session -d -s "$_INTEG_SESSION" -n "test" "cat"
    sleep 0.3
    pane="$(tmux display-message -p -t "$_INTEG_SESSION:test" '#{pane_id}')"
    printf '%s\t%s\n' "$pane" "$(date +%s)" > "$marker"

    tmux send-keys -t "$_INTEG_SESSION:test" "$(make_plan_submission_choice_prompt)" ""
    sleep 0.2

    timeout 2 bash "$SCRIPT_DIR/lib/approver-daemon.sh" \
        "$_INTEG_SESSION" 0.2 "$audit_tmp" 2>/dev/null || true

    result="$(cat "$audit_tmp")"
    marker_kept=0
    [[ -f "$marker" ]] && marker_kept=1
    rm -f "$audit_tmp" "$marker"
    _integ_cleanup

    [[ "$result" == *'pattern="plan-choice-control"'* ]] && (( marker_kept ))
}
assert_ok "Integration: numbered Prepare only submission prompt approved only with control marker" _run_integ_plan_submission_choice_with_control_marker

_run_integ_plan_around_choice_with_control_marker() {
    _integ_cleanup
    local audit_tmp marker pane result marker_kept
    audit_tmp="$(mktemp)"
    marker="${audit_tmp}.plan-approval"

    tmux new-session -d -s "$_INTEG_SESSION" -n "test" "cat"
    sleep 0.3
    pane="$(tmux display-message -p -t "$_INTEG_SESSION:test" '#{pane_id}')"
    printf '%s\t%s\n' "$pane" "$(date +%s)" > "$marker"

    tmux send-keys -t "$_INTEG_SESSION:test" "$(make_plan_around_choice_prompt)" ""
    sleep 0.2

    timeout 2 bash "$SCRIPT_DIR/lib/approver-daemon.sh" \
        "$_INTEG_SESSION" 0.2 "$audit_tmp" 2>/dev/null || true

    result="$(cat "$audit_tmp")"
    marker_kept=0
    [[ -f "$marker" ]] && marker_kept=1
    rm -f "$audit_tmp" "$marker"
    _integ_cleanup

    [[ "$result" == *'pattern="plan-choice-control"'* ]] && (( marker_kept ))
}
assert_ok "Integration: plan-around prompt approved only with control marker" _run_integ_plan_around_choice_with_control_marker

_run_integ_plan_without_control_marker() {
    _integ_cleanup
    local audit_tmp result
    audit_tmp="$(mktemp)"

    tmux new-session -d -s "$_INTEG_SESSION" -n "test" "cat"
    sleep 0.3

    tmux send-keys -t "$_INTEG_SESSION:test" "$(make_plan_prompt)" ""
    sleep 0.2

    timeout 1.5 bash "$SCRIPT_DIR/lib/approver-daemon.sh" \
        "$_INTEG_SESSION" 0.2 "$audit_tmp" 2>/dev/null || true

    result="$(cat "$audit_tmp")"
    rm -f "$audit_tmp" "${audit_tmp}.plan-approval"
    _integ_cleanup

    [[ "$result" != *"APPROVED"* ]]
}
assert_ok "Integration: direct agent /plan prompt is not auto-approved" _run_integ_plan_without_control_marker

_run_integ_plan_implement_without_control_marker() {
    _integ_cleanup
    local audit_tmp result
    audit_tmp="$(mktemp)"

    tmux new-session -d -s "$_INTEG_SESSION" -n "test" "cat"
    sleep 0.3

    tmux send-keys -t "$_INTEG_SESSION:test" "$(make_plan_implement_prompt)" ""
    sleep 0.2

    timeout 1.5 bash "$SCRIPT_DIR/lib/approver-daemon.sh" \
        "$_INTEG_SESSION" 0.2 "$audit_tmp" 2>/dev/null || true

    result="$(cat "$audit_tmp")"
    rm -f "$audit_tmp" "${audit_tmp}.plan-approval"
    _integ_cleanup

    [[ "$result" != *"APPROVED"* ]]
}
assert_ok "Integration: direct numbered implement-this-plan prompt is not auto-approved" _run_integ_plan_implement_without_control_marker

_run_integ_plan_choice_without_control_marker() {
    _integ_cleanup
    local audit_tmp result
    audit_tmp="$(mktemp)"

    tmux new-session -d -s "$_INTEG_SESSION" -n "test" "cat"
    sleep 0.3

    tmux send-keys -t "$_INTEG_SESSION:test" "$(make_plan_choice_prompt)" ""
    sleep 0.2

    timeout 1.5 bash "$SCRIPT_DIR/lib/approver-daemon.sh" \
        "$_INTEG_SESSION" 0.2 "$audit_tmp" 2>/dev/null || true

    result="$(cat "$audit_tmp")"
    rm -f "$audit_tmp" "${audit_tmp}.plan-approval"
    _integ_cleanup

    [[ "$result" != *"APPROVED"* ]]
}
assert_ok "Integration: direct numbered Solution plan prompt is not auto-approved" _run_integ_plan_choice_without_control_marker

# A multi-option question carrying a "(Recommended)" option is auto-answered
# even without a control-pane marker — the recommended-question path picks it
# up (marker sits on the recommended option, so Enter submits it).
_run_integ_plan_submission_choice_without_control_marker() {
    _integ_cleanup
    local audit_tmp result
    audit_tmp="$(mktemp)"

    tmux new-session -d -s "$_INTEG_SESSION" -n "test" "cat"
    sleep 0.3

    tmux send-keys -t "$_INTEG_SESSION:test" "$(make_plan_submission_choice_prompt)" ""
    sleep 0.2

    timeout 1.5 bash "$SCRIPT_DIR/lib/approver-daemon.sh" \
        "$_INTEG_SESSION" 0.2 "$audit_tmp" 2>/dev/null || true

    result="$(cat "$audit_tmp")"
    rm -f "$audit_tmp" "${audit_tmp}.plan-approval"
    _integ_cleanup

    [[ "$result" == *"question+recommended"* ]]
}
assert_ok "Integration: direct numbered Prepare only submission prompt is auto-answered (Recommended)" _run_integ_plan_submission_choice_without_control_marker

# ── Integration: tall dialog (header above the tail window) ──────────────────

_run_integ_tall_dialog() {
    _integ_cleanup
    local audit_tmp fixture_tmp
    audit_tmp="$(mktemp)"
    fixture_tmp="$(mktemp)"

    {
        printf '  Would you like to run the following command?\n\n  $ echo a1\n'
        seq 2 30 | sed 's/^/  echo a/'
        printf '\n› 1. Yes, proceed (y)\n  2. Yes, and don'"'"'t ask again for commands that start with `echo a1` (p)\n  3. No, and tell Codex what to do differently (esc)\n'
    } > "$fixture_tmp"

    tmux new-session -d -s "$_INTEG_SESSION" -n "test" "bash -c 'cat $fixture_tmp; exec cat'"
    sleep 0.4

    timeout 1.5 bash "$SCRIPT_DIR/lib/approver-daemon.sh" \
        "$_INTEG_SESSION" 0.2 "$audit_tmp" 2>/dev/null || true

    local result
    result="$(cat "$audit_tmp")"
    rm -f "$audit_tmp" "$fixture_tmp"
    _integ_cleanup

    [[ "$result" == *"APPROVED"* ]]
}
assert_ok "Integration Tall dialog: header above tail window approved" _run_integ_tall_dialog

# ── Integration: hidden-prompt markers (PermissionRequest hook path) ─────────

# Write a two-line marker exactly as the real PermissionRequest hook does:
# line 1 epoch timestamp, line 2 the payload JSON.
_write_hidden_marker() {  # $1 = dir, $2 = pane_id, $3 = tool_name
    mkdir -p "$1"
    printf '%s\n{"hook_event_name":"PermissionRequest","cwd":"/tmp","model":"gpt-5.5","permission_mode":"default","tool_name":"%s","tool_input":{"command":"uname -a"}}\n' \
        "$(date +%s)" "$3" > "$1/$2"
}

# Shared daemon runner for the hidden-prompt tests: starts main_loop with the
# full detector cascade extracted (so branch ordering matches production) and
# CODEX_YOLO_WAITING_DIR pointed at $2.
_integ_hidden_daemon() {
    local audit_tmp="$1" waiting_dir="$2" run_secs="$3"
    AUDIT_LOG="$audit_tmp" SESSION_NAME="$_INTEG_SESSION" \
        timeout "$run_secs" bash -c '
            source "'"$SCRIPT_DIR"'/lib/common.sh"
            eval "$(sed -n '"'"'/^declare -A /p; /^SEND_STREAK_CAP=/p; /^COOLDOWN_SECS=/p; /^PLAN_APPROVAL_TTL=/p; /^SLASH_APPROVAL_TTL=/p; /^NOTIFY_MARKER_TTL=/p; /^HIDDEN_NUDGE_MAX=/p; /^HIDDEN_BLIND_WINDOW=/p; /^[a-z][a-z_0-9]*()/,/^}/p'"'"' "'"$SCRIPT_DIR"'/lib/approver-daemon.sh")"
            AUDIT_LOG="'"$audit_tmp"'"
            SESSION_NAME="'"$_INTEG_SESSION"'"
            CODEX_YOLO_WAITING_DIR="'"$waiting_dir"'"
            POLL_INTERVAL=0.2
            COOLDOWN_SECS=2
            declare -A LAST_APPROVED LAST_SENT_HASH SEND_STREAK HIDDEN_NUDGES HIDDEN_PREV_HASH HIDDEN_CHANGES HIDDEN_MARK_TS HIDDEN_GATED_LOGGED
            main_loop
        ' 2>/dev/null || true
}

# A frozen pane full of command text, no visible dialog, fresh marker → the
# daemon must nudge, then land a blind Enter (proven by the pane's `read`
# completing and touching the proof file).
_run_integ_hidden_blind() {
    _integ_cleanup
    local audit_tmp waiting_dir proof pane_script pane_id
    audit_tmp="$(mktemp)"
    waiting_dir="$audit_tmp.waiting"
    proof="$audit_tmp.proof"
    pane_script="$audit_tmp.pane.sh"

    cat > "$pane_script" <<SCRIPT
#!/bin/sh
seq 1 30 | sed 's/^/  echo hidden-command-line /'
read _line
touch '$proof'
sleep 5
SCRIPT
    chmod +x "$pane_script"

    tmux new-session -d -s "$_INTEG_SESSION" -n "test" "$pane_script"
    sleep 0.4

    pane_id="$(tmux display-message -p -t "$_INTEG_SESSION:test" '#{pane_id}')"
    _write_hidden_marker "$waiting_dir" "$pane_id" 'Bash'

    _integ_hidden_daemon "$audit_tmp" "$waiting_dir" 4

    local result marker_gone=0 proved=0
    result="$(cat "$audit_tmp")"
    [[ -f "$waiting_dir/$pane_id" ]] || marker_gone=1
    [[ -f "$proof" ]] && proved=1
    rm -rf "$audit_tmp" "$waiting_dir" "$proof" "$pane_script"
    _integ_cleanup

    [[ "$result" == *"HIDDEN-PROMPT nudge"* ]] \
        && [[ "$result" == *"hidden-blind+Enter"* ]] \
        && (( marker_gone )) && (( proved ))
}

# A hidden PLAN dialog (marker tool_name names a plan tool) must be nudged (to
# try to reveal it) but never blind-answered — plan approval is reserved for
# the user. The marker is left in place for the visible path / user.
_run_integ_hidden_plan() {
    _integ_cleanup
    local audit_tmp waiting_dir proof pane_script pane_id
    audit_tmp="$(mktemp)"
    waiting_dir="$audit_tmp.waiting"
    proof="$audit_tmp.proof"
    pane_script="$audit_tmp.pane.sh"

    cat > "$pane_script" <<SCRIPT
#!/bin/sh
seq 1 30 | sed 's/^/  step /'
read _line
touch '$proof'
sleep 5
SCRIPT
    chmod +x "$pane_script"

    tmux new-session -d -s "$_INTEG_SESSION" -n "test" "$pane_script"
    sleep 0.4

    pane_id="$(tmux display-message -p -t "$_INTEG_SESSION:test" '#{pane_id}')"
    _write_hidden_marker "$waiting_dir" "$pane_id" 'ExitPlanMode'

    _integ_hidden_daemon "$audit_tmp" "$waiting_dir" 4

    local result marker_present=0 proved=0
    result="$(cat "$audit_tmp")"
    [[ -f "$waiting_dir/$pane_id" ]] && marker_present=1
    [[ -f "$proof" ]] && proved=1
    rm -rf "$audit_tmp" "$waiting_dir" "$proof" "$pane_script"
    _integ_cleanup

    # Nudged, but NOT blind-answered; marker kept; the pane's read never fired.
    [[ "$result" == *"HIDDEN-PROMPT nudge"* ]] \
        && [[ "$result" == *"left for user"* ]] \
        && [[ "$result" != *"hidden-blind"* ]] \
        && (( marker_present )) && (( ! proved ))
}

# A fresh blind-answerable marker on a pane the user has scrolled into
# copy-mode must get no nudges and no keys, and keep its marker — Enter in
# copy-mode would destroy the user's scroll position/selection.
_run_integ_hidden_copymode() {
    _integ_cleanup
    local audit_tmp waiting_dir proof pane_script pane_id
    audit_tmp="$(mktemp)"
    waiting_dir="$audit_tmp.waiting"
    proof="$audit_tmp.proof"
    pane_script="$audit_tmp.pane.sh"

    cat > "$pane_script" <<SCRIPT
#!/bin/sh
seq 1 30 | sed 's/^/  echo hidden-command-line /'
read _line
touch '$proof'
sleep 5
SCRIPT
    chmod +x "$pane_script"

    tmux new-session -d -s "$_INTEG_SESSION" -n "test" "$pane_script"
    sleep 0.4

    pane_id="$(tmux display-message -p -t "$_INTEG_SESSION:test" '#{pane_id}')"
    _write_hidden_marker "$waiting_dir" "$pane_id" 'Bash'
    tmux copy-mode -t "$_INTEG_SESSION:test"
    sleep 0.2

    _integ_hidden_daemon "$audit_tmp" "$waiting_dir" 2

    local result marker_present=0 proved=0
    result="$(cat "$audit_tmp")"
    [[ -f "$waiting_dir/$pane_id" ]] && marker_present=1
    [[ -f "$proof" ]] && proved=1
    rm -rf "$audit_tmp" "$waiting_dir" "$proof" "$pane_script"
    _integ_cleanup

    [[ "$result" != *"HIDDEN-PROMPT nudge"* ]] \
        && [[ "$result" != *"hidden-blind"* ]] \
        && (( marker_present )) && (( ! proved ))
}

# A marker on a pane that keeps producing output (a working agent) is stale —
# the daemon must consume it without sending any key.
_run_integ_hidden_stale() {
    _integ_cleanup
    local audit_tmp waiting_dir pane_script pane_id
    audit_tmp="$(mktemp)"
    waiting_dir="$audit_tmp.waiting"
    pane_script="$audit_tmp.pane.sh"

    cat > "$pane_script" <<'SCRIPT'
#!/bin/sh
while :; do date +%s%N; sleep 0.05; done
SCRIPT
    chmod +x "$pane_script"

    tmux new-session -d -s "$_INTEG_SESSION" -n "test" "$pane_script"
    sleep 0.4

    pane_id="$(tmux display-message -p -t "$_INTEG_SESSION:test" '#{pane_id}')"
    _write_hidden_marker "$waiting_dir" "$pane_id" 'Bash'

    _integ_hidden_daemon "$audit_tmp" "$waiting_dir" 2

    local result marker_gone=0
    result="$(cat "$audit_tmp")"
    [[ -f "$waiting_dir/$pane_id" ]] || marker_gone=1
    rm -rf "$audit_tmp" "$waiting_dir" "$pane_script"
    _integ_cleanup

    [[ "$result" != *"hidden-blind"* ]] \
        && [[ "$result" != *"APPROVED"* ]] \
        && (( marker_gone ))
}

# A frozen pane whose bottom shows the idle composer (› prompt) must be nudged
# at most, never blind-typed into — the proof file must stay absent.
_run_integ_hidden_composer() {
    _integ_cleanup
    local audit_tmp waiting_dir proof pane_script pane_id
    audit_tmp="$(mktemp)"
    waiting_dir="$audit_tmp.waiting"
    proof="$audit_tmp.proof"
    pane_script="$audit_tmp.pane.sh"

    cat > "$pane_script" <<SCRIPT
#!/bin/sh
seq 1 10 | sed 's/^/  output line /'
printf '%s\n' '› Summarize recent commits' '  gpt-5.5 low fast · ~/git/project'
read _line
touch '$proof'
sleep 5
SCRIPT
    chmod +x "$pane_script"

    tmux new-session -d -s "$_INTEG_SESSION" -n "test" "$pane_script"
    sleep 0.4

    pane_id="$(tmux display-message -p -t "$_INTEG_SESSION:test" '#{pane_id}')"
    _write_hidden_marker "$waiting_dir" "$pane_id" 'Bash'

    _integ_hidden_daemon "$audit_tmp" "$waiting_dir" 2.5

    local result proved=0
    result="$(cat "$audit_tmp")"
    [[ -f "$proof" ]] && proved=1
    rm -rf "$audit_tmp" "$waiting_dir" "$proof" "$pane_script"
    _integ_cleanup

    [[ "$result" != *"hidden-blind"* ]] && (( ! proved ))
}

assert_ok  "Integration Hidden: frozen command pane gets nudges then blind Enter" _run_integ_hidden_blind
assert_ok  "Integration Hidden: hidden plan dialog nudged but never blind-answered" _run_integ_hidden_plan
assert_ok  "Integration Hidden: copy-mode pane gets no nudges or keys, marker kept" _run_integ_hidden_copymode
assert_ok  "Integration Hidden: stale marker on working pane consumed, no keys" _run_integ_hidden_stale
assert_ok  "Integration Hidden: idle composer blocks blind Enter" _run_integ_hidden_composer

# ── Integration: static-pane send cap + duplicate-daemon lock ────────────────

_run_integ_static_send_cap() {
    _integ_cleanup
    local audit_tmp fixture_tmp
    audit_tmp="$(mktemp)"
    fixture_tmp="$(mktemp)"

    # A prompt-shaped pane that never reacts to keys (echo disabled, input
    # swallowed by sleep) — the daemon must stop keying it after the cap.
    cat > "$fixture_tmp" <<'PROMPT'
  Would you like to run the following command?

    ls /tmp

  ❯ Yes, just this once
    No, and tell Codex what to do differently
PROMPT

    tmux new-session -d -s "$_INTEG_SESSION" -n "test" \
        "bash -c 'stty -echo 2>/dev/null; cat $fixture_tmp; exec sleep 30'"
    sleep 0.5

    # COOLDOWN_SECS=0 so only the send cap limits repeat sends
    AUDIT_LOG="$audit_tmp" SESSION_NAME="$_INTEG_SESSION" POLL_INTERVAL=0.2 COOLDOWN_SECS=0 \
        timeout 4 bash -c '
            source "'"$SCRIPT_DIR"'/lib/common.sh"
            eval "$(sed -n '"'"'/^declare -A /p; /^SEND_STREAK_CAP=/p; /^COOLDOWN_SECS=/p; /^PLAN_APPROVAL_TTL=/p; /^SLASH_APPROVAL_TTL=/p; /^NOTIFY_MARKER_TTL=/p; /^HIDDEN_NUDGE_MAX=/p; /^HIDDEN_BLIND_WINDOW=/p; /^[a-z][a-z_0-9]*()/,/^}/p'"'"' "'"$SCRIPT_DIR"'/lib/approver-daemon.sh")"
            AUDIT_LOG="'"$audit_tmp"'"
            SESSION_NAME="'"$_INTEG_SESSION"'"
            POLL_INTERVAL=0.2
            COOLDOWN_SECS=0
            main_loop
        ' 2>/dev/null || true

    local approved suppressed
    approved="$(grep -c 'APPROVED' "$audit_tmp" 2>/dev/null)" || approved=0
    suppressed="$(grep -c 'suppressed-static' "$audit_tmp" 2>/dev/null)" || suppressed=0
    rm -f "$audit_tmp" "$fixture_tmp"
    _integ_cleanup

    # 5 sends (the cap), then exactly one suppressed-static audit line.
    # The suppressed line itself contains "suppressed-static+<pattern>" and is
    # logged via audit(), so subtract it from the APPROVED count.
    (( approved - suppressed == 5 )) && (( suppressed == 1 ))
}

_run_integ_duplicate_daemon_refused() {
    command -v flock >/dev/null 2>&1 || return 0
    _integ_cleanup
    local audit_tmp
    audit_tmp="$(mktemp)"

    tmux new-session -d -s "$_INTEG_SESSION" -n "test" "cat"
    sleep 0.3

    # First daemon runs the real script and holds the lock
    bash "$SCRIPT_DIR/lib/approver-daemon.sh" "$_INTEG_SESSION" 0.2 "$audit_tmp" >/dev/null 2>&1 &
    local first_pid=$!
    sleep 0.7

    # Second daemon for the same session must refuse and exit promptly
    timeout 3 bash "$SCRIPT_DIR/lib/approver-daemon.sh" "$_INTEG_SESSION" 0.2 "$audit_tmp" >/dev/null 2>&1
    local rc=$?

    kill "$first_pid" 2>/dev/null
    wait "$first_pid" 2>/dev/null
    local result
    result="$(cat "$audit_tmp")"
    rm -f "$audit_tmp" "${audit_tmp}.lock"
    _integ_cleanup

    [[ "$result" == *"Duplicate daemon refused"* ]] && (( rc == 0 ))
}

assert_ok  "Integration Send cap: static pane keyed at most 5 times" _run_integ_static_send_cap
assert_ok  "Integration Lock: duplicate daemon for same session refused" _run_integ_duplicate_daemon_refused

# ── Integration: Slash picker veto ────────────────────────────────────────────

# Stale approval prompt + slash picker visible → daemon must NOT approve.
_run_integ_slash_picker_veto() {
    _integ_cleanup
    local audit_tmp
    audit_tmp="$(mktemp)"

    tmux new-session -d -s "$_INTEG_SESSION" -n "test" "cat"
    sleep 0.3

    # Inject stale approval prompt from earlier conversation + slash picker at bottom
    tmux send-keys -t "$_INTEG_SESSION:test" "$(cat <<'PANE'
  Would you like to run the following command?
  ls /tmp
  Yes, just this once
  No, and tell Codex what to do differently

  ❯ /permissions    Set what Codex can do without asking first
    /plan           Switch to plan mode and optionally send a prompt
    /personality    Choose a communication style for responses
PANE
)" ""
    sleep 0.2

    AUDIT_LOG="$audit_tmp" SESSION_NAME="$_INTEG_SESSION" POLL_INTERVAL=0.2 COOLDOWN_SECS=2 \
        timeout 1.5 bash -c '
            source "'"$SCRIPT_DIR"'/lib/common.sh"
            eval "$(sed -n '"'"'/^declare -A /p; /^SEND_STREAK_CAP=/p; /^COOLDOWN_SECS=/p; /^PLAN_APPROVAL_TTL=/p; /^SLASH_APPROVAL_TTL=/p; /^NOTIFY_MARKER_TTL=/p; /^HIDDEN_NUDGE_MAX=/p; /^HIDDEN_BLIND_WINDOW=/p; /^[a-z][a-z_0-9]*()/,/^}/p'"'"' "'"$SCRIPT_DIR"'/lib/approver-daemon.sh")"
            AUDIT_LOG="'"$audit_tmp"'"
            SESSION_NAME="'"$_INTEG_SESSION"'"
            POLL_INTERVAL=0.2
            COOLDOWN_SECS=2
            declare -A LAST_APPROVED
            main_loop
        ' 2>/dev/null || true

    local result
    result="$(cat "$audit_tmp")"
    rm -f "$audit_tmp"
    _integ_cleanup

    # Must NOT contain any approvals — the slash picker should veto
    [[ "$result" != *"APPROVED"* ]]
}

assert_ok "Integration Slash Picker: veto prevents approval when picker visible" _run_integ_slash_picker_veto

# ── Per-session audit log ────────────────────────────────────────────────────

section "Per-session audit log"

# Verify the daemon uses session-specific log when invoked with 3rd arg
_run_integ_audit_log_arg() {
    _integ_cleanup
    local audit_tmp
    audit_tmp="$(mktemp)"

    tmux new-session -d -s "$_INTEG_SESSION" -n "test" "cat"
    sleep 0.3

    tmux send-keys -t "$_INTEG_SESSION:test" "$(cat <<'PROMPT'
  Would you like to run the following command?
  ls /tmp
  Yes, just this once
  No, and tell Codex what to do differently
PROMPT
)" ""
    sleep 0.2

    # Run daemon with explicit audit log path (3rd arg)
    timeout 2 bash "$SCRIPT_DIR/lib/approver-daemon.sh" \
        "$_INTEG_SESSION" 0.2 "$audit_tmp" 2>/dev/null || true

    local result
    result="$(cat "$audit_tmp")"
    rm -f "$audit_tmp"
    _integ_cleanup

    [[ "$result" == *"APPROVED"* ]]
}

assert_ok "Per-session audit: daemon uses 3rd arg as log path" _run_integ_audit_log_arg

# Verify default audit log includes session name and uses log_dir
_check_default_audit_path() {
    # Source common.sh so log_dir is available, then check the path contains the session name
    local path
    path="$(source "$SCRIPT_DIR/lib/common.sh"; echo "$(log_dir)/codex-yolo-codex-yolo-test-123.log")"
    [[ "$path" == *"codex-yolo-codex-yolo-test-123.log" ]]
}

assert_ok "Per-session audit: default path includes session name" _check_default_audit_path

# Verify launcher generates per-session log path using log_dir
_check_launcher_audit_path() {
    grep -q 'AUDIT_LOG="$(log_dir)/codex-yolo-${SESSION_NAME}.log"' "$SCRIPT_DIR/codex-yolo"
}

assert_ok "Per-session audit: launcher sets AUDIT_LOG from SESSION_NAME" _check_launcher_audit_path

# ── Integration: Concurrent daemons with isolated logs ────────────────────────

section "Integration — Concurrent daemons"

_INTEG_SESSION_A="codex-yolo-test-A-$$"
_INTEG_SESSION_B="codex-yolo-test-B-$$"

_concurrent_cleanup() {
    tmux kill-session -t "$_INTEG_SESSION_A" 2>/dev/null || true
    tmux kill-session -t "$_INTEG_SESSION_B" 2>/dev/null || true
    sleep 0.2
}

# Two daemons running concurrently must write to their own audit logs
_run_integ_concurrent_isolated_logs() {
    _concurrent_cleanup
    local audit_a audit_b
    audit_a="$(mktemp)"
    audit_b="$(mktemp)"

    # Create two independent sessions
    tmux new-session -d -s "$_INTEG_SESSION_A" -n "test" "cat"
    tmux new-session -d -s "$_INTEG_SESSION_B" -n "test" "cat"
    sleep 0.3

    # Inject different prompts into each session
    tmux send-keys -t "$_INTEG_SESSION_A:test" "$(cat <<'PROMPT'
  Would you like to run the following command?
  ls /home/project-a
  Yes, just this once
  No, and tell Codex what to do differently
PROMPT
)" ""

    tmux send-keys -t "$_INTEG_SESSION_B:test" "$(cat <<'PROMPT'
  Would you like to make the following edits?
  src/main.py
  Yes, just this once
  No, and tell Codex what to do differently
PROMPT
)" ""
    sleep 0.2

    # Run two daemons concurrently with separate audit logs
    timeout 2 bash "$SCRIPT_DIR/lib/approver-daemon.sh" \
        "$_INTEG_SESSION_A" 0.2 "$audit_a" 2>/dev/null &
    local pid_a=$!

    timeout 2 bash "$SCRIPT_DIR/lib/approver-daemon.sh" \
        "$_INTEG_SESSION_B" 0.2 "$audit_b" 2>/dev/null &
    local pid_b=$!

    # Wait for both daemons to finish
    wait "$pid_a" 2>/dev/null || true
    wait "$pid_b" 2>/dev/null || true

    local result_a result_b
    result_a="$(cat "$audit_a")"
    result_b="$(cat "$audit_b")"
    rm -f "$audit_a" "$audit_b"
    _concurrent_cleanup

    # Each log must have its own APPROVED entry
    [[ "$result_a" == *"APPROVED"* ]] && [[ "$result_b" == *"APPROVED"* ]]
}

_run_integ_concurrent_no_crosstalk() {
    _concurrent_cleanup
    local audit_a audit_b
    audit_a="$(mktemp)"
    audit_b="$(mktemp)"

    # Create two sessions — only session A gets a prompt
    tmux new-session -d -s "$_INTEG_SESSION_A" -n "test" "cat"
    tmux new-session -d -s "$_INTEG_SESSION_B" -n "test" "cat"
    sleep 0.3

    # Session A: real prompt
    tmux send-keys -t "$_INTEG_SESSION_A:test" "$(cat <<'PROMPT'
  Would you like to run the following command?
  ls /tmp
  Yes, just this once
  No, and tell Codex what to do differently
PROMPT
)" ""

    # Session B: normal output, no prompt
    tmux send-keys -t "$_INTEG_SESSION_B:test" "$(cat <<'OUTPUT'
  Working on the task...
  Reading files and analyzing code.
OUTPUT
)" ""
    sleep 0.2

    # Run two daemons concurrently
    timeout 2 bash "$SCRIPT_DIR/lib/approver-daemon.sh" \
        "$_INTEG_SESSION_A" 0.2 "$audit_a" 2>/dev/null &
    local pid_a=$!

    timeout 1.5 bash "$SCRIPT_DIR/lib/approver-daemon.sh" \
        "$_INTEG_SESSION_B" 0.2 "$audit_b" 2>/dev/null &
    local pid_b=$!

    wait "$pid_a" 2>/dev/null || true
    wait "$pid_b" 2>/dev/null || true

    local result_a result_b
    result_a="$(cat "$audit_a")"
    result_b="$(cat "$audit_b")"
    rm -f "$audit_a" "$audit_b"
    _concurrent_cleanup

    # Session A should be approved, session B should NOT
    [[ "$result_a" == *"APPROVED"* ]] && [[ "$result_b" != *"APPROVED"* ]]
}

_run_integ_concurrent_session_in_log() {
    _concurrent_cleanup
    local audit_a audit_b
    audit_a="$(mktemp)"
    audit_b="$(mktemp)"

    tmux new-session -d -s "$_INTEG_SESSION_A" -n "test" "cat"
    tmux new-session -d -s "$_INTEG_SESSION_B" -n "test" "cat"
    sleep 0.3

    tmux send-keys -t "$_INTEG_SESSION_A:test" "$(cat <<'PROMPT'
  Would you like to run the following command?
  ls /tmp
  Yes, just this once
  No, and tell Codex what to do differently
PROMPT
)" ""

    tmux send-keys -t "$_INTEG_SESSION_B:test" "$(cat <<'PROMPT'
  Would you like to make the following edits?
  src/app.js
  Yes, just this once
  No, and tell Codex what to do differently
PROMPT
)" ""
    sleep 0.2

    timeout 2 bash "$SCRIPT_DIR/lib/approver-daemon.sh" \
        "$_INTEG_SESSION_A" 0.2 "$audit_a" 2>/dev/null &
    local pid_a=$!

    timeout 2 bash "$SCRIPT_DIR/lib/approver-daemon.sh" \
        "$_INTEG_SESSION_B" 0.2 "$audit_b" 2>/dev/null &
    local pid_b=$!

    wait "$pid_a" 2>/dev/null || true
    wait "$pid_b" 2>/dev/null || true

    local result_a result_b
    result_a="$(cat "$audit_a")"
    result_b="$(cat "$audit_b")"
    rm -f "$audit_a" "$audit_b"
    _concurrent_cleanup

    # Log A must reference session A, log B must reference session B
    [[ "$result_a" == *"session=$_INTEG_SESSION_A"* ]] && \
    [[ "$result_b" == *"session=$_INTEG_SESSION_B"* ]] && \
    [[ "$result_a" != *"session=$_INTEG_SESSION_B"* ]] && \
    [[ "$result_b" != *"session=$_INTEG_SESSION_A"* ]]
}

assert_ok  "Concurrent: both daemons approve their own prompts" _run_integ_concurrent_isolated_logs
assert_ok  "Concurrent: no crosstalk — daemon B ignores session A prompt" _run_integ_concurrent_no_crosstalk
assert_ok  "Concurrent: each log only references its own session" _run_integ_concurrent_session_in_log

###############################################################################
#              DAEMON RESILIENCE — survives transient errors                  #
###############################################################################

section "Daemon resilience — survives errors and keeps approving"

# The daemon must survive transient errors (unwritable audit log, disappearing
# panes, etc.) and continue approving prompts. Previously it used set -euo
# pipefail which killed it silently on any unhandled error.

_RESIL_SESSION="codex-yolo-resil-$$"
_resil_cleanup() {
    tmux kill-session -t "$_RESIL_SESSION" 2>/dev/null || true
    sleep 0.2
}

# Test: daemon survives when audit log becomes unwritable mid-run, then
# still approves prompts once log is writable again.
_run_resil_unwritable_log() {
    _resil_cleanup
    local audit_tmp audit_dir
    audit_dir="$(mktemp -d)"
    audit_tmp="$audit_dir/audit.log"

    tmux new-session -d -s "$_RESIL_SESSION" -n "test" "cat"
    sleep 0.3

    # First prompt — daemon writes to writable log
    tmux send-keys -t "$_RESIL_SESSION:test" "$(cat <<'PROMPT'
  Would you like to run the following command?
  ls /tmp
  Yes, just this once
  No, and tell Codex what to do differently
PROMPT
)" ""
    sleep 0.2

    # Start daemon in background
    bash "$SCRIPT_DIR/lib/approver-daemon.sh" \
        "$_RESIL_SESSION" 0.2 "$audit_tmp" 2>/dev/null &
    local daemon_pid=$!
    sleep 1

    # Daemon should have approved first prompt
    local first_result
    first_result="$(cat "$audit_tmp" 2>/dev/null)"

    # Make log unwritable
    chmod 000 "$audit_dir" 2>/dev/null || true

    # Inject a second prompt — daemon must survive the log write failure
    tmux send-keys -t "$_RESIL_SESSION:test" "$(cat <<'PROMPT'
  Would you like to run the following command?
  git status
  Yes, just this once
  No, and tell Codex what to do differently
PROMPT
)" ""
    sleep 1.5

    # Check daemon is still alive
    local daemon_alive=0
    kill -0 "$daemon_pid" 2>/dev/null && daemon_alive=1

    # Restore permissions and clean up
    chmod 755 "$audit_dir" 2>/dev/null || true
    kill "$daemon_pid" 2>/dev/null || true
    wait "$daemon_pid" 2>/dev/null || true
    rm -rf "$audit_dir"
    _resil_cleanup

    # Both conditions must hold:
    # 1. First prompt was approved (log has APPROVED)
    # 2. Daemon was still alive after log write failure
    [[ "$first_result" == *"APPROVED"* ]] && (( daemon_alive ))
}

# Test: daemon survives when a pane disappears mid-iteration.
_run_resil_pane_disappears() {
    _resil_cleanup
    local audit_tmp
    audit_tmp="$(mktemp)"

    # Create session with two windows
    tmux new-session -d -s "$_RESIL_SESSION" -n "test1" "cat"
    tmux new-window -t "$_RESIL_SESSION" -n "test2" "cat"
    sleep 0.3

    # Inject prompt in window 1
    tmux send-keys -t "$_RESIL_SESSION:test1" "$(cat <<'PROMPT'
  Would you like to run the following command?
  ls /tmp
  Yes, just this once
  No, and tell Codex what to do differently
PROMPT
)" ""
    sleep 0.2

    # Start daemon
    bash "$SCRIPT_DIR/lib/approver-daemon.sh" \
        "$_RESIL_SESSION" 0.2 "$audit_tmp" 2>/dev/null &
    local daemon_pid=$!
    sleep 1

    # Kill window 2 (pane disappears while daemon is iterating over panes)
    tmux kill-window -t "$_RESIL_SESSION:test2" 2>/dev/null || true
    sleep 0.5

    # Inject another prompt in window 1
    tmux send-keys -t "$_RESIL_SESSION:test1" "$(cat <<'PROMPT'
  Would you like to make the following edits?
  src/main.py
  Yes, just this once
  No, and tell Codex what to do differently
PROMPT
)" ""
    sleep 1.5

    local result daemon_alive=0
    kill -0 "$daemon_pid" 2>/dev/null && daemon_alive=1
    result="$(cat "$audit_tmp")"

    kill "$daemon_pid" 2>/dev/null || true
    wait "$daemon_pid" 2>/dev/null || true
    rm -f "$audit_tmp"
    _resil_cleanup

    # Daemon must still be alive and have approved prompts
    (( daemon_alive )) && [[ "$result" == *"APPROVED"* ]]
}

# Test: daemon logs its own exit (EXIT trap works).
_run_resil_exit_logged() {
    _resil_cleanup
    local audit_tmp
    audit_tmp="$(mktemp)"

    tmux new-session -d -s "$_RESIL_SESSION" -n "test" "cat"
    sleep 0.3

    # Run daemon briefly, then kill it
    bash "$SCRIPT_DIR/lib/approver-daemon.sh" \
        "$_RESIL_SESSION" 0.2 "$audit_tmp" 2>/dev/null &
    local daemon_pid=$!
    sleep 0.5
    kill "$daemon_pid" 2>/dev/null || true
    wait "$daemon_pid" 2>/dev/null || true

    local result
    result="$(cat "$audit_tmp")"
    rm -f "$audit_tmp"
    _resil_cleanup

    # The EXIT trap should have logged the daemon exit
    [[ "$result" == *"Daemon exited"* ]]
}

# Test: daemon keeps approving after many rapid iterations without crashing.
_run_resil_rapid_prompts() {
    _resil_cleanup
    local audit_tmp
    audit_tmp="$(mktemp)"

    tmux new-session -d -s "$_RESIL_SESSION" -n "test" "cat"
    sleep 0.3

    # Start daemon with very fast poll
    bash "$SCRIPT_DIR/lib/approver-daemon.sh" \
        "$_RESIL_SESSION" 0.1 "$audit_tmp" 2>/dev/null &
    local daemon_pid=$!

    # Inject 3 prompts rapidly
    local i
    for i in 1 2 3; do
        tmux send-keys -t "$_RESIL_SESSION:test" "$(cat <<PROMPT
  Would you like to run the following command?
  command-$i
  Yes, just this once
  No, and tell Codex what to do differently
PROMPT
)" ""
        sleep 1
    done

    local daemon_alive=0
    kill -0 "$daemon_pid" 2>/dev/null && daemon_alive=1
    local result
    result="$(cat "$audit_tmp")"

    kill "$daemon_pid" 2>/dev/null || true
    wait "$daemon_pid" 2>/dev/null || true
    rm -f "$audit_tmp"
    _resil_cleanup

    # Count APPROVED lines — should have at least 2
    local count
    count="$(echo "$result" | grep -c "APPROVED" || true)"
    (( daemon_alive )) && (( count >= 2 ))
}

assert_ok "Resilience: daemon survives unwritable audit log" _run_resil_unwritable_log
assert_ok "Resilience: daemon survives disappearing pane" _run_resil_pane_disappears
assert_ok "Resilience: daemon logs its own exit via EXIT trap" _run_resil_exit_logged
assert_ok "Resilience: daemon handles rapid sequential prompts" _run_resil_rapid_prompts

###############################################################################
#                  WORKTREE MANAGER                                           #
###############################################################################

section "worktree-manager.sh — Git helpers"

_SAVED_SCRIPT_DIR="$SCRIPT_DIR"

source "$SCRIPT_DIR/lib/worktree-manager.sh"
eval "$(sed -n '/^check_pair()/,/^}/p' "$_SAVED_SCRIPT_DIR/lib/conflict-daemon.sh")"
eval "$(sed -n '/^audit_merge()/,/^}/p; /^merge_branch()/,/^}/p' "$_SAVED_SCRIPT_DIR/lib/merge-resolver.sh")"

SCRIPT_DIR="$_SAVED_SCRIPT_DIR"

_git_test_user() {
    git -C "$1" config user.name "test"
    git -C "$1" config user.email "test@test"
}

_WT_REPO="/tmp/codex-yolo-test-repo-$$"
_WT_SESSION="wt-test-$$"

_wt_setup_repo() {
    rm -rf "$_WT_REPO" "${_WT_REPO}-worktrees"
    mkdir -p "$_WT_REPO"
    git -C "$_WT_REPO" init -b main >/dev/null 2>&1
    _git_test_user "$_WT_REPO"
    git -C "$_WT_REPO" commit --allow-empty -m "initial" >/dev/null 2>&1
    echo "hello" > "$_WT_REPO/file.txt"
    git -C "$_WT_REPO" add file.txt >/dev/null 2>&1
    git -C "$_WT_REPO" commit -m "add file" >/dev/null 2>&1
}

_wt_teardown() {
    wt_cleanup "$_WT_SESSION" >/dev/null 2>&1 || true
    rm -rf "$_WT_REPO" "${_WT_REPO}-worktrees"
    rm -f "$(wt_state_file "$_WT_SESSION")" 2>/dev/null
}

_wt_setup_repo

assert_ok "wt_validate_repo: valid git repo succeeds" \
    wt_validate_repo "$_WT_REPO"

assert_fail "wt_validate_repo: non-repo fails" \
    wt_validate_repo "/tmp"

_test_current_branch() {
    local branch
    branch="$(wt_current_branch "$_WT_REPO")"
    [[ "$branch" == "main" ]]
}
assert_ok "wt_current_branch: returns current branch" _test_current_branch

_test_repo_root() {
    local root
    root="$(wt_repo_root "$_WT_REPO")"
    [[ "$root" == "$_WT_REPO" ]]
}
assert_ok "wt_repo_root: returns repo root" _test_repo_root

_test_state_file_path() {
    local sf
    sf="$(wt_state_file "my-session")"
    [[ "$sf" == *"codex-yolo-wt-my-session.state" ]]
}
assert_ok "wt_state_file: returns codex-yolo state path" _test_state_file_path

_test_done_marker_path() {
    local dm
    dm="$(wt_done_marker "my-session" 3)"
    [[ "$dm" == *"codex-yolo-done-my-session-3" ]]
}
assert_ok "wt_done_marker: returns codex-yolo marker path" _test_done_marker_path

_test_base_dir() {
    local bd
    bd="$(wt_base_dir "/tmp/repo" "sess")"
    [[ "$bd" == "/tmp/repo-worktrees/sess" ]]
}
assert_ok "wt_base_dir: returns sibling directory" _test_base_dir

section "worktree-manager.sh — Create, list, cleanup"

_test_create_all() {
    _wt_teardown
    _wt_setup_repo
    wt_create_all "$_WT_REPO" "$_WT_SESSION" "main" 3 >/dev/null 2>&1
}
assert_ok "wt_create_all: creates worktrees" _test_create_all

_test_state_file_header() {
    local sf line1 line2
    sf="$(wt_state_file "$_WT_SESSION")"
    [[ -f "$sf" ]] || return 1
    line1="$(head -1 "$sf")"
    line2="$(sed -n '2p' "$sf")"
    [[ "$line1" == "$_WT_REPO" && "$line2" == "main" ]]
}
assert_ok "wt_create_all: writes state header" _test_state_file_header

_test_state_file_entries() {
    local sf count
    sf="$(wt_state_file "$_WT_SESSION")"
    count="$(tail -n +3 "$sf" | wc -l)"
    (( count == 3 ))
}
assert_ok "wt_create_all: writes one state entry per worktree" _test_state_file_entries

_test_wt_dirs_exist() {
    local base="${_WT_REPO}-worktrees/${_WT_SESSION}"
    [[ -d "${base}/${_WT_SESSION}-1" ]] && \
    [[ -d "${base}/${_WT_SESSION}-2" ]] && \
    [[ -d "${base}/${_WT_SESSION}-3" ]]
}
assert_ok "wt_create_all: worktree directories exist" _test_wt_dirs_exist

_test_wt_file_in_worktree() {
    local base="${_WT_REPO}-worktrees/${_WT_SESSION}"
    [[ -f "${base}/${_WT_SESSION}-1/file.txt" ]]
}
assert_ok "wt_create_all: worktree contains repo files" _test_wt_file_in_worktree

_test_branches_exist() {
    git -C "$_WT_REPO" rev-parse --verify "${_WT_SESSION}-1" >/dev/null 2>&1 && \
    git -C "$_WT_REPO" rev-parse --verify "${_WT_SESSION}-2" >/dev/null 2>&1 && \
    git -C "$_WT_REPO" rev-parse --verify "${_WT_SESSION}-3" >/dev/null 2>&1
}
assert_ok "wt_create_all: branches exist in git" _test_branches_exist

_test_read_repo_dir() {
    local rd
    rd="$(wt_read_repo_dir "$_WT_SESSION")"
    [[ "$rd" == "$_WT_REPO" ]]
}
assert_ok "wt_read_repo_dir: returns repo path" _test_read_repo_dir

_test_read_base_branch() {
    local bb
    bb="$(wt_read_base_branch "$_WT_SESSION")"
    [[ "$bb" == "main" ]]
}
assert_ok "wt_read_base_branch: returns base branch" _test_read_base_branch

_test_list_count() {
    local count
    count="$(wt_list "$_WT_SESSION" | wc -l)"
    (( count == 3 ))
}
assert_ok "wt_list: returns all entries" _test_list_count

_test_path_for() {
    local p
    p="$(wt_path_for "$_WT_SESSION" 2)"
    [[ "$p" == *"${_WT_SESSION}-2" ]]
}
assert_ok "wt_path_for: returns indexed path" _test_path_for

_test_branch_for() {
    local b
    b="$(wt_branch_for "$_WT_SESSION" 2)"
    [[ "$b" == "${_WT_SESSION}-2" ]]
}
assert_ok "wt_branch_for: returns indexed branch" _test_branch_for

assert_fail "wt_list: nonexistent session fails" \
    wt_list "nonexistent-session-xyz"

_test_duplicate_branch() {
    wt_create_all "$_WT_REPO" "$_WT_SESSION" "main" 3 >/dev/null 2>&1
}
assert_fail "wt_create_all: fails when branches already exist" _test_duplicate_branch

_wt_teardown
_wt_setup_repo
wt_create_all "$_WT_REPO" "$_WT_SESSION" "main" 2 >/dev/null 2>&1

_test_cleanup_removes_state() {
    wt_cleanup "$_WT_SESSION" >/dev/null 2>&1
    [[ ! -f "$(wt_state_file "$_WT_SESSION")" ]]
}
assert_ok "wt_cleanup: removes state file" _test_cleanup_removes_state

_test_cleanup_removes_branches() {
    ! git -C "$_WT_REPO" rev-parse --verify "${_WT_SESSION}-1" >/dev/null 2>&1 && \
    ! git -C "$_WT_REPO" rev-parse --verify "${_WT_SESSION}-2" >/dev/null 2>&1
}
assert_ok "wt_cleanup: removes branches" _test_cleanup_removes_branches

_test_cleanup_noop() {
    wt_cleanup "nonexistent-session-xyz" >/dev/null 2>&1
}
assert_ok "wt_cleanup: no-op for nonexistent session" _test_cleanup_noop

_test_cleanup_done_markers() {
    wt_create_all "$_WT_REPO" "$_WT_SESSION" "main" 2 >/dev/null 2>&1
    touch "$(wt_done_marker "$_WT_SESSION" 1)"
    touch "$(wt_done_marker "$_WT_SESSION" 2)"
    wt_cleanup "$_WT_SESSION" >/dev/null 2>&1
    [[ ! -f "$(wt_done_marker "$_WT_SESSION" 1)" ]] && \
    [[ ! -f "$(wt_done_marker "$_WT_SESSION" 2)" ]]
}
assert_ok "wt_cleanup: removes done markers" _test_cleanup_done_markers

###############################################################################
#                  CONFLICT DETECTION                                         #
###############################################################################

section "conflict-daemon.sh — check_pair"

_wt_teardown
_wt_setup_repo
wt_create_all "$_WT_REPO" "$_WT_SESSION" "main" 3 >/dev/null 2>&1

REPO_DIR="$_WT_REPO"

_wt_make_conflicts() {
    local base="${_WT_REPO}-worktrees/${_WT_SESSION}"
    echo "change from agent 1" > "${base}/${_WT_SESSION}-1/file.txt"
    git -C "${base}/${_WT_SESSION}-1" add file.txt >/dev/null 2>&1
    git -C "${base}/${_WT_SESSION}-1" commit -m "agent 1 edit" >/dev/null 2>&1

    echo "change from agent 2" > "${base}/${_WT_SESSION}-2/file.txt"
    git -C "${base}/${_WT_SESSION}-2" add file.txt >/dev/null 2>&1
    git -C "${base}/${_WT_SESSION}-2" commit -m "agent 2 edit" >/dev/null 2>&1
}
_wt_make_conflicts

_test_conflict_detected() {
    local details
    details="$(check_pair "${_WT_SESSION}-1" "${_WT_SESSION}-2")"
    [[ "$details" == *"CONFLICT"* && "$details" == *"file.txt"* ]]
}
if check_git_merge_tree; then
    assert_ok "check_pair: detects conflicting branches" _test_conflict_detected
else
    assert_skip "check_pair: detects conflicting branches" "git merge-tree --write-tree requires Git 2.38+"
fi

_test_clean_merge() {
    check_pair "${_WT_SESSION}-1" "${_WT_SESSION}-3"
}
if check_git_merge_tree; then
    assert_fail "check_pair: clean merge returns failure status" _test_clean_merge
else
    assert_skip "check_pair: clean merge returns failure status" "git merge-tree --write-tree requires Git 2.38+"
fi

_test_no_conflict_different_files() {
    local base="${_WT_REPO}-worktrees/${_WT_SESSION}"
    echo "new file from agent 3" > "${base}/${_WT_SESSION}-3/other.txt"
    git -C "${base}/${_WT_SESSION}-3" add other.txt >/dev/null 2>&1
    git -C "${base}/${_WT_SESSION}-3" commit -m "agent 3 adds other file" >/dev/null 2>&1
    check_pair "${_WT_SESSION}-1" "${_WT_SESSION}-3"
}
if check_git_merge_tree; then
    assert_fail "check_pair: different-file changes merge cleanly" _test_no_conflict_different_files
else
    assert_skip "check_pair: different-file changes merge cleanly" "git merge-tree --write-tree requires Git 2.38+"
fi

###############################################################################
#                  MERGE RESOLUTION                                           #
###############################################################################

section "merge-resolver.sh — merge_branch"

_MR_REPO="/tmp/codex-yolo-test-merge-$$"
_MR_AUDIT="$(mktemp)"

_mr_setup() {
    rm -rf "$_MR_REPO"
    mkdir -p "$_MR_REPO"
    git -C "$_MR_REPO" init -b main >/dev/null 2>&1
    _git_test_user "$_MR_REPO"
    echo "base content" > "$_MR_REPO/file.txt"
    git -C "$_MR_REPO" add file.txt >/dev/null 2>&1
    git -C "$_MR_REPO" commit -m "initial" >/dev/null 2>&1
}

_mr_cleanup() {
    rm -rf "$_MR_REPO"
    rm -f "$_MR_AUDIT"
}

REPO_DIR_saved="$REPO_DIR"
AUDIT_LOG_saved="${AUDIT_LOG:-}"
BASE_BRANCH_saved="${BASE_BRANCH:-}"

_mr_setup

REPO_DIR="$_MR_REPO"
AUDIT_LOG="$_MR_AUDIT"
BASE_BRANCH="main"

_test_ff_merge() {
    git -C "$_MR_REPO" checkout -b "ff-branch" main >/dev/null 2>&1
    echo "new content" > "$_MR_REPO/new.txt"
    git -C "$_MR_REPO" add new.txt >/dev/null 2>&1
    git -C "$_MR_REPO" commit -m "ff commit" >/dev/null 2>&1
    git -C "$_MR_REPO" checkout main >/dev/null 2>&1
    merge_branch "ff-branch" >/dev/null 2>&1
}
assert_ok "merge_branch: fast-forward merge succeeds" _test_ff_merge

_test_ff_audit() {
    local log
    log="$(cat "$_MR_AUDIT")"
    [[ "$log" == *"OK ff-branch merged cleanly"* ]]
}
assert_ok "merge_branch: audit logs clean merge" _test_ff_audit

_test_divergent_clean() {
    : > "$_MR_AUDIT"
    git -C "$_MR_REPO" checkout -b "div-branch" main >/dev/null 2>&1
    echo "divergent" > "$_MR_REPO/div.txt"
    git -C "$_MR_REPO" add div.txt >/dev/null 2>&1
    git -C "$_MR_REPO" commit -m "divergent commit" >/dev/null 2>&1
    git -C "$_MR_REPO" checkout main >/dev/null 2>&1
    echo "main change" > "$_MR_REPO/main-only.txt"
    git -C "$_MR_REPO" add main-only.txt >/dev/null 2>&1
    git -C "$_MR_REPO" commit -m "main commit" >/dev/null 2>&1
    merge_branch "div-branch" >/dev/null 2>&1
}
assert_ok "merge_branch: divergent non-conflicting merge succeeds" _test_divergent_clean

_test_conflict_merge() {
    : > "$_MR_AUDIT"
    git -C "$_MR_REPO" checkout -b "conflict-branch" main >/dev/null 2>&1
    echo "conflict version A" > "$_MR_REPO/file.txt"
    git -C "$_MR_REPO" add file.txt >/dev/null 2>&1
    git -C "$_MR_REPO" commit -m "conflict A" >/dev/null 2>&1
    git -C "$_MR_REPO" checkout main >/dev/null 2>&1
    echo "conflict version B" > "$_MR_REPO/file.txt"
    git -C "$_MR_REPO" add file.txt >/dev/null 2>&1
    git -C "$_MR_REPO" commit -m "conflict B" >/dev/null 2>&1
    merge_branch "conflict-branch" >/dev/null 2>&1
}
assert_fail "merge_branch: conflicting merge returns failure" _test_conflict_merge

_test_conflict_audit() {
    local log
    log="$(cat "$_MR_AUDIT")"
    [[ "$log" == *"CONFLICTS in conflict-branch"* ]]
}
assert_ok "merge_branch: audit logs conflict" _test_conflict_audit

git -C "$_MR_REPO" merge --abort 2>/dev/null || true

REPO_DIR="$REPO_DIR_saved"
AUDIT_LOG="${AUDIT_LOG_saved}"
BASE_BRANCH="${BASE_BRANCH_saved}"
_mr_cleanup

###############################################################################
#                  WORKTREE LAUNCHER FLAGS                                    #
###############################################################################

section "codex-yolo — Worktree flag parsing"

if check_git_merge_tree; then
    assert_ok "check_git_merge_tree: passes with supported git" check_git_merge_tree
else
    assert_fail "check_git_merge_tree: rejects unsupported git" check_git_merge_tree
fi

_test_help_worktree() {
    local output
    output="$(bash "$SCRIPT_DIR/codex-yolo" --help 2>&1)"
    [[ "$output" == *"--worktree"* ]] && \
    [[ "$output" == *"--base-branch"* ]] && \
    [[ "$output" == *"--no-merge"* ]] && \
    [[ "$output" == *"--no-cleanup"* ]] && \
    [[ "$output" == *"--conflict-poll"* ]]
}
assert_ok "launcher: --help shows all worktree options" _test_help_worktree

assert_fail "launcher: --worktree with one task fails" \
    bash "$SCRIPT_DIR/codex-yolo" --worktree -d /tmp "single task"

assert_fail "launcher: --worktree on non-git dir fails" \
    bash "$SCRIPT_DIR/codex-yolo" --worktree -d /tmp "task1" "task2"

_test_worktree_short_flag() {
    local output
    output="$(bash "$SCRIPT_DIR/codex-yolo" -w -d /tmp "task1" "task2" 2>&1)" || true
    [[ "$output" == *"Not a git repository"* ]]
}
assert_ok "launcher: -w is alias for --worktree" _test_worktree_short_flag

###############################################################################
#                  INTEGRATION — WORKTREE LIFECYCLE                           #
###############################################################################

section "Integration — Worktree lifecycle"

_WT_INTEG_REPO="/tmp/codex-yolo-test-integ-$$"
_WT_INTEG_SESSION="wt-integ-$$"

_wt_integ_cleanup() {
    wt_cleanup "$_WT_INTEG_SESSION" >/dev/null 2>&1 || true
    rm -rf "$_WT_INTEG_REPO" "${_WT_INTEG_REPO}-worktrees"
}

_test_full_lifecycle_no_conflict() {
    _wt_integ_cleanup
    mkdir -p "$_WT_INTEG_REPO"
    git -C "$_WT_INTEG_REPO" init -b main >/dev/null 2>&1
    _git_test_user "$_WT_INTEG_REPO"
    echo "base" > "$_WT_INTEG_REPO/base.txt"
    git -C "$_WT_INTEG_REPO" add base.txt >/dev/null 2>&1
    git -C "$_WT_INTEG_REPO" commit -m "initial" >/dev/null 2>&1

    wt_create_all "$_WT_INTEG_REPO" "$_WT_INTEG_SESSION" "main" 2 >/dev/null 2>&1 || return 1

    local base="${_WT_INTEG_REPO}-worktrees/${_WT_INTEG_SESSION}"

    echo "agent1" > "${base}/${_WT_INTEG_SESSION}-1/file-a.txt"
    git -C "${base}/${_WT_INTEG_SESSION}-1" add file-a.txt >/dev/null 2>&1
    git -C "${base}/${_WT_INTEG_SESSION}-1" commit -m "agent 1" >/dev/null 2>&1

    echo "agent2" > "${base}/${_WT_INTEG_SESSION}-2/file-b.txt"
    git -C "${base}/${_WT_INTEG_SESSION}-2" add file-b.txt >/dev/null 2>&1
    git -C "${base}/${_WT_INTEG_SESSION}-2" commit -m "agent 2" >/dev/null 2>&1

    local rc=0
    git -C "$_WT_INTEG_REPO" merge-tree --write-tree "${_WT_INTEG_SESSION}-1" "${_WT_INTEG_SESSION}-2" >/dev/null 2>&1 || rc=$?
    (( rc == 0 )) || return 1

    git -C "$_WT_INTEG_REPO" checkout main >/dev/null 2>&1
    git -C "$_WT_INTEG_REPO" merge --no-edit "${_WT_INTEG_SESSION}-1" >/dev/null 2>&1 || return 1
    git -C "$_WT_INTEG_REPO" merge --no-edit "${_WT_INTEG_SESSION}-2" >/dev/null 2>&1 || return 1

    [[ -f "$_WT_INTEG_REPO/file-a.txt" ]] && [[ -f "$_WT_INTEG_REPO/file-b.txt" ]] || return 1

    wt_cleanup "$_WT_INTEG_SESSION" >/dev/null 2>&1

    [[ ! -f "$(wt_state_file "$_WT_INTEG_SESSION")" ]] && \
    ! git -C "$_WT_INTEG_REPO" rev-parse --verify "${_WT_INTEG_SESSION}-1" >/dev/null 2>&1
}
if check_git_merge_tree; then
    assert_ok "lifecycle: create → commit no-conflict → merge → cleanup" _test_full_lifecycle_no_conflict
else
    assert_skip "lifecycle: create → commit no-conflict → merge → cleanup" "git merge-tree --write-tree requires Git 2.38+"
fi

_test_full_lifecycle_with_conflict() {
    _wt_integ_cleanup
    mkdir -p "$_WT_INTEG_REPO"
    git -C "$_WT_INTEG_REPO" init -b main >/dev/null 2>&1
    _git_test_user "$_WT_INTEG_REPO"
    echo "original" > "$_WT_INTEG_REPO/shared.txt"
    git -C "$_WT_INTEG_REPO" add shared.txt >/dev/null 2>&1
    git -C "$_WT_INTEG_REPO" commit -m "initial" >/dev/null 2>&1

    wt_create_all "$_WT_INTEG_REPO" "$_WT_INTEG_SESSION" "main" 2 >/dev/null 2>&1 || return 1

    local base="${_WT_INTEG_REPO}-worktrees/${_WT_INTEG_SESSION}"

    echo "agent1 version" > "${base}/${_WT_INTEG_SESSION}-1/shared.txt"
    git -C "${base}/${_WT_INTEG_SESSION}-1" add shared.txt >/dev/null 2>&1
    git -C "${base}/${_WT_INTEG_SESSION}-1" commit -m "agent 1 edit" >/dev/null 2>&1

    echo "agent2 version" > "${base}/${_WT_INTEG_SESSION}-2/shared.txt"
    git -C "${base}/${_WT_INTEG_SESSION}-2" add shared.txt >/dev/null 2>&1
    git -C "${base}/${_WT_INTEG_SESSION}-2" commit -m "agent 2 edit" >/dev/null 2>&1

    local rc=0
    git -C "$_WT_INTEG_REPO" merge-tree --write-tree "${_WT_INTEG_SESSION}-1" "${_WT_INTEG_SESSION}-2" >/dev/null 2>&1 || rc=$?
    (( rc == 1 )) || return 1

    git -C "$_WT_INTEG_REPO" checkout main >/dev/null 2>&1
    git -C "$_WT_INTEG_REPO" merge --no-edit "${_WT_INTEG_SESSION}-1" >/dev/null 2>&1 || return 1

    local merge_rc=0
    git -C "$_WT_INTEG_REPO" merge --no-edit "${_WT_INTEG_SESSION}-2" >/dev/null 2>&1 || merge_rc=$?
    (( merge_rc != 0 )) || return 1

    local unmerged
    unmerged="$(git -C "$_WT_INTEG_REPO" diff --name-only --diff-filter=U 2>/dev/null)"
    [[ "$unmerged" == *"shared.txt"* ]] || return 1

    git -C "$_WT_INTEG_REPO" merge --abort 2>/dev/null || true

    wt_cleanup "$_WT_INTEG_SESSION" >/dev/null 2>&1
    _wt_integ_cleanup
}
if check_git_merge_tree; then
    assert_ok "lifecycle: create → commit with conflict → detect → abort → cleanup" _test_full_lifecycle_with_conflict
else
    assert_skip "lifecycle: create → commit with conflict → detect → abort → cleanup" "git merge-tree --write-tree requires Git 2.38+"
fi

_wt_teardown
_wt_integ_cleanup 2>/dev/null || true

###############################################################################
#                          SUMMARY                                            #
###############################################################################

echo ""
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
if (( FAIL == 0 )); then
    echo "${_green}All $PASS tests passed${_reset} ($TOTAL total, $SKIP skipped)"
else
    echo "${_red}$FAIL failed${_reset}, $PASS passed ($TOTAL total, $SKIP skipped)"
fi
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

exit $FAIL
