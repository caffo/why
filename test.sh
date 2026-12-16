#!/usr/bin/env bash
# Self-check for why.sh. Run: bash test.sh
set -u
cd "$(dirname "$0")" && source ./why.sh
unset TMUX REX_BLOCK
claude() { got=$1; }
fail() { echo "FAIL: $1" >&2; exit 1; }

# Screen dump: only the last command and its output reach Claude; the temp file goes away.
f=$(mktemp)
printf '%s\n' '~/x (main) $ ls' 'a b' '~/x (main) $ cat /nope' \
  'cat: /nope: No such file or directory' '~/x  $ why' >"$f"
why "$f"
want=$'output:\n\n~/x (main) $ cat /nope\ncat: /nope: No such file or directory\n\nWhat went wrong'
[[ $got == *"$want"* ]] || fail "screen trim: $got"
[[ ! -e $f ]] || fail "temp dump not deleted"

# A file outside the temp dirs is read but kept.
echo 'no prompt here' >keep.txt
why keep.txt
[[ -e keep.txt && $got == *'no prompt here'* ]] || fail "non-temp file"
rm -f keep.txt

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
