---
name: review-dependabot-pr-local
description: >
  ローカルに取り込んだ Dependabot ブランチを git 情報のみでレビューし、
  更新内容の調査・コード影響分析・マージ可否の判断を行うスキル。gh / GitHub API を使わない。
when_to_use: >
  gh CLI や GitHub MCP が使えない環境で Dependabot PR をレビューしたいとき、
  すでに dependabot ブランチを git switch でローカルに取り込んでいるときに使用する。
  Dependabot、dependency update、bump、依存関係の更新、パッケージ更新に言及された場合も積極的に使用すること。
argument-hint: "<branch name | PR number>（省略時は現在のブランチ）"
---

# Dependabot PR レビュー（ローカル git 版）

Dependabot が作成した依存関係更新 PR を、**ローカルの git 情報だけ**でレビューするためのスキル。
更新内容を調査し、リポジトリのコードに影響がある変更を特定し、マージ可否を判断する。

本スキルは、チーム共有版 `.claude/skills/review-dependabot-pr/SKILL.md` の派生版。
本家は GitHub MCP ツール前提だが、本スキルは GitHub API に一切アクセスしない点が異なる。
それ以外（スコープ / Step 2・3 / レポートフォーマット / マージ判定の基準）は本家とほぼ同一なので、
**本家が更新された場合は本ファイルも追従が必要**。
追従済みの本家コミット: `0ae7655`（未取り込みの変更は
`git log --oneline 0ae7655.. -- .claude/skills/review-dependabot-pr/SKILL.md` で確認し、反映後に SHA を更新する）

## 制約（最重要）

- **`gh` コマンドは使用しない。** 未インストール環境が前提。`command not found` になっても
  インストールを試みたり、他の手段で GitHub API を叩いたりしない。
- **GitHub API / GitHub MCP ツールも使用しない。** `get_pull_request`、`get_pull_request_diff`、
  `add_issue_comment` などは呼ばない。
- **自リポジトリの PR ページを `WebFetch` してはいけない。** private リポジトリなので 404 になる。
  `WebFetch` は **upstream の public リポジトリの changelog / リリースノート取得にのみ**使う。

PR 本文が読めないぶん、Dependabot が**コミットメッセージ**に埋め込む構造化情報を使う。
コミットメッセージには PR 本文と同等の情報（パッケージ名、バージョン、依存種別、
semver 更新種別、changelog へのリンク）が含まれている。

## スコープ

**やること:**

1. 更新内容の調査（パッケージ名、バージョン差分、changelog）
2. リポジトリ内での使用箇所の特定
3. breaking changes や注意すべき変更の洗い出し
4. マージ可否の判断と根拠の提示

**やらないこと:**

- テストの実行やチェック
- アプリケーションの動作確認
- CI の結果確認
- PR へのコメント自動投稿（GitHub API を使わないため。Step 5 でファイル出力に置き換える）

## ワークフロー

### Step 0: 対象ブランチの決定

まず `git fetch origin` を実行してリモート追跡ブランチを最新化する。

そのうえで、引数に応じて **head**（レビュー対象のコミット）を決める:

| 引数 | head の決め方 |
| --- | --- |
| ブランチ名 | まず入力された ref をそのまま解決し、解決できない場合のみ `origin/<branch>` を試す。`origin/` が既に付いている場合は二重に付けない |
| PR 番号 / PR URL | 番号 `N` を抜き出し `git fetch origin pull/N/head` → `FETCH_HEAD` を使う |
| 引数なし | `git branch --show-current` の結果を使う |

`git fetch origin pull/N/head` は git protocol だけで完結するので、gh も API も不要。
PR URL (`https://github.com/<owner>/<repo>/pull/<number>`) を渡された場合も、
URL を開かずに番号だけ取り出してこの方法を使う。

引数なしで、現在のブランチが dependabot ブランチでない場合は、
勝手に推測せずユーザーにどのブランチをレビューするか確認する。

**base** は次の順で決める:

1. `git symbolic-ref --short refs/remotes/origin/HEAD`（例: `origin/main`）
2. 失敗したら `origin/main` / `origin/master` を順に試す
3. それでも失敗したら、ユーザーに既定ブランチを確認する

### Step 1: 更新情報の取得

以下の 2 コマンドを**並列**で実行する:

- `git log --format='%s%n%b%n===' <base>..<head>` — コミットメッセージ本文
- `git diff <base>...<head>` — 差分（三点リーダなので merge-base 基準）

Dependabot のコミットメッセージは次の形をしている:

```
build(deps): bump qodo-ai/pr-agent from 0.35.0 to 0.40.0

Bumps [qodo-ai/pr-agent](https://github.com/qodo-ai/pr-agent) from 0.35.0 to 0.40.0.
- [Release notes](https://github.com/qodo-ai/pr-agent/releases)
- [Changelog](https://github.com/The-PR-Agent/pr-agent/blob/main/CHANGELOG.md)
- [Commits](https://github.com/qodo-ai/pr-agent/compare/0bd56c05...6ad7cf75)

---
updated-dependencies:
- dependency-name: qodo-ai/pr-agent
  dependency-version: 0.40.0
  dependency-type: direct:production
  update-type: version-update:semver-minor
...
```

`updated-dependencies:` トレーラーから次を抽出する:

