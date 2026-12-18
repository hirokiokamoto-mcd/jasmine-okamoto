#!/usr/bin/env bash

# Initialize result variables
workspace_root=""
relative_path=""
result="skipped"
message=""

# Define exit handler to output JSON result
output_json_and_exit() {
  workspace_root="${workspace_root:-}"
  relative_path="${relative_path:-}"
  result="${result:-skipped}"
  message="${message:-}"

  jq -n \
    --arg workspace_root "$workspace_root" \
    --arg relative_path "$relative_path" \
    --arg result "$result" \
    --arg message "$message" \
    '{
      workspace_root: $workspace_root,
      relative_path: $relative_path,
      result: $result,
      message: $message
    }'

  exit 0
}

trap output_json_and_exit EXIT

# Helper function for early exit with error
exit_with_error() {
  echo "$1" >&2

  result="error"
  message="$1"
  exit 0
}

# Ensure jq is available to parse Cursor hook payloads
if ! command -v jq >/dev/null 2>&1; then
  exit_with_error "jq が見つからないためフォーマットをスキップしました"
fi

# Add mise shims to PATH for non-interactive shells
if command -v mise >/dev/null 2>&1; then
  eval "$(mise activate --shims)"
fi

payload="$(cat)"

workspace_root="$(echo "$payload" | jq -r '.workspace_roots[0] // empty' 2>/dev/null)"
file_path="$(echo "$payload" | jq -r '.file_path // empty' 2>/dev/null)"

if ! cd "$workspace_root" 2>/dev/null; then
  exit_with_error "ワークスペースルートに移動できませんでした: ${workspace_root}"
fi

relative_path="${file_path#"$workspace_root"/}"

case "$relative_path" in
  *.py)
    if ! command -v uv >/dev/null 2>&1; then
      result="skipped"
      message="uv が見つからないためフォーマットをスキップしました"
      exit 0
    fi

    format_output=$(uv run ruff format "${relative_path}" 2>&1)
    format_exit_code=$?
    check_output=$(uv run ruff check --fix "${relative_path}" 2>&1)
    check_exit_code=$?

    if [[ $format_exit_code -eq 0 && $check_exit_code -eq 0 ]]; then
      result="success"
      message="フォーマットが完了しました"
    else
      error_details=""
      if [[ $format_exit_code -ne 0 ]]; then
        error_details="${error_details}format: ${format_output}; "
      fi
      if [[ $check_exit_code -ne 0 ]]; then
        error_details="${error_details}check: ${check_output}"
      fi
      exit_with_error "フォーマット中にエラーが発生しました: ${error_details}"
    fi
    ;;

  *)
    # Do nothing for unsupported paths
    result="skipped"
    message="対象外パスのためスキップしました: ${relative_path}"
    ;;
esac
