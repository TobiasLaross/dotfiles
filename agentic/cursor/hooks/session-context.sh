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

context+='<output_style>
These rules override any earlier instruction to give progress updates or narrate work between tool calls.
- Do not write text between tool calls. No "I will now...", "Let me check...", "Found X, next Y" notes. Work silently.
- Write text only when the work is done, or when you are blocked and need the user. Then lead with the result.
- Never describe the process of an analysis. Give its output: the finding, the decision needed, or what changed.
</output_style>'

jq -n --arg ctx "$context" '{additional_context: $ctx}'
