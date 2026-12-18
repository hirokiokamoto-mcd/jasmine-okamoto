#!/usr/bin/env bash
# typos はフォーマット未指定だと、検証結果にシークレットの生値が含まれ得る
# AI エージェントが直接実行する場合は --format brief を強制する。
set -euo pipefail

cmd=$(jq -r '.tool_input.command // empty')
[[ "$cmd" == *typos* ]] || exit 0

# コマンド位置（行頭、`;` `&` `|` の後、サブシェル、`mise exec --` など）での起動だけを対象にする。
# `make check-typos` のようにターゲット名に "typos" を含むだけの呼び出しは対象外
pos='(^|[;&|]|\$?\(|--)[[:space:]]*typos'
grep -qE "${pos}([[:space:]]|\$)" <<<"$cmd" || exit 0

deny() {
  printf '{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"deny","permissionDecisionReason":"%s"}}\n' "$1"
  exit 0
}

# フラグの有無は typos を起動しているコマンド区間の中だけで判定する。
# 別区間の `echo --format brief` などで判定をすり抜けさせないため、; & | で分割して区間ごとに見る
while IFS= read -r seg; do
  grep -qE "${pos}([[:space:]]|\$)" <<<"$seg" || continue

  grep -qE '(^|[[:space:]])--format[[:space:]]+brief([[:space:]]|$)' <<<"$seg" || \
    deny "typos を直接実行する場合は --format brief を付けてください（make check-typos の利用を推奨します）。"

  grep -qE '(^|[[:space:]])--force-exclude([[:space:]]|$)' <<<"$seg" || \
    deny "typos を直接実行する場合は --force-exclude を付けてください（make check-typos の利用を推奨します）。"
done < <(tr ';&|' '\n' <<<"$cmd")
