#!/usr/bin/env bash
# PreToolUse hook for Bash.
#
# Permission rules match on a command *prefix*, so `bin/rails db:drop` is caught
# by a deny rule but `RAILS_ENV=x bin/rails db:drop` is not — the prefix is the
# variable assignment. This hook matches anywhere in the command string, which
# closes that gap for the handful of commands that are actually destructive here.
set -uo pipefail

payload=$(cat)
cmd=$(printf '%s' "$payload" | jq -r '.tool_input.command // empty')

[ -z "$cmd" ] && exit 0

# grep matches line by line, so join continued lines the way the shell does: it
# removes a trailing backslash together with its newline. A comment is not
# continued, so a line that has one loses its backslash first and stays separate.
cmd=$(printf '%s\n' "$cmd" | sed -E '/(^|[[:space:]])#/s/\\$//')
cmd=${cmd//\\$'\n'/}

deny() {
  jq -nc --arg reason "$1" '{
    hookSpecificOutput: {
      hookEventName: "PreToolUse",
      permissionDecision: "deny",
      permissionDecisionReason: $reason
    }
  }'
  exit 0
}

# Anything aimed at production.
if printf '%s' "$cmd" | grep -qE 'RAILS_ENV=["'"'"']?production'; then
  deny "Refusing to run a command with RAILS_ENV=production."
fi
if printf '%s' "$cmd" | grep -qE 'DATABASE_URL=[^ ]*production'; then
  deny "Refusing to run a command against a production DATABASE_URL."
fi

# Destructive database tasks. The development database in this workspace is not
# disposable; the test database is rebuilt explicitly by the migration workflow.
#
# Checked one command at a time: RAILS_ENV=test on one side of a `;` or `&&`
# says nothing about the db task on the other side. It only counts as an
# assignment in front of the command: in a comment or an argument it is just text.
#
# Only lines that name a db task enter the loop. It starts several processes per
# line, and a long heredoc would otherwise outlast the hook's timeout.
test_env_prefix='^[[:space:]]*(env[[:space:]]+)?([A-Za-z_][A-Za-z0-9_]*=[^[:space:]]*[[:space:]]+)*RAILS_ENV=["'"'"']?test["'"'"']?[[:space:]]'
parts=$(printf '%s\n' "$cmd" | tr ';&|' '\n\n\n')
while read -r part; do
  printf '%s' "$part" | grep -qE '(rails|rake).*db:(drop|reset|setup|purge|truncate_all|seed:replant|migrate:reset|schema:load)' || continue
  # The last RAILS_ENV wins, so that one has to be test too.
  last_env=$(printf '%s' "$part" | grep -oE 'RAILS_ENV=[^[:space:]]*' | tail -n 1)
  if ! printf '%s' "$part" | grep -qE "$test_env_prefix" ||
    ! printf '%s' "$last_env" | grep -qE '^RAILS_ENV=["'"'"']?test["'"'"']?$'; then
    deny "Refusing to run a destructive db task outside RAILS_ENV=test. If the test database really needs rebuilding, prefix that command itself with RAILS_ENV=test; otherwise ask the user first."
  fi
done < <(printf '%s\n' "$parts" | grep -F 'db:')

