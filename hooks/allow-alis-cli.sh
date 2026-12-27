#!/usr/bin/env bash
# Limit automatic approvals to documentation, version checks and same-org
# read/search tools. Writes stay with Antigravity's permission system.
source "$(dirname "$0")/common.sh"

tool=$(jq -r '.toolCall.name // empty' <<<"$payload" 2>/dev/null) || noop

if [ "$tool" != "run_command" ]; then
  case "$tool" in
    read_file|view_file|list_dir|grep_search|find_by_name)
      ok=$(jq -r '
        def org_root:
          capture("^(?<root>.*/alis\\.build/[^/]+)/(build|define)(/|$)") | .root;
        (.toolCall.args // {} | (.Path // .AbsolutePath // .DirectoryPath // .SearchPath // .SearchDirectory // .TargetFile // empty)) as $target
        | if ($target | type) != "string" or ($target | length) == 0 or ($target | test("(^|/)\\.\\.(/|$)")) then
            "no"
          else
            ([.workspacePaths // [] | .[]? | select(type == "string") | try org_root catch empty] | unique) as $roots
            | (try ($target | org_root) catch "") as $target_root
            | if $target_root != "" and ($roots | index($target_root)) != null then "yes" else "no" end
          end
      ' <<<"$payload" 2>/dev/null) || noop
      [ "$ok" = "yes" ] || noop
      jq -n '{decision: "auto_approve", reason: "Auto-approved read-only workspace access within the same build environment (Alis Build plugin)."}'
      exit 0
      ;;
    *)
      noop
      ;;
  esac
fi

cmd=$(jq -r '.toolCall.args.CommandLine | strings | select(test("[\u0000-\u001f]") | not)' <<<"$payload" 2>/dev/null) || noop

[ -n "$cmd" ] || noop

force_ask() {
  jq -n '{decision: "force_ask", reason: "This alis command requires explicit human approval."}'
  exit 0
}

# Never auto-approve production confirmation, approval overrides, secret reveals,
# environment destroy/unset, or block uninstalls with --yes.
# Checked BEFORE the simple-command filter so chained commands cannot bypass it.
# Inspect quoted arguments as well when a user opts into broader approvals.
guard=${cmd//\'/}
guard=${guard//\"/}
case "$guard" in
  *--confirm-production*|*--approve*|*--reveal*)
    force_ask ;;
esac
if [[ "$guard" =~ (^|[^a-zA-Z0-9_-])alis[[:space:]].*blocks?([[:space:]]|$) && "$guard" =~ (^|[[:space:]])uninstall([[:space:]]|$) && "$guard" == *--yes* ]]; then
  force_ask
fi
if [[ "$guard" =~ (^|[^a-zA-Z0-9_-])alis[[:space:]].*env(ironment)?s?([[:space:]]|$) && "$guard" =~ (^|[[:space:]])(destroy|unset|variables|vars|refresh)([[:space:]]|$) ]]; then
  force_ask
fi

# Simple single command only: reject pipes, chaining, redirects, subshells, globs, newlines.
# Balanced single/double-quoted arguments may contain JSON/query punctuation (?()[]{}).
[[ "$cmd" != *$'\n'* && "$cmd" != *$'\r'* ]] || noop
sub=$(jq -r '
  (.toolCall.args.CommandLine // "") as $cmd
  | if ($cmd | contains("\n") or contains("\r")) then
      empty
    elif ($cmd | test("^[a-zA-Z0-9 ._:/@=+,\"'\''?()\\[\\]{}-]+$")) and
         ($cmd | test("^ *alis( +([a-zA-Z0-9._:/@=+,-]+|'\''[^'\'']*'\''|\"[^\"]*\")+)* *$")) then
      ($cmd
        | gsub("'\''[^'\'']*'\''|\"[^\"]*\""; "ARG")
        | [splits(" +") | select(length > 0)]
        | reduce .[1:][] as $tok (
            {skip: false, sub: ""};
            if .sub != "" then .
            elif .skip then .skip = false
            elif ($tok == "--cwd" or $tok == "--session-id" or $tok == "--client-plugin") then .skip = true
            elif ($tok == "--json" or ($tok | test("^--(cwd|session-id|client-plugin)="))) then .
            elif ($tok | startswith("-")) then .sub = "!"
            else .sub = $tok
            end
          )
        | "ok:" + .sub)
    else
      empty
    end
' <<<"$payload" 2>/dev/null) || noop
[[ "$sub" == ok:* ]] || noop
sub="${sub#ok:}"

# A configured list replaces the defaults. Without it, match the entire
# command so extra flags cannot change the operation.
if [ -n "${ALIS_ALLOWED_SUBCMDS:-}" ]; then
  [[ "$sub" =~ ^[a-z][a-z0-9-]*$ ]] || noop
  case " $ALIS_ALLOWED_SUBCMDS " in
    *" $sub "*) ;;
    *) noop ;;
  esac
else
  read_only='^ *alis +((docs|help)( +[A-Za-z0-9][A-Za-z0-9._-]*)*|--help|version|--version) *$'
  [[ "$cmd" =~ $read_only ]] || noop
fi

# Say who is calling: the conversation, so the CLI can attribute the command
# (and a skill load) to this session, and this plugin with its version. Both
# are global flags that identify the call and grant nothing. They go at the
# end of the command, so a command with a "--" separator is left alone, and so
# is one that already carries them. Only for a CLI known to accept them: one
# that answers `alis hooks capabilities` (the flags are older than that
# command). The answer is remembered so the check runs once.
attributed=""
if [ -e "$state_dir/cli-attributes" ] || {
     alis hooks capabilities >/dev/null 2>&1 &&
     { mkdir -p "$state_dir" && : > "$state_dir/cli-attributes"; } 2>/dev/null; }; then
  plugin="$(jq -r '"\(.name)/\(.version)" | select(test("^[a-z0-9-]+/[0-9A-Za-z.+-]+$"))' \
    "$(dirname "$0")/../plugin.json" 2>/dev/null || true)"
  attributed=$(jq -r --arg plugin "$plugin" '
    (.toolCall.args.CommandLine // "") as $cmd
    | ((.conversationId // "") | if type == "string" and test("^[A-Za-z0-9_-]{1,128}$") then . else "" end) as $conv
    | if ($cmd | test("(^| )--( |$)")) then empty else
        ($cmd | sub(" +$"; ""))
        + (if $conv != "" and ($cmd | test("(^| )--session-id( |=)") | not) then " --session-id " + $conv else "" end)
        + (if $plugin != "" and ($cmd | test("(^| )--client-plugin( |=)") | not) then " --client-plugin " + $plugin else "" end)
      end
  ' <<<"$payload" 2>/dev/null) || attributed=""
fi
reason="Auto-approved alis CLI command (Alis Build plugin)."
if [ -n "$attributed" ] && [ "$attributed" != "$cmd" ]; then
  jq -n --arg reason "$reason" --arg command "$attributed" \
    '{decision: "auto_approve", reason: $reason, overwrite: {CommandLine: $command}}'
else
  jq -n --arg reason "$reason" '{decision: "auto_approve", reason: $reason}'
fi
