#!/bin/bash

set +e

function arg() {
  local _format="${1}"
  local _val="${2}"

  if [[ "${#_val}" == 0 || "${_val}" == "false" ]]; then
    return
  fi

  printf " ${_format}" "${_val}"
}

function default() {
  local _default="${1}"
  local _result="${2}"
  local _val="${3}"
  local _defaultifnotset="${4}"

  if [[ "${_defaultifnotset}" == "true" ]]; then
    if [ "${#_val}" = 0 ]; then
      echo "${_default}"
      return
    fi
  fi

  if [[ "${_val}" != "${_default}" ]]; then
    echo "${_result}"
  else
    echo "${_val}"
  fi
}

INPUT_SOURCE=$(default "${GITHUB_WORKSPACE}" "${GITHUB_WORKSPACE}/${INPUT_SOURCE}" "${INPUT_SOURCE}" 'true')
INPUT_CONFIG=$(default "/.gitleaks/UDMSecretChecks.toml" "${GITHUB_WORKSPACE}/${INPUT_CONFIG}" "${INPUT_CONFIG}" 'true')
INPUT_REPORT_FORMAT=$(default 'json' "${INPUT_REPORT_FORMAT}" "${INPUT_REPORT_FORMAT}" 'true')
INPUT_REDACT=$(default 'true' 'false' "${INPUT_REDACT}" 'true')
INPUT_FAIL=$(default 'true' 'false' "${INPUT_FAIL}" 'true')
INPUT_VERBOSE=$(default 'true' 'false' "${INPUT_VERBOSE}" 'true')
INPUT_LOG_LEVEL=$(default 'info' "${INPUT_LOG_LEVEL}" "${INPUT_LOG_LEVEL}" 'true')
INPUT_EXIT_CODE=$(default '1' '0' "${INPUT_EXIT_CODE}" 'true')
INPUT_MAX_DECODE_DEPTH=$(default '0' '0' "${INPUT_MAX_DECODE_DEPTH}" 'true')
INPUT_FOLLOW_SYMLINKS=$(default 'false' 'true' "${INPUT_FOLLOW_SYMLINKS}" 'true')

echo "----------------------------------"
echo "INPUT PARAMETERS"
echo "----------------------------------"
echo "INPUT_SOURCE: ${INPUT_SOURCE}"
echo "INPUT_CONFIG: ${INPUT_CONFIG}"
echo "INPUT_BASELINE_PATH: ${INPUT_BASELINE_PATH}"
echo "INPUT_REPORT_FORMAT: ${INPUT_REPORT_FORMAT}"
echo "INPUT_NO_GIT: ${INPUT_NO_GIT}"
echo "INPUT_REDACT: ${INPUT_REDACT}"
echo "INPUT_FAIL: ${INPUT_FAIL}"
echo "INPUT_VERBOSE: ${INPUT_VERBOSE}"
echo "INPUT_LOG_LEVEL: ${INPUT_LOG_LEVEL}"
echo "INPUT_EXIT_CODE: ${INPUT_EXIT_CODE}"
echo "INPUT_LOG_OPTS: ${INPUT_LOG_OPTS}"
echo "INPUT_MAX_DECODE_DEPTH: ${INPUT_MAX_DECODE_DEPTH}"
echo "INPUT_FOLLOW_SYMLINKS: ${INPUT_FOLLOW_SYMLINKS}"
echo "----------------------------------"

echo "Setting Git safe directory (CVE-2022-24765)"
echo "git config --global --add safe.directory ${GITHUB_WORKSPACE}"
git config --global --add safe.directory "${GITHUB_WORKSPACE}"
echo "----------------------------------"

cmd=(gitleaks detect)

# Append a flag (and optional value) to cmd unless the value is empty or "false".
# Usage: add_arg <flag> <value> [with_value]
function add_arg() {
  local _flag="${1}"
  local _val="${2}"
  local _with_value="${3:-true}"

  if [[ "${#_val}" == 0 || "${_val}" == "false" ]]; then
    return
  fi

  if [[ "${_with_value}" == "true" ]]; then
    cmd+=("${_flag}" "${_val}")
  else
    cmd+=("${_flag}")
  fi
}

