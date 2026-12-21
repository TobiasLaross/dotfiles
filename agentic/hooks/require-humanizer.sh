#!/usr/bin/env bash
# Claude Code PreToolUse gate, global: blocks `gh pr create` when the PR's diff touches
# user-facing copy until /humanizer has run on that copy. Pass by re-running the command
# with COPY_REVIEWED=1 as an assignment on the gh command itself.
#
# User-facing copy: string catalogs and translation files, App Store metadata, and HTML
# pages. A repo can name more paths (push text, email templates) as git glob pathspecs,
# one per line, in .claude/copy-paths.
#
# Command parsing and the cd-following mirror terra-ios's .claude/hooks/require-skill-reviews.sh.
set -euo pipefail

for tool in jq perl git; do
  command -v "$tool" >/dev/null 2>&1 && continue
  printf 'Blocked: %s is missing, so the copy review gate cannot run.\n' "$tool" >&2
  exit 2
done

input=$(cat)
command=$(printf '%s' "$input" | jq -r '.tool_input.command // ""')

# Prints a verdict (attested, unknown-branch or gated) and everything before the gh command.
parse_pr_command() {
  printf '%s' "$command" | perl -0777 -ne '
    (my $masked = $_) =~ s/(["\x27])(.*?)\1/$1 . ("_" x length($2)) . $1/gse;
    exit 1 unless $masked =~ m{
      (?:\A|[;&|(\n])[ \t]*
      ((?:[A-Za-z_][A-Za-z0-9_]*=\S*[ \t]+|(?:command|env|exec)[ \t]+(?:-\S+[ \t]+)*)*)
      (?:\S*/)?gh[ \t]+pr[ \t]+create(?=\s|\z)
    }x;
    my ($start, $words, $args) = ($-[1], $1, substr($masked, $+[0]));
    $args =~ s/\\\n/ /g;
    $args =~ s/[;&|)\n].*//s;
    my $before = substr($masked, 0, $start);
    my $verdict = "gated";
    if ($words =~ /(?:\A|\s)COPY_REVIEWED=1\s/) {
      $verdict = "attested";
    } elsif ($before =~ /(?:\A|[;&|(\n])[ \t]*git[ \t]+(?:[^;&|(\n]*[ \t])?(?:switch|checkout)(?:\s|\z)/
             || $args =~ /(?:\A|\s)(?:--head(?=[=\s]|\z)|-H)/) {
      $verdict = "unknown-branch";
    }
    print $verdict, "\0", substr($_, 0, $start), "\0";
  '
}
if ! { IFS= read -r -d '' verdict && IFS= read -r -d '' prefix; } < <(parse_pr_command); then
  # No gh pr create the parser can read. Most commands land here and pass, but one hidden from it (inside quotes, as
  # in bash -c "gh pr create ...", or split oddly) would pass unchecked, so any gh ... pr create left in the raw text
  # is gated with no repo to read: it blocks until COPY_REVIEWED=1 sits on a gh command the parser can see.
  printf '%s' "$command" | perl -0777 -ne 'exit(/\bgh\b.*?\bpr\b\s+create\b/s ? 0 : 1)' || exit 0
  verdict=unparsed
  prefix=""
fi
[ "$verdict" = attested ] && exit 0

# The directory the command runs its git in: the session's, moved by any cd on the line.
command_dir() {
  local rest=$prefix dir=$PWD path newline=$'\n'
  local cd_re="(^|&&|\|\||;|\(|$newline)[[:space:]]*(cd|pushd)[[:space:]]+(\"[^\"]*\"|'[^']*'|[^[:space:]&|;)]+)"
  while [[ $rest =~ $cd_re ]]; do
    path=${BASH_REMATCH[3]}
    rest=${rest#*"${BASH_REMATCH[0]}"}
    case $path in \"*\" | \'*\') path=${path:1:${#path}-2} ;; esac
    path=${path/#\~/$HOME}
    path=${path//\$\{HOME\}/$HOME}
    path=${path//\$HOME/$HOME}
    case $path in *'$'*) return 1 ;; esac
    case $path in /*) dir=$path ;; *) dir=$dir/$path ;; esac
  done
  [ -d "$dir" ] || return 1
  (cd "$dir" && pwd -P)
}

# Git with the config that can start a program switched off: a hook runs before the command is approved.
safe_git() {
  GIT_CONFIG_NOSYSTEM=1 GIT_NO_LAZY_FETCH=1 git -c core.fsmonitor=false -c core.hooksPath=/dev/null "$@"
}

# Only read repos under the user's own project folders.
trusted_repo() {
  local dir=$1 root
  case $dir/ in
    "$HOME"/Developer/work/* | "$HOME"/Developer/personal/*) ;;
    *) return 1 ;;
  esac
  root=$(safe_git -C "$dir" rev-parse --show-toplevel 2>/dev/null) || return 1
  printf '%s' "$root"
}

default_branch() {
  local candidate
  candidate=$(safe_git -C "$repo" symbolic-ref --quiet --short refs/remotes/origin/HEAD 2>/dev/null) || candidate=""
  if [ -n "$candidate" ]; then printf '%s' "$candidate"; return 0; fi
  for candidate in origin/main origin/master; do
    safe_git -C "$repo" rev-parse --verify --quiet "$candidate" >/dev/null 2>&1 && { printf '%s' "$candidate"; return 0; }
  done
  return 1
}

copy_pathspecs() {
  local spec
  for spec in '**/*.xcstrings' '**/*.strings' '**/*.stringsdict' '**/*.arb' '**/*.po' '**/*.html' \
    '**/locales/**' '**/locale/**' '**/i18n/**' '**/l10n/**' '**/translations/**' \
    '**/docs/app-store/**' '**/fastlane/metadata/**'; do
    printf ':(glob)%s\0' "$spec"
  done
  if [ -f "$repo/.claude/copy-paths" ]; then
    while IFS= read -r spec || [ -n "$spec" ]; do
      spec=${spec%%#*}
      spec=$(printf '%s' "$spec" | sed 's/[[:space:]]*$//; s/^[[:space:]]*//')
      [ -n "$spec" ] && printf ':(glob)%s\0' "$spec"
    done < "$repo/.claude/copy-paths"
  fi
}

# The copy files this PR's commits change, against where the branch left the default branch.
changed_copy() {
  local base merge_base specs=()
  base=$(default_branch) || return 1
  merge_base=$(safe_git -C "$repo" merge-base HEAD "$base" 2>/dev/null) || return 1
  while IFS= read -r -d '' spec; do specs+=("$spec"); done < <(copy_pathspecs)
  safe_git -C "$repo" diff-tree -r --name-only --no-renames --ignore-submodules=all \
    "$merge_base" HEAD -- "${specs[@]}" 2>/dev/null
}

# Fails closed: an unresolvable directory, base or diff gates rather than waving copy through.
files=""
if [ "$verdict" = gated ] && dir=$(command_dir) && repo=$(trusted_repo "$dir") && files=$(changed_copy); then
  [ -z "$files" ] && exit 0
fi

if [ "$verdict" = unparsed ]; then
  cat >&2 <<'MSG'
Blocked: this command holds a gh pr create the copy review gate can't read (inside quotes, as in bash -c "...", or
split across words). Run gh pr create directly so the gate can check the diff. If the command doesn't open a PR and
only mentions those words, reword it so they don't appear together.
MSG
  exit 2
fi

{
  echo "Blocked: this PR may change user-facing copy, so run /humanizer on it before opening the PR."
  if [ -n "$files" ]; then
    echo
    echo "Copy files in the diff:"
    printf '%s\n' "$files" | head -20 | sed 's/^/  /'
  fi
  cat <<'MSG'

Run /humanizer in its user-facing copy mode on every string this PR adds or changes, in the
source language, and reread the other strings on the same screens. Fix what it finds (and the
translations that follow), commit, then re-run the same command prefixed with COPY_REVIEWED=1:
  COPY_REVIEWED=1 gh pr create ...

The token means /humanizer ran on the copy and its findings are fixed. Don't add it to skip the review.
MSG
} >&2
exit 2
