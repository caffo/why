# shellcheck shell=bash
# why: ask Claude Code about the command that just failed.
# Bash port of https://gist.github.com/amalucelli/6db49733eac10b7ff5d92e309461b2c9
#
# Install: source this file as the LAST line of ~/.bashrc. The failure
# hook must run first in PROMPT_COMMAND, before another hook overwrites $?.
#
# Bash never sees a command's output, so "why" reads it from the terminal:
# inside tmux or Rex it reads the pane, and "why <file>" reads a screen dump
# (Ghostty: keybind = super+y=write_screen_file:copy,plain
#           keybind = chain=text:why "$(pbpaste)"\r).
# Anywhere else it sends only the command and its exit code.

# mapfile and negative array indexes; macOS still ships bash 3.2 as /bin/bash.
if ((BASH_VERSINFO[0] < 4 || (BASH_VERSINFO[0] == 4 && BASH_VERSINFO[1] < 4))); then
  echo "why: needs bash 4.4 or newer, this is $BASH_VERSION" >&2
  return 1
fi

# Matches a screen line that holds a prompt. The default fits prompts that
# start with the working directory, optionally after user@host: (Debian/Ubuntu).
# shellcheck disable=SC2016 # a literal $, not an expansion
[[ -n ${WHY_PROMPT_RE-} ]] || WHY_PROMPT_RE='^([^ ]+@[^ :]+:)?[~/].*\$( |$)'

why() {
  local screen=
  if [[ -n ${1-} && -r $1 ]]; then
    screen=$(<"$1")
    # Delete only a Ghostty dump ($TMPDIR/<random>/screen.txt), never a file the user named by hand.
    local dir=${1%/*}
    if [[ ${1##*/} == @(screen|history|selection).txt && ${dir%/*}/ -ef ${TMPDIR:-/tmp}/ ]]; then
      rm -f -- "$1" && rmdir -- "$dir" 2>/dev/null
    fi
  elif [[ -n ${TMUX-} ]]; then
    screen=$(tmux capture-pane -p -J -S -200 2>/dev/null)
  elif [[ -n ${REX_BLOCK-} ]]; then
    # Rex returns the whole scrollback; the tail is enough to hold the error.
    screen=$(rex capture --trim --unwrap 2>/dev/null | tail -n 200)
  fi

  if [[ -n $screen ]]; then
    # The screen ends on the prompt that launched this, so the last real
    # command runs from the second-to-last prompt line up to the last one.
    # Without two prompt lines, send the whole screen.
    local -a lines marks=()
    local i
    mapfile -t lines <<<"$screen"
    for i in "${!lines[@]}"; do
      [[ ${lines[i]} =~ $WHY_PROMPT_RE ]] && marks+=("$i")
    done
    if ((${#marks[@]} >= 2)); then
      screen=$(printf '%s\n' "${lines[@]:marks[-2]:marks[-1]-marks[-2]}")
    fi

    claude "This is the last command I ran and its output:

$screen

What went wrong, and how do I fix it?"
    return
  fi

  if [[ -z ${__why_failed_cmd-} ]]; then
    echo "why: no failed command on record" >&2
    return 1
  fi

  claude "I ran this in my bash shell and it failed with exit code $__why_failed_status:

    $__why_failed_cmd

What went wrong, and how do I fix it?"
}

# Runs before every prompt: note a failed command so "why" can hand it to Claude.
__why_note_failure() {
  local st=$? n cmd prev=${__why_last_hist-first}
  read -r n cmd <<<"$(HISTTIMEFORMAT='' history 1)"
  __why_last_hist=$n
  # shortcut: a new history number is what marks a new command, so an exact
  # repeat under HISTCONTROL=ignoredups gets no second note; use a DEBUG trap if that matters.
  [[ $prev == first || $n == "$prev" ]] && return "$st"
  # Signals (Ctrl-C 130, SIGPIPE 141, ...) are not mistakes worth asking about.
  ((st == 0 || st > 128)) && return "$st"
  # Tools that exit non-zero as an answer, not as an error.
  case ${cmd%% *} in
    grep | rg | egrep | fgrep | diff | cmp | test | '[' | false | why | claude | '') return "$st" ;;
  esac
  __why_failed_cmd=$cmd __why_failed_status=$st
  printf '\e[2m  exited %s - run why to ask Claude\e[0m\n' "$st"
  return "$st" # keep $? for the hooks that run after this one
}

if [[ $- == *i* && ${PROMPT_COMMAND-} != *__why_note_failure* ]]; then
  PROMPT_COMMAND="__why_note_failure${PROMPT_COMMAND:+;$PROMPT_COMMAND}"
fi
