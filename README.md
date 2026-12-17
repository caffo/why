# why

A command fails, you type `why`, and Claude Code opens with the command and its output, asking what went wrong and how to fix it.

Bash port of [amalucelli's fish version](https://gist.github.com/amalucelli/6db49733eac10b7ff5d92e309461b2c9).

## Install

Needs bash 4.4 or newer and [Claude Code](https://claude.com/claude-code) (`claude` on your PATH). macOS ships bash 3.2 as `/bin/bash`; get a newer one with `brew install bash`.

```bash
git clone https://github.com/caffo/why ~/.why
echo '. ~/.why/why.sh' >> ~/.bashrc
```

It has to be last: the failure hook must run first in `PROMPT_COMMAND`, before another hook overwrites `$?`.

## Use

Run a command. When it fails, the shell prints a dim note:

```
~/project (main) $ cat /nope
cat: /nope: No such file or directory
  exited 1 - run why to ask Claude
~/project (main) $ why
```

`why` then starts Claude Code with the failed command and what it printed.

## How it works

- Bash never sees a command's output, so `why` reads it from the terminal. Inside tmux it reads the pane and the last 200 lines of history; in Rex, the last 200 lines of the pane.
- `why <file>` reads a screen dump instead, and deletes it when it is a Ghostty dump (`screen.txt` in a folder under `$TMPDIR`). In Ghostty, bind a key to `write_screen_file:copy,plain` chained with `text:why "$(pbpaste)"\r`.
- With no screen to read, `why` sends only the command and its exit code.
- The note is skipped for signals (Ctrl-C and other exits above 128) and for tools that exit non-zero as an answer: `grep`, `rg`, `diff`, `cmp`, `test`, `false`.

The screen is trimmed to the last command by finding the prompt lines. The default pattern fits prompts that start with the working directory, like `~/project (main) $ `, optionally after `user@host:` as in the Debian and Ubuntu default; for another prompt, set `WHY_PROMPT_RE` before sourcing. Without a match, `why` sends the whole screen.

## Test

```bash
bash test.sh
```
