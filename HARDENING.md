<!-- markdownlint-disable -->

# Hardening Report: DariuszPorowski--github-action-gitleaks/v2.2.0

> This file was generated automatically by the hardening agent.

**Policy SHA:** `374911c4be584df24e6da57af2d990570ef0f859`

**Test Policy SHA:** `843adf9e4b8f85d0c08b27b9d0b09dd094b54702`

**Harden Agent Version:** `2`

Action **DariuszPorowski--github-action-gitleaks/v2.2.0** was hardened automatically. 2 finding(s) were identified and resolved across 1 iteration(s).

## Findings Fixed

### script-injection (severity: high)

The Docker action's entrypoint script puts input-controlled values into one command string and runs it with eval: `OUTPUT=$(eval "${command}")`. The string is built with printf from INPUT_CONFIG, INPUT_BASELINE_PATH, INPUT_REPORT_FORMAT, INPUT_LOG_LEVEL, INPUT_LOG_OPTS (wrapped only in literal double quotes, which a value containing `"` can close), INPUT_SOURCE and INPUT_NO_GIT. None of them is shell-escaped. A value containing `;`, `$(...)`, backticks or `"` therefore runs as shell code inside the container. Fix: build the command as a bash array (e.g. `cmd=(gitleaks detect); cmd+=(--config "$INPUT_CONFIG")`), run it as `"${cmd[@]}"` and drop eval.

Locations:

- `entrypoint.sh:103`

### github-env-injection (severity: high)

entrypoint.sh writes values that come from inputs to $GITHUB_OUTPUT as single-line key=value entries and does not strip newlines first. The lines are `echo "report=gitleaks-report.${INPUT_REPORT_FORMAT}" >>"$GITHUB_OUTPUT"` and `echo "command=${command}" >>"$GITHUB_OUTPUT"`. `command` contains INPUT_* values such as log_opts, config and baseline_path. A value with a newline in it can add extra output entries. Fix: run each value through `printf '%s' ... | tr -d '\n\r'` before writing it. The multi-line `output` write is safe because its heredoc delimiter is random, generated from /dev/urandom.

Locations:

- `entrypoint.sh:121`
- `entrypoint.sh:123`

## Iteration Notes

### Iteration 1

**Fixes applied:** script-injection, github-env-injection

**Notes:**

I rewrote how entrypoint.sh builds the gitleaks command. It is now a bash array (`cmd`) instead of a printf-built string, and it runs as "${cmd[@]}" with no eval. Each input is passed to its flag as exactly one argument. --log-opts still gets one argument, the same as upstream's quoted form. The flags that take no value (--redact, --verbose, --follow-symlinks, --no-git) are added only when their input is set and not 'false', as before. --exit-code and --max-decode-depth are still formatted with %d, now via printf -v. The `command` value used in logs and outputs is a space-joined copy of the array and is never evaluated. Before the `report` and `command` lines are written to $GITHUB_OUTPUT, the report format and command are passed through printf '%s' | tr -d '\n\r'. I left the multi-line `output` heredoc unchanged because its delimiter is already random (from /dev/urandom). The shebang stays #!/bin/bash. I didn't check that the gitleaks base image ships bash; it should, because the unchanged upstream script already starts with #!/bin/bash. Nothing was run or tested. The old arg() helper is no longer used but is still in the file.