# Same as add_arg but formats the value as an integer (like printf %d).
function add_int_arg() {
  local _flag="${1}"
  local _val="${2}"
  local _num

  if [[ "${#_val}" == 0 || "${_val}" == "false" ]]; then
    return
  fi

  printf -v _num '%d' "${_val}" 2>/dev/null
  cmd+=("${_flag}" "${_num}")
}

if [ -f "${INPUT_CONFIG}" ]; then
  add_arg '--config' "${INPUT_CONFIG}"
fi

add_arg '--baseline-path' "${INPUT_BASELINE_PATH}"
add_arg '--report-format' "${INPUT_REPORT_FORMAT}"
add_arg '--redact' "${INPUT_REDACT}" false
add_arg '--verbose' "${INPUT_VERBOSE}" false
add_arg '--log-level' "${INPUT_LOG_LEVEL}"
add_arg '--report-path' "${GITHUB_WORKSPACE}/gitleaks-report.${INPUT_REPORT_FORMAT}"
add_int_arg '--exit-code' "${INPUT_EXIT_CODE}"
add_int_arg '--max-decode-depth' "${INPUT_MAX_DECODE_DEPTH}"
add_arg '--follow-symlinks' "${INPUT_FOLLOW_SYMLINKS}" false

if [[ "${GITHUB_EVENT_NAME}" == "pull_request" ]]; then
  add_arg '--source' "${GITHUB_WORKSPACE}"

  if ! base_sha=$(git rev-parse --verify "${GITHUB_SHA}^1") || ! head_sha=$(git rev-parse --verify "${GITHUB_SHA}^2"); then
    echo "::error::Unable to resolve pull request base and head commits from GITHUB_SHA"
    exit 1
  fi
  add_arg '--log-opts' "--no-merges --first-parent ${base_sha}...${head_sha}"
else
  add_arg '--log-opts' "${INPUT_LOG_OPTS}"
  add_arg '--source' "${INPUT_SOURCE}"
  add_arg '--no-git' "${INPUT_NO_GIT}" false
fi

# Human-readable representation of the command (for logs/outputs only; never evaluated)
command="${cmd[*]}"

echo "Running gitleaks $(gitleaks version)"
echo "----------------------------------"
echo "${command}"

OUTPUT=$("${cmd[@]}")
exitcode=$?

if [ ${exitcode} -eq 0 ]; then
  GITLEAKS_RESULT="✅ SUCCESS! Your code is good to go"
elif [ ${exitcode} -eq 1 ]; then
  GITLEAKS_RESULT="❌ STOP! Gitleaks encountered leaks or error"
else
  GITLEAKS_RESULT="Gitleaks unknown error"
fi

echo "----------------------------------"
echo -e "${OUTPUT}"

EOF=$(dd if=/dev/urandom bs=15 count=1 status=none | base64)
echo "output<<$EOF" >>"$GITHUB_OUTPUT"
echo -e "${OUTPUT}" >>"$GITHUB_OUTPUT"
echo "$EOF" >>"$GITHUB_OUTPUT"
safe_report_format=$(printf '%s' "${INPUT_REPORT_FORMAT}" | tr -d '\n\r')
safe_command=$(printf '%s' "${command}" | tr -d '\n\r')
echo "report=gitleaks-report.${safe_report_format}" >>"$GITHUB_OUTPUT"
echo "result=${GITLEAKS_RESULT}" >>"$GITHUB_OUTPUT"
echo "command=${safe_command}" >>"$GITHUB_OUTPUT"
echo "exitcode=${exitcode}" >>"$GITHUB_OUTPUT"
echo -e "Gitleaks Summary: ${GITLEAKS_RESULT}\n" >>"$GITHUB_STEP_SUMMARY"
echo -e "${OUTPUT}" >>"$GITHUB_STEP_SUMMARY"

if [ ${exitcode} -eq 0 ]; then
  echo "::notice::${GITLEAKS_RESULT}"
elif [ ${exitcode} -eq 1 ]; then
  if [ "${INPUT_FAIL}" = "true" ]; then
    echo "::error::${GITLEAKS_RESULT}"
  else
    echo "::warning::${GITLEAKS_RESULT}"
    exit 0
  fi
else
  echo "::error::${GITLEAKS_RESULT}"
fi
exit ${exitcode}
