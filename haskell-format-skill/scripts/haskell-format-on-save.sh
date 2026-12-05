#!/usr/bin/env bash
# On-save hook: format Haskell source (.hs/.lhs/.hsig) in place after it is written.
#
# Supports hook stdin payloads from Claude Code, Codex (including apply_patch), Cursor
# (afterFileEdit), Grok Build, and Antigravity (PostToolUse).
#
# Formatter is chosen by walking up from the file: a fourmolu/stylish config selects that tool,
# otherwise the first of fourmolu -> ormolu -> stylish-haskell found on PATH is used. All three
# accept `-i` for in-place editing. Always exits 0 so it never blocks an edit.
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

hash_file() {
  if command -v shasum >/dev/null 2>&1; then
    shasum "$1" 2>/dev/null | awk '{print $1}'
  elif command -v sha256sum >/dev/null 2>&1; then
    sha256sum "$1" 2>/dev/null | awk '{print $1}'
  else
    cksum "$1" 2>/dev/null | awk '{print $1 ":" $2}'
  fi
}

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

choose_formatter() {
  local fpath="$1"
  local dir fmt=""
  dir="$(cd "$(dirname "$fpath")" && pwd)"
  while :; do
    if { [ -f "$dir/fourmolu.yaml" ] || [ -f "$dir/.fourmolu.yaml" ]; } && command -v fourmolu >/dev/null 2>&1; then
      fmt="fourmolu"; break
    fi
    if [ -f "$dir/.stylish-haskell.yaml" ] && command -v stylish-haskell >/dev/null 2>&1; then
      fmt="stylish-haskell"; break
    fi
    [ "$dir" = "/" ] && break
    dir="$(dirname "$dir")"
  done
  if [ -z "$fmt" ]; then
    for candidate in fourmolu ormolu stylish-haskell; do
      command -v "$candidate" >/dev/null 2>&1 && { fmt="$candidate"; break; }
    done
  fi
  printf '%s' "$fmt"
}

messages=""
while IFS= read -r file; do
  [ -n "$file" ] || continue
  case "$file" in
    /*) ;;
    *) [ -n "$cwd" ] && file="$cwd/$file" ;;
  esac
  [ -f "$file" ] || continue
  case "$(basename "$file")" in
    *.hs | *.lhs | *.hsig ) ;;
    * ) continue ;;
  esac

  fmt="$(choose_formatter "$file")"
  [ -n "$fmt" ] || continue

  b="$(hash_file "$file")"
  "$fmt" -i "$file" >/dev/null 2>&1 || true
  a="$(hash_file "$file")"
  if [ "$b" != "$a" ]; then
    msg="$file was reformatted by $fmt on disk; re-read before further edits."
    if [ -n "$messages" ]; then
      messages="$messages $msg"
    else
      messages="$msg"
    fi
  fi
done <<EOF
$files_raw
EOF

if [ "$client_kind" = "antigravity" ] || [ "$client_kind" = "cursor" ]; then
  printf '{}\n'
elif [ -n "$messages" ]; then
  jq -nc --arg ctx "$messages" '{hookSpecificOutput:{hookEventName:"PostToolUse",additionalContext:$ctx}}'
fi
exit 0
