#!/bin/zsh
# Cursor has no file-based global instructions, so inject the same files opencode loads via `instructions`.

input=$(cat)

files=(~/.claude/CLAUDE.md ~/.claude/*.local.md(N))
for root in ${(f)"$(print -r -- "$input" | jq -r '.workspace_roots[]? // empty' 2>/dev/null)"}; do
	[[ -f "$root/AGENTS.local.md" ]] && files+=("$root/AGENTS.local.md")
done

context=""
for file in $files; do
	[[ -r "$file" ]] || continue
	context+="<global_instructions path=\"${file:A}\">"$'\n'"$(<"$file")"$'\n'"</global_instructions>"$'\n\n'
done

jq -n --arg ctx "$context" '{additional_context: $ctx}'