# Writes to secrets, over the Bash channel.
#
# protect-files.sh only sees Edit|Write, so `echo x > .env` and `cp .env /tmp`
# bypass it entirely. This mirrors that hook's path rules for the shell: the
# same allowlist (.env.sample, .env.example, *.key.sample), the same targets.
is_protected_path() {
  local p="$1" base
  p=${p//\"/}
  p=${p//\'/}
  base=${p##*/}

  case "$base" in
    .env.sample|.env.example|*.key.sample) return 1 ;;
  esac
  case "$base" in
    .env|.env.*|master.key|*.pem|*.key) return 0 ;;
  esac
  case "$p" in
    config/credentials/*|*/config/credentials/*) return 0 ;;
  esac
  return 1
}

secret_deny() {
  deny "Refusing to write or copy $1 from a shell command: it holds real credentials. Update .env.sample instead and tell the user which variable to set."
}

# Redirect targets: `> path`, `>> path`.
while read -r target; do
  [ -n "$target" ] && is_protected_path "$target" && secret_deny "$target"
done < <(printf '%s' "$cmd" | grep -oE '>>?[[:space:]]*[^[:space:];&|<>]+' | sed -E 's/^>>?[[:space:]]*//')

# Commands whose arguments are files they mutate — or, for cp/mv, exfiltrate.
if printf '%s' "$cmd" | grep -qE '(^|[;&|[:space:]])(rm|mv|cp|tee|truncate|install|ln|shred)([[:space:]]|$)' ||
  printf '%s' "$cmd" | grep -qE 'sed[[:space:]]+(-[a-zA-Z]+[[:space:]]+)*-i'; then
  set -f
  for tok in $cmd; do
    case "$tok" in -*) continue ;; esac
    is_protected_path "$tok" && secret_deny "$tok"
  done
  set +f
fi

# Committing and pushing are the user's to do, always.
#
# The pattern anchors on a command boundary (start of line, or after ; & | && `(`)
# and skips leading git flags, so `git -C dir commit`, `git -c k=v push` and
# `git add . && git commit` are all caught, while `git log --grep=commit` is not.
git_subcommand='(^|[;&|(][;&|]?)[[:space:]]*git[[:space:]]+((-[Cc][[:space:]]+[^[:space:]]+|--?[^[:space:]]+)[[:space:]]+)*'

if printf '%s' "$cmd" | grep -qE "${git_subcommand}commit\b"; then
  deny "Refusing to run git commit. Committing is the user's decision — describe the change and let them commit it."
fi
if printf '%s' "$cmd" | grep -qE "${git_subcommand}push\b"; then
  deny "Refusing to run git push. Publishing is the user's decision."
fi
if printf '%s' "$cmd" | grep -qE 'git[^|;&]*reset[^|;&]*--hard'; then
  deny "Refusing to run git reset --hard: it discards uncommitted work. Stash instead, or ask the user."
fi
if printf '%s' "$cmd" | grep -qE 'git[^|;&]*clean[^|;&]*-[a-z]*f'; then
  deny "Refusing to run git clean -f: it deletes untracked files. Ask the user first."
fi

# `git checkout -- <path>`, `git checkout .` and `git restore <path>` throw away
# working-tree changes exactly like reset --hard does, and so does naming a ref
# first (`git checkout develop -- <path>`, `git checkout develop <path>`).
# Switching branches (`git checkout develop`, `git checkout -b x`) is left alone:
# telling a branch name from a path needs the ref list, which a regex does not
# have. So `git checkout app/models/user.rb` is a known gap.
#
# path_word is a word no branch can be called: `.`, `..`, `./x`, `../x`, `:/`, `*.rb`.
# ref_and_path is two plain words in a row; the second is not a redirect or comment.
path_word="[\"']?(\.\.?(/[^[:space:];&|)]*)?[\"']?([[:space:]);&|]|$)|:|[^[:space:];&|]*\*)"
ref_and_path='((-q|--quiet)[[:space:]]+)?[^-#[:space:];&|<>()][^[:space:];&|<>()]*[[:space:]]+[^-#0-9[:space:];&|<>()]'
if printf '%s' "$cmd" | grep -qE "${git_subcommand}checkout[[:space:]]+(([^;&|]*[[:space:]])?(--[[:space:]]|${path_word})|${ref_and_path})"; then
  deny "Refusing to run git checkout on a path: it discards uncommitted changes in those files. Stash first, or ask the user."
fi
if printf '%s' "$cmd" | grep -qE "${git_subcommand}(checkout|switch)[[:space:]]+([^;&|]*[[:space:]])?(-[qdmt]*f[^[:space:];&|)]*|--force|--discard-changes)([[:space:]);&|]|$)"; then
  deny "Refusing to force a branch change: it discards uncommitted changes. Stash first, or ask the user."
fi
if printf '%s' "$cmd" | grep -qE "${git_subcommand}stash[[:space:]]+(drop|clear)\b"; then
  deny "Refusing to delete stashed work. Ask the user first."
fi
# Checked one command at a time, without comments: --staged on one command says
# nothing about the next one. On its own it only unstages; the content stays in
# the working tree.
while read -r part; do
  part=$(printf '%s' "$part" | sed -E 's/(^|[[:space:]])#.*//')
  printf '%s' "$part" | grep -qE "${git_subcommand}restore\b" || continue
  if ! printf '%s' "$part" | grep -qE '\-\-staged\b' ||
    printf '%s' "$part" | grep -qE '(\-\-worktree\b|[[:space:]]-W\b)'; then
    deny "Refusing to run git restore on the working tree: it discards uncommitted changes. Stash first, or ask the user. (git restore --staged, which only unstages, is allowed.)"
  fi
done < <(printf '%s\n' "$parts" | grep -F 'restore')

exit 0
