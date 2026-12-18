---
name: review-dependabot-pr
description: >
  Dependabot が作成した PR をレビューし、更新内容の調査・コード影響分析・マージ可否の判断を行うスキル。
when_to_use: >
  Dependabot PR の URL や番号が提供されたとき、「Dependabot の PR を確認して」「依存関係の更新 PR をレビューして」
  「Dependabot の PR、マージしていい？」といったリクエストがあったときに使用する。
  Dependabot、dependency update、bump、依存関係の更新、パッケージ更新に言及された場合も積極的に使用すること。
argument-hint: "<PR URL or number>"
---

# Dependabot PR レビュー

Dependabot の依存関係更新 PR について、更新内容とリポジトリへの影響を調べ、マージ可否を判定して PR にコメントする。
テストの実行やアプリケーションの動作確認はしない。動作の担保は CI の結果に任せ、判定に反映する。

## 入力

PR の URL（`https://github.com/<owner>/<repo>/pull/<number>`）か番号を受け取る。
`gh` は URL をそのまま受け取れる。番号だけの場合はカレントディレクトリのリポジトリを対象とする。

## ワークフロー

### Step 1: PR 情報の取得

次の 3 つを並列で実行する。

```bash
gh pr view <url> --json number,title,body,headRefName
gh pr diff <url>
gh pr checks <url> --json name,bucket,link
```

`gh pr checks` は失敗または実行中のチェックがあると非 0 で終了するが、出力は取得できる。
失敗したチェックがあれば、ログを読んで原因が今回の更新によるものかを確認する。
GitHub Actions のチェックは `link` が `.../actions/runs/<run-id>/job/<job-id>` の形になるので、run ID を取り出して `gh run view <run-id> --log-failed` を実行する。
`link` が GitHub Actions 以外を指す場合は、`link` をレポートに書いて原因の調査は求めない。

PR タイトルとブランチ名から以下を取得する。

- エコシステム: npm / uv / gomod / terraform / github-actions など
- パッケージ名: 更新対象のパッケージ（複数の場合あり）
- 更新前後のバージョン
- グループ更新か否か

PR タイトルは、通常次のどちらかの形式になる。

- 単体: `Bump <package> from <old> to <new> in <dir>`
- グループ: `Bump the <group-name> group in <dir> with N updates`

### Step 2: 差分の確認

対象パッケージのバージョン以外に変わっている行がないか、差分を全行確認する。
特に、ランタイムやツールの要求バージョンの変更を見落とさない。

- `go.mod` の `go` / `toolchain` ディレクティブ
- `package.json` の `engines` / `packageManager`
- `pyproject.toml` の `requires-python`
- Terraform の `required_version` / `required_providers`
- ロックファイルにある依存パッケージ自身の `engines` など

要求バージョンが変わっている場合は、リポジトリで固定しているバージョン（`mise.toml`、Dockerfile、CI のワークフローなど）が新しい要求を満たすか確認する。
ロックファイルで対象外のパッケージが更新されている場合も、その内容をレポートに書く。

### Step 3: changelog とリリースノートの調査

まず PR 本文を読む。Dependabot は changelog の要約、リリースノートへのリンク、コミット一覧を本文に載せていることが多い。
情報が不足している場合は、パッケージのリポジトリのリリースノートを参照する。リポジトリは PR 本文のリンクから特定する。

```bash
gh release view v<バージョン> --repo <owner>/<repo> --json tagName,name,body
```

タグ名はプロジェクトによって `v<バージョン>` と `<バージョン>` のどちらかになる。一方が存在しない（exit code 1）場合は、もう一方で再試行する。
Python パッケージでリポジトリがわからない場合は、PyPI のページ（`https://pypi.org/project/<package>/`）からリンクをたどる。

更新前から更新後までの範囲について、次の点を確認する。major 更新は特に慎重に読む。
グループ更新で対象が多い場合は、major 更新、セキュリティ修正、直接依存のパッケージを優先して調べる。

- breaking changes
- 非推奨化された API
- セキュリティ修正
- 有用な新機能や改善

### Step 4: コード影響分析

更新対象パッケージの使用箇所を検索し、breaking changes や非推奨化の影響を受ける API を使っているか確認する。

コードで直接 import していない間接依存の場合は、ロックファイルから依存元のライブラリを特定し、依存元での使われ方まで追跡する。
「直接 import していないので影響なし」で終わらせない。

影響を受ける箇所が見つかった場合は、その箇所がテストで実際に動いているか（モックされていないか）も確認する。
モックされている場合は、CI が成功していても影響を検出できていない。

### Step 5: マージ判定

次の基準で判定する。迷う場合は「要確認」とし、何を確認すべきかを具体的に書く。

- マージ不可 ❌
  - breaking changes が使用中の API に直接影響する
  - 新バージョンに既知の不具合が報告されている
  - CI のチェックが失敗している（今回の更新と無関係に見える場合も、再実行して通るまではマージ可にしない）
  - ランタイムやツールの要求バージョンが、リポジトリで固定しているバージョンを超えている
- 要確認 ⚠️
  - CI のチェックが実行中で、結果が出ていない
  - ランタイムやツールの要求バージョンが引き上げられている（固定しているバージョンで満たせる場合も含む）
  - major 更新だが、使用中の API には直接影響しないとみられる
  - 使用中の API が非推奨化された
  - changelog に気になる変更がある
- マージ可 ✅
  - 上記のどれにも当てはまらない patch / minor 更新、またはセキュリティ修正のみの更新

### Step 6: レポートの作成と投稿

次のフォーマットでレポートを作成する。判定と理由を冒頭に置き、読み手が詳細を読まなくても判断できるようにする。
グループ更新でも 1 つのレポートにまとめ、個別に注意が必要なパッケージだけ明示する。
確信が持てない内容は推測であることを明記する。
判定は GitHub の alert 構文で書く。alert の種類と判定は、3 つのうち判定に対応する 1 つだけを書く（マージ可は `[!TIP]`、要確認は `[!WARNING]`、マージ不可は `[!CAUTION]`）。

```markdown
## Dependabot PR レビュー: <パッケージ名> <旧バージョン> → <新バージョン>

> [!TIP] / [!WARNING] / [!CAUTION]
> **マージ可 ✅ / 要確認 ⚠️ / マージ不可 ❌**
>
> - （判定の理由を箇条書きで書く。要確認の場合は、確認すべきことも書く）

### 更新の概要

- エコシステム: npm / uv / gomod / terraform / github-actions
- 更新タイプ: patch / minor / major
- セキュリティ修正: あり / なし
- CI: 成功 / 失敗 / 実行中（失敗の場合はチェック名と原因を書く）
- バージョン以外の変更: なし / あり（要求バージョンの変更やロックファイルで更新された対象外のパッケージを書く）

### 変更点

- breaking changes: なし / あり（内容を書く）
- 注目すべき変更: 特になし / あり（有用な新機能、今後の非推奨化予定、セキュリティ修正の内容を書く）

### コード影響分析

- 使用箇所: N ファイル
- 影響を受ける変更: なし / あり（ファイルパスと該当箇所を書く）
```

レポートを一時ファイルに書き出し、PR にコメントとして投稿する。
`--body` に直接渡すと、バッククォートや改行がシェルで壊れる。

```bash
gh pr comment <url> --body-file <path>
```
