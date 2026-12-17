#!/usr/bin/env bash
# Self-check for why.sh. Run: bash test.sh
# shellcheck disable=SC2088 # the ~ lines are fake screen text, not paths
set -u
cd "$(dirname "$0")" && source ./why.sh
unset TMUX REX_BLOCK
claude() { got=$1; }
fail() { echo "FAIL: $1" >&2; exit 1; }

# Ghostty dump: only the last command and its output reach Claude; the dump and its dir go away.
d=$(mktemp -d "${TMPDIR:-/tmp}/why.XXXXXX") f=$d/screen.txt
printf '%s\n' '~/x (main) $ ls' 'a b' '~/x (main) $ cat /nope' \
  'cat: /nope: No such file or directory' '~/x  $ why' >"$f"
why "$f"
want=$'output:\n\n~/x (main) $ cat /nope\ncat: /nope: No such file or directory\n\nWhat went wrong'
[[ $got == *"$want"* ]] || fail "screen trim: $got"
[[ ! -e $f && ! -e $d ]] || fail "temp dump not deleted"

# Debian's default prompt (user@host:~/x$ ) is found too.
d=$(mktemp -d "${TMPDIR:-/tmp}/why.XXXXXX") f=$d/screen.txt
printf '%s\n' 'me@box:~/x$ ls' 'a b' 'me@box:~/x$ false' 'me@box:~/x$ why' >"$f"
why "$f"
[[ $got == *$'output:\n\nme@box:~/x$ false\n\nWhat'* ]] || fail "debian prompt: $got"

# Any other file, even in the temp dir, is read but kept.
f=$(mktemp)
echo 'no prompt here' >"$f"
why "$f"
[[ -e $f && $got == *'no prompt here'* ]] || fail "non-dump file"
rm -f "$f"

# Hook: the first prompt is ignored, a failure is noted, grep and signals are skipped, $? survives.
set -o history
why 2>/dev/null && fail "why with nothing on record should fail"
history -s 'old'; (exit 1); __why_note_failure
[[ -z ${__why_failed_cmd-} ]] || fail "first prompt noted a stale failure"
history -s 'cat /nope'; (exit 1); __why_note_failure >/dev/null
[[ $? == 1 ]] || fail "hook did not keep the exit status"
history -s 'grep x y'; (exit 1); __why_note_failure
history -s 'sleep 9'; (exit 130); __why_note_failure
[[ $__why_failed_cmd == 'cat /nope' && $__why_failed_status == 1 ]] || fail "hook state: ${__why_failed_cmd-}"
why
[[ $got == *'exit code 1:'*'    cat /nope'* ]] || fail "fallback prompt: $got"

echo "ok"
