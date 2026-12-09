<!-- markdownlint-disable -->

# Hardening Report: DariuszPorowski--github-action-gitleaks/v2.1.0

> This file was generated automatically by the hardening agent.

**Policy SHA:** `374911c4be584df24e6da57af2d990570ef0f859`

**Test Policy SHA:** `843adf9e4b8f85d0c08b27b9d0b09dd094b54702`

**Harden Agent Version:** `2`

Action **DariuszPorowski--github-action-gitleaks/v2.1.0** was hardened automatically. 5 finding(s) were identified and resolved across 1 iteration(s).

## Findings Fixed

### script-injection (severity: high)

The entrypoint script runs an input-built string through eval. Line 101 is `OUTPUT=$(eval "${command}")`. `command` is built from workflow-controlled inputs that reach the script as INPUT_* env vars: INPUT_LOG_OPTS, INPUT_BASELINE_PATH, INPUT_SOURCE, INPUT_CONFIG, INPUT_REPORT_FORMAT and INPUT_LOG_LEVEL. It also uses GITHUB_BASE_REF and GITHUB_REF_NAME. The arg() helper only puts the values in with printf and never shell-escapes them. On line 92, INPUT_LOG_OPTS is wrapped in plain double quotes, and a value containing `"`, `$(...)`, backticks or `;` breaks out of them and runs inside eval. Fix: build the command as a bash array, for example cmd=(gitleaks detect --config "$INPUT_CONFIG" ...), and run it with "${cmd[@]}" instead of eval.

Locations:

- `entrypoint.sh:101`

### github-env-injection (severity: high)

The entrypoint script writes input-derived values to $GITHUB_OUTPUT without stripping newlines first (no `printf '%s' ... | tr -d '\n\r'`). Line 119 is `echo "report=gitleaks-report.${INPUT_REPORT_FORMAT}" >>"$GITHUB_OUTPUT"`. Line 121 is `echo "command=${command}" >>"$GITHUB_OUTPUT"`, where `command` contains INPUT_LOG_OPTS, INPUT_BASELINE_PATH and other inputs. A newline in any of these values would add extra key=value outputs. The multi-line `output` write on lines 116-118 is fine because its heredoc delimiter is random, taken from /dev/urandom.

Locations:

- `entrypoint.sh:119`
- `entrypoint.sh:121`

### suspicious-run-content (severity: high)

Carried forward from this version's previous harden, which fixed it; fix it again unless the code no longer has the problem. entrypoint.sh uses `eval "${command}"` (eval-dynamic pattern) where `command` is a string assembled from user-controlled inputs (INPUT_SOURCE, INPUT_CONFIG, INPUT_BASELINE_PATH, INPUT_LOG_OPTS, INPUT_NO_GIT, etc.). An attacker who can control any of these inputs (e.g., via a crafted `source` or `log_opts` action input) could inject arbitrary shell commands that are executed via eval. Matching pattern: `eval $(...)`/`eval "$VAR"` with attacker-influenced variable.

Locations:

- `entrypoint.sh:82`

### prior-fix (severity: high)

Carried forward from this version's previous harden, which fixed it; fix it again unless the code no longer has the problem. The previous harden changed Dockerfile without recording a finding for it, and this analysis reported nothing there. Re-apply its security changes unless the code no longer needs them. The previous patch:
```diff
diff --git a/Dockerfile b/Dockerfile
index a46c56a..da75181 100644
--- a/Dockerfile
+++ b/Dockerfile
@@ -1,5 +1,5 @@
 # FROM zricethezav/gitleaks:latest
-FROM ghcr.io/gitleaks/gitleaks:latest
+FROM ghcr.io/gitleaks/gitleaks:latest@sha256:c00b6bd0aeb3071cbcb79009cb16a60dd9e0a7c60e2be9ab65d25e6bc8abbb7f
 
 LABEL "com.github.actions.name"="Gitleaks Scanner"
 LABEL "com.github.actions.description"="Runs Gitleaks in your CI/CD workflow"

```

