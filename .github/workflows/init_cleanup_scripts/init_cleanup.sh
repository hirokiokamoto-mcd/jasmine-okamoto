#!/usr/bin/env bash

set -eu

while getopts n: flag
do
  case "${flag}" in
    n) name=${OPTARG};;
    *) echo "Invalid flag: ${flag}"; exit 1;;
  esac
done

echo "Repository Name: $name";

# README の書き換え
echo "Updating README.md..."

# macOS と Linux 両方で動作する sed コマンド
# 万が一 CI 上で動かなかった場合を考慮して、手元で動作できるようにしている
if [ "$(uname)" = "Darwin" ]; then
  # macOS 用
  sed -i '' -e '1,/^---$/d' README.md
  sed -i '' -e "1s/^/# $name\n/" README.md
else
  # Linux 用
  sed -i -e '1,/^---$/d' README.md
  sed -i -e "1s/^/# $name\n/" README.md
fi

# 不要なファイルを削除
echo "Removing unnecessary files..."

rm -f .github/CODEOWNERS
rm -f .github/workflows/template_init_cleanup.yaml
rm -f .github/workflows/monthly_digest.yaml
rm -rf .github/workflows/init_cleanup_scripts