- `dependency-name` … パッケージ名
- `dependency-version` … 更新後バージョン
- `dependency-type` … `direct:production` / `direct:development` / `indirect`
  （`indirect` なら Step 3 の間接依存追跡が**必須**）
- `update-type` … `version-update:semver-{major,minor,patch}`
  （レポートの「更新タイプ」にそのまま対応する）

**更新前バージョン**は本文の `Bumps ... from <old> to <new>` か、diff の削除行から取る。

**グループ更新**の判定: `- dependency-name:` エントリが複数ある、またはコミットが複数ある場合。

**エコシステム**は変更されたファイルパスから判定する:

| パス | エコシステム |
| --- | --- |
| `.github/workflows/*` | github-actions |
| `uv.lock` / `pyproject.toml` | uv |
| `package.json` / `package-lock.json` | npm |
| `*.tf` / `.terraform.lock.hcl` | terraform |

### Step 2: changelog・リリースノートの調査

**コミット本文に埋め込まれたリンクを最優先で使う。** `[Release notes]` / `[Changelog]` /
`[Commits]` の URL が Dependabot によって記載されている。upstream は通常 public なので
`WebFetch` で読める。

リンクから十分な情報が得られない場合:

1. `https://github.com/<owner>/<repo>/releases/tag/<tag>` を直接 `WebFetch` する。
   タグ名は `v<バージョン>` と `<バージョン>` の両方を試す（プロジェクトによって異なる）。
2. Python パッケージで upstream リポジトリが特定できない場合は
   `https://pypi.org/project/<package>/` を `WebFetch` すると GitHub リポジトリへの
   リンクが見つかることが多い。

**調査のポイント:**

- Breaking changes（互換性のない変更）があるか
- Deprecation（非推奨化）された API があるか
- セキュリティ修正が含まれるか
- パフォーマンス改善や新機能で有用なものがあるか

changelog が長い場合は、更新前バージョンから更新後バージョンまでの範囲に絞って確認する。
minor/patch 更新は通常 breaking changes のリスクが低いが、major 更新は特に慎重に確認する。

### Step 3: コード影響分析

更新対象パッケージがリポジトリ内でどのように使われているかを `Grep` ツールで調査する。

**間接依存の場合:**
`dependency-type: indirect` のパッケージ、およびコード内で直接 import されていない
パッケージは間接依存（transitive dependency）である。
その場合、ロックファイル（`uv.lock` など）から依存元ライブラリを特定し、
依存元がどのようにそのパッケージを利用しているかまで追跡して影響分析を行うこと。
「直接 import していないので影響なし」で終わらせない。

**分析のポイント:**

- breaking changes で影響を受ける API を実際に使用しているか
- deprecated になる API を使用しているか
- 使用箇所が多いか少ないか（影響範囲の広さ）

### Step 4: レポートの出力

以下のフォーマットでレポートを出力する:

```
## Dependabot PR レビュー: <パッケージ名> <旧バージョン> → <新バージョン>

### 更新種別
- エコシステム: npm / uv / terraform / github-actions
- 更新タイプ: patch / minor / major
- セキュリティ修正: あり / なし

### 確認すべき変更点

#### Breaking Changes
（あれば記載。なければ「なし」）

#### 注目すべき変更
（以下の観点で該当するものを箇条書きで記載する。該当がなければ「特になし」とだけ書く）
- 有用な新機能や改善点
- 今後のバージョンで予定されている非推奨化
- セキュリティ修正の内容

### コード影響分析
- 使用箇所: N ファイル
- 影響を受ける変更: あり / なし
  - （あれば具体的なファイルパスと該当箇所を記載）

### マージ判定

**判定: マージ可 ✅ / 要確認 ⚠️ / マージ不可 ❌**

理由:
- （判定の根拠を箇条書きで記載）
```

グループ更新の場合は、パッケージごとにセクションを分けるのではなく、
グループ全体として1つのレポートにまとめる。ただし、個別に注意が必要なパッケージがあれば明示する。

### Step 5: レポートのファイル出力

Step 4 のレポート全文を Markdown ファイルに書き出す。

- 出力先: セッションの scratchpad ディレクトリ配下
  （例: `<scratchpad>/dependabot-review-<package>-<version>.md`）
- ファイル名に使う `package` は、`/` や `@` を `_` に置換した安全な文字列に正規化する
- レポート本文はチャットにも出力する。
- 書き出したあと、ファイルの**絶対パス**をユーザーに提示し、
  「GitHub の PR コメント欄に手動で貼り付けてください」と案内する。

GitHub API を使わないため、コメントの自動投稿は行わない。

## マージ判定の基準

**マージ可 ✅**

- patch/minor 更新で breaking changes がない
- 使用している API に影響がない
- セキュリティ修正のみの更新

**要確認 ⚠️**

- deprecated になる API を使用している（すぐには壊れないが、将来対応が必要）
- major 更新だが、使用している API には直接影響がなさそう
- changelog に気になる変更がある

**マージ不可 ❌**

- breaking changes が使用中の API に直接影響する
- 既知の不具合が報告されている新バージョン

判定に迷う場合は「要確認」とし、何を確認すべきかを具体的に記載する。
確信が持てない情報は推測であることを明記する。