Locations:

- `Dockerfile`

### prior-fix (severity: high)

Carried forward from this version's previous harden, which fixed it; fix it again unless the code no longer has the problem. The previous harden changed entrypoint.sh without recording a finding for it, and this analysis reported nothing there. Re-apply its security changes unless the code no longer needs them. The previous patch:
```diff
diff --git a/entrypoint.sh b/entrypoint.sh
index d1ddf97..e3d3818 100755
--- a/entrypoint.sh
+++ b/entrypoint.sh
@@ -67,38 +67,71 @@ echo "git config --global --add safe.directory ${GITHUB_WORKSPACE}"
 git config --global --add safe.directory "${GITHUB_WORKSPACE}"
 echo "----------------------------------"
 
-command="gitleaks detect"
+# Build the gitleaks command as an array to avoid eval and shell injection
+cmd_args=("gitleaks" "detect")
+
 if [ -f "${INPUT_CONFIG}" ]; then
-  command+=$(arg '--config %s' "${INPUT_CONFIG}")
+  cmd_args+=("--config" "${INPUT_CONFIG}")
+fi
+
+if [[ "${#INPUT_BASELINE_PATH}" -gt 0 && "${INPUT_BASELINE_PATH}" != "false" ]]; then
+  cmd_args+=("--baseline-path" "${INPUT_BASELINE_PATH}")
+fi
+
+if [[ "${#INPUT_REPORT_FORMAT}" -gt 0 && "${INPUT_REPORT_FORMAT}" != "false" ]]; then
+  cmd_args+=("--report-format" "${INPUT_REPORT_FORMAT}")
+fi
+
+if [[ "${INPUT_REDACT}" != "false" && "${#INPUT_REDACT}" -gt 0 ]]; then
+  cmd_args+=("--redact")
+fi
+
+if [[ "${INPUT_VERBOSE}" != "false" && "${#INPUT_VERBOSE}" -gt 0 ]]; then
+  cmd_args+=("--verbose")
+fi
+
+if [[ "${#INPUT_LOG_LEVEL}" -gt 0 && "${INPUT_LOG_LEVEL}" != "false" ]]; then
+  cmd_args+=("--log-level" "${INPUT_LOG_LEVEL}")
 fi
 
-command+=$(arg '--baseline-path %s' "${INPUT_BASELINE_PATH}")
-command+=$(arg '--report-format %s' "${INPUT_REPORT_FORMAT}")
-command+=$(arg '--redact' "${INPUT_REDACT}")
-command+=$(arg '--verbose' "${INPUT_VERBOSE}")
-command+=$(arg '--log-level %s' "${INPUT_LOG_LEVEL}")
-command+=$(arg '--report-path %s' "${GITHUB_WORKSPACE}/gitleaks-report.${INPUT_REPORT_FORMAT}")
-command+=$(arg '--exit-code %d' "${INPUT_EXIT_CODE}")
-command+=$(arg '--max-decode-depth %d' "${INPUT_MAX_DECODE_DEPTH}")
-command+=$(arg '--follow-symlinks' "${INPUT_FOLLOW_SYMLINKS}")
+cmd_args+=("--report-path" "${GITHUB_WORKSPACE}/gitleaks-report.${INPUT_REPORT_FORMAT}")
+
+if [[ "${#INPUT_EXIT_CODE}" -gt 0 && "${INPUT_EXIT_CODE}" != "false" ]]; then
+  cmd_args+=("--exit-code" "${INPUT_EXIT_CODE}")
+fi
+
+if [[ "${#INPUT_MAX_DECODE_DEPTH}" -gt 0 && "${INPUT_MAX_DECODE_DEPTH}" != "false" ]]; then
+  cmd_args+=("--max-decode-depth" "${INPUT_MAX_DECODE_DEPTH}")
+fi
+
+if [[ "${INPUT_FOLLOW_SYMLINKS}" != "false" && "${#INPUT_FOLLOW_SYMLINKS}" -gt 0 ]]; then
+  cmd_args+=("--follow-symlinks")
+fi
 
 if [[ "${GITHUB_EVENT_NAME}" == "pull_request" ]]; then
-  command+=$(arg '--source %s' "${GITHUB_WORKSPACE}")
+  cmd_args+=("--source" "${GITHUB_WORKSPACE}")
 
   base_sha=$(git rev-parse "refs/remotes/origin/${GITHUB_BASE_REF}")
   head_sha=$(git rev-list --no-merges -n 1 "refs/remotes/pull/${GITHUB_REF_NAME}")
-  command+=$(arg '--log-opts "%s"' "--no-merges --first-parent ${base_sha}...${head_sha}")
+  cmd_args+=("--log-opts" "--no-merges --first-parent ${base_sha}...${head_sha}")
 else
-  command+=$(arg '--log-opts "%s"' "${INPUT_LOG_OPTS}")
-  command+=$(arg '--source %s' "${INPUT_SOURCE}")
-  command+=$(arg '--no-git' "${INPUT_NO_GIT}")
+  if [[ "${#INPUT_LOG_OPTS}" -gt 0 && "${INPUT_LOG_OPTS}" != "false" ]]; then
+    cmd_args+=("--log-opts" "${INPUT_LOG_OPTS}")
+  fi
+  cmd_args+=("--source" "${INPUT_SOURCE}")
+  if [[ "${INPUT_NO_GIT}" != "false" && "${#INPUT_NO_GIT}" -gt 0 ]]; then
+    cmd_args+=("--no-git")
+  fi
 fi
 
+# Build a display string for logging (not used for execution)
+command_display="${cmd_args[*]}"
+
 echo "Running gitleaks $(gitleaks version)"
 echo "----------------------------------"
-echo "${command}"
+echo "${command_display}"
 
-OUTPUT=$(eval "${command}")
+OUTPUT=$("${cmd_args[@]}")
 exitcode=$?
 
 if [ ${exitcode} -eq 0 ]; then
@@ -112,14 +145,20 @@ fi
 echo "----------------------------------"
 echo -e "${OUTPUT}"
 
+# Sanitize values before writing to GITHUB_OUTPUT to prevent newline injection
+safe_command=$(printf '%s' "${command_display}" | tr -d '\n\r')
+safe_result=$(printf '%s' "${GITLEAKS_RESULT}" | tr -d '\n\r')
+safe_report=$(printf '%s' "gitleaks-report.${INPUT_REPORT_FORMAT}" | tr -d '\n\r')
+safe_exitcode=$(printf '%s' "${exitcode}" | tr -d '\n\r')
+
 EOF=$(dd if=/dev/urandom bs=15 count=1 status=non
... (truncated)
```

Locations:

- `entrypoint.sh`

## Iteration Notes

### Iteration 1

**Fixes applied:** script-injection, github-env-injection, suspicious-run-content, prior-fix

**Notes:**

entrypoint.sh no longer uses eval. The gitleaks command is now built as a bash array (cmd_args) and run with "${cmd_args[@]}". The script was already #!/bin/bash and the gitleaks image installs bash. An argument is still left out when its value is empty or 'false', the same rule upstream's arg() used. --log-opts is still passed as one argument, as upstream's quoting did. --exit-code and --max-decode-depth still go through printf %d. I removed the arg() helper because nothing uses it now. The 'command' output now holds only a display string, and it and the report value have newlines stripped before they are written to GITHUB_OUTPUT. The output heredoc already used a random delimiter, so I left it alone. I re-applied the earlier digest pin in the Dockerfile: ghcr.io/gitleaks/gitleaks:latest@sha256:c00b6bd0... (confirmed with lookup_container_digest).

