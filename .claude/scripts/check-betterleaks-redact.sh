#!/usr/bin/env bash
# betterleaks の検出結果はシークレットの生値を含み得る。
# AI エージェントが直接実行する場合は --redact（全量マスク）を強制する。
set -euo pipefail

cmd=$(jq -r '.tool_input.command // empty')
[[ "$cmd" == *betterleaks* ]] || exit 0

# コマンド位置（行頭、`;` `&` `|` の後、サブシェル、`mise exec --` など）での起動だけを対象にする。
# コミットメッセージや grep の検索文字列として現れる "betterleaks" は対象外
pos='(^|[;&|]|\$?\(|--)[[:space:]]*betterleaks'
grep -qE "${pos}([[:space:]]|\$)" <<<"$cmd" || exit 0

deny() {
  printf '{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"deny","permissionDecisionReason":"%s"}}\n' "$1"
  exit 0
}

# フラグの有無は betterleaks を起動しているコマンド区間の中だけで判定する。
# 別区間の `echo --redact` などで判定をすり抜けさせないため、; & | で分割して区間ごとに見る
while IFS= read -r seg; do
  grep -qE "${pos}([[:space:]]|\$)" <<<"$seg" || continue

  # dir モードはリポジトリ外の任意パスも直接読めるため、--redact の有無に関わらず禁止する。
  # 作業ツリー相当のスキャンは pre-commit / CI（git モード）が担う
  if grep -qE "${pos}[[:space:]]+dir([[:space:]]|\$)" <<<"$seg"; then
    deny "betterleaks dir は任意パスのファイルを直接読み込めるため、実行を禁止しています。git モード（betterleaks git . --redact など）を使うか、pre-commit / CI に任せてください。"
  fi

  # 部分マスク（--redact=50 など）は生値の一部が残るため、全量マスクのみ許可する
  grep -qE '(^|[[:space:]])--redact(=100)?([[:space:]]|$)' <<<"$seg" && continue

  deny "検出したシークレットの生値をコンテキストに載せないため、betterleaks を直接実行する場合は --redact を付けてください。"
done < <(tr ';&|' '\n' <<<"$cmd")
