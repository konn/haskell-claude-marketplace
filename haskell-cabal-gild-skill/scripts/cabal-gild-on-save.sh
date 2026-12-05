#!/usr/bin/env bash
# On-save hook: keep cabal/project files formatted with cabal-gild.
#
# Supports hook stdin payloads from Claude Code, Codex (including apply_patch), Cursor
# (afterFileEdit), Grok Build, and Antigravity (PostToolUse).
#
# - `.cabal` / `cabal.project*` saved -> reformat that file with `cabal-gild --io`.
# - `.hs` / `.lhs` / `.hsig` saved    -> reformat the nearest enclosing `.cabal` ONLY if it uses a
#                                        `-- cabal-gild: discover` pragma (refresh discovered modules).
#
# Always exits 0 so it never blocks an edit.
set -u

input="$(cat)"
command -v jq >/dev/null 2>&1 || exit 0

client_kind="$(printf '%s' "$input" | jq -r '
  if (.toolCall != null or .hookEventName != null) then "antigravity"
  elif (.hook_event_name == "afterFileEdit") then "cursor"
  else "claude"
  end
' 2>/dev/null || echo "claude")"

finish_empty() {
  if [ "$client_kind" = "antigravity" ] || [ "$client_kind" = "cursor" ]; then
    printf '{}\n'
  fi
  exit 0
}

command -v cabal-gild >/dev/null 2>&1 || finish_empty

hash_file() {
  if command -v shasum >/dev/null 2>&1; then
    shasum "$1" 2>/dev/null | awk '{print $1}'
  elif command -v sha256sum >/dev/null 2>&1; then
    sha256sum "$1" 2>/dev/null | awk '{print $1}'
  else
    cksum "$1" 2>/dev/null | awk '{print $1 ":" $2}'
  fi
}

gild() { cabal-gild --io "$1" >/dev/null 2>&1 || true; }

cwd="$(printf '%s' "$input" | jq -r '.cwd // empty' 2>/dev/null || true)"

files_raw="$(printf '%s' "$input" | jq -r '
  [
    (
      .tool_input.file_path //
      .tool_input.path //
      .file_path //
      .toolCall.args.Path //
      .toolCall.args.TargetFile //
      .toolCall.args.path //
      .toolCall.args.file_path //
      empty
    ),
    (
      (.tool_input.patch // empty)
      | if type == "string" then
          split("\n")[]
          | capture("^\\*\\*\\* (?:Update File|Add File|Move to): (?<p>.+)$")?
          | .p
          | sub("^\\s+"; "")
          | sub("\\s+$"; "")
        else empty end
    )
  ]
  | map(select(type == "string" and length > 0))
  | unique[]
' 2>/dev/null || true)"

[ -n "$files_raw" ] || finish_empty

# Collect unique target files to format (deduplicating when a multi-file patch touches
# several .hs files in the same package).
targets=""
add_target() {
  local t="$1"
  case "
$targets
" in
    *"
$t
"*) return ;;
  esac
  if [ -n "$targets" ]; then
    targets="$targets
$t"
  else
    targets="$t"
  fi
}

while IFS= read -r file; do
  [ -n "$file" ] || continue
  case "$file" in
    /*) ;;
    *) [ -n "$cwd" ] && file="$cwd/$file" ;;
  esac
  [ -f "$file" ] || continue

  case "$(basename "$file")" in
    *.cabal | cabal.project | cabal.project.* )
      add_target "$file"
      ;;
    *.hs | *.lhs | *.hsig )
      dir="$(cd "$(dirname "$file")" && pwd)"
      while :; do
        if ls "$dir"/*.cabal >/dev/null 2>&1; then
          for c in "$dir"/*.cabal; do
            grep -Eq 'cabal-gild:[[:space:]]*discover' "$c" 2>/dev/null || continue
            add_target "$c"
          done
          break
        fi
        [ "$dir" = "/" ] && break
        dir="$(dirname "$dir")"
      done
      ;;
  esac
done <<EOF
$files_raw
EOF

[ -n "$targets" ] || finish_empty

changed_list=""
while IFS= read -r target; do
  [ -n "$target" ] || continue
  b="$(hash_file "$target")"
  gild "$target"
  a="$(hash_file "$target")"
  if [ "$b" != "$a" ]; then
    if [ -n "$changed_list" ]; then
      changed_list="$changed_list, $target"
    else
      changed_list="$target"
    fi
  fi
done <<EOF
$targets
EOF

if [ "$client_kind" = "antigravity" ] || [ "$client_kind" = "cursor" ]; then
  printf '{}\n'
elif [ -n "$changed_list" ]; then
  msg="cabal-gild reformatted $changed_list on disk; re-read before further edits."
  jq -nc --arg ctx "$msg" '{hookSpecificOutput:{hookEventName:"PostToolUse",additionalContext:$ctx}}'
fi
exit 0
