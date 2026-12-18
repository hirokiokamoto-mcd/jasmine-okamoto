# mcd-python-template

Python プロジェクト向けのテンプレートリポジトリです。

## 使い方

1. 画面上部の「[Use this template](https://github.com/new?owner=mc-digital&template_name=mcd-python-template&template_owner=mc-digital)」ボタンをクリックします。
2. 新しいプロジェクトの名前と説明を入力します
3. GitHub Actions による初期セットアップが完了するまで待ちます
   - このプロセスではテンプレートを処理し、新しいリポジトリに不要なファイルを削除します
4. セットアップが完了したら、新しいリポジトリをクローンします
5. プロジェクトに合わせて、README ファイルの内容等、必要なプレースホルダーを調整してください

> [!WARNING]
>
> **重要な注意事項**
>
> - **フォークしないでください** - このテンプレートは「[Use this template](https://github.com/new?owner=mc-digital&template_name=mcd-python-template&template_owner=mc-digital)」機能での使用を前提としています
> - 新しいプロジェクトをクローンする前に、必ず GitHub Actions の初期実行が完了していることを確認してください
> - このセクションは新しいプロジェクトでは自動的に削除されます

<!-- 本行よりも上に記載した内容は、初期セットアップが完了した際に削除されます。 -->

---

## ディレクトリ構成

```
├── src                         # 自作パッケージ・実行スクリプトの配置先
├── tests                       # テストコード
├── .vscode                     # VSCode 設定サンプル
├── .cursor                     # Cursor の各種設定
├── .pre-commit-config.yaml     # prek の設定ファイル
├── mise.toml                   # mise の設定ファイル
├── mise.lock                   # mise のロックファイル
├── Makefile
├── README.md
├── pyproject.toml
└── uv.lock
```

## はじめに

### Python 環境のセットアップ

開発に必要なツールと Python 環境は [mise](https://mise.jdx.dev/) でまとめて導入できます。
まずは [公式ドキュメント](https://mise.jdx.dev/getting-started.html) に従って mise をインストールし、以下のコマンドを実行してください。

```sh
mise trust
mise install
```

Python の依存ライブラリの管理には [uv](https://docs.astral.sh/uv/) を使用します。以下で依存関係をインストールできます。

```sh
uv sync --frozen --all-extras
```

### pre-commit (prek) のセットアップ

コード品質維持のため [prek](https://prek.j178.dev/) を導入しています。mise により prek はインストール済みなので、以下のコマンドでフックを設定してください。

```sh
prek install -f
```

設定ファイルは [`.pre-commit-config.yaml`](.pre-commit-config.yaml) にあります。

## 開発フロー

リンターやフォーマッターは [`Makefile`](Makefile) に定義された各種コマンドで実行できます。`make` または `make all` で一括実行することも可能です。

## シークレットスキャン

シークレットの混入を防ぐため、[betterleaks](https://github.com/betterleaks/betterleaks) によるスキャンを pre-commit（ステージ差分）と CI の 2 層で実行しています。betterleaks は `mise.toml` で管理し、ルールの除外設定は [`.betterleaks.toml`](.betterleaks.toml) に置いています。

CI は 2 つの workflow に分かれています。

- `Secret Scan`: 全ブランチの push で走ります。スキャン範囲は `main` からの差分コミットだけです（`main` への push だけは全履歴）。範囲を絞らないと他人の未マージブランチの検出まで拾い、自分が持ち込んでいない値で落ちます。PR の有無を問わず push 時点で走るのは、push した時点で漏洩が成立するためです
- `Secret Scan (All Refs)`: 日次で全 ref をスキャンします。`Secret Scan` では拾えない「すでに push 済みで、今後更新されないブランチ」に残った漏洩を継続監視します

検知された場合は、まずそれが本物のシークレットかどうかを確認してください。本物であれば、どちらの層で検知された場合も直ちにローテーション（無効化）してください。そのうえでの手順は、検知された層によって異なります。

### pre-commit で検知された場合

まだコミットされていないため、fingerprint が確定していません。

- 本物の場合: ローテーションしたうえで、値をステージ差分から取り除いてください
- 誤検知・意図的にコミットしている公開値の場合: 該当行の末尾に `# betterleaks:allow` を付けて除外してください。コメントを書けないファイルの場合は、次の「今後もファイルに残り続ける値」の手順に従ってください

### CI で検知された場合

対処は、その値が今後もファイルに残り続けるかどうかで分かれます。

#### 今後もファイルに残り続ける値（設定に置いたままにする公開値）

[`.betterleaks.toml`](.betterleaks.toml) の allowlist に値そのものを登録するか、該当行の末尾に `# betterleaks:allow` を付けてください。どちらも commit SHA に依存しません。行末コメントを書けない形式のファイルでは allowlist を使います。

この種の値に fingerprint は使えません。fingerprint は commit SHA を含みます。squash merge や rebase merge では別の SHA で、マージコミットで取り込んだ場合は `-m` によりマージコミット自身の SHA でもその行が検出されるため、PR 中に追加した fingerprint はマージ後に効かなくなります。

値は完全な形で登録してください。先頭の一部だけにすると事実上のパターン除外になり、本来検出したい値まで通してしまいます。

#### 過去の履歴にしか残らない値（削除済み・ローテーション済み）

[`.betterleaksignore`](.betterleaksignore) に fingerprint を追加してください。該当コミットはもう変わらないため、SHA を含む fingerprint で問題ありません。

fingerprint はローカルで次のコマンドを実行して取得します。`--log-opts` は CI と揃えてください。省略すると `git log --all` になるうえマージコミットが走査されず、CI が検出した fingerprint を再現できません。

```sh
betterleaks git . --redact --log-opts="-m --all" -f json -r /tmp/betterleaks.json
```

出力した JSON の `Fingerprint` をそのまま使えます。

`.betterleaksignore` に fingerprint を追加する際は、**直前の行に「なぜ ignore してよいのか」をコメントで必ず残してください**（行末コメントは fingerprint の一部として解釈されるため使えません）。

```
# 誤って OpenAI API Key をコミット、ローテーション済み (2026-07-23)
<commit>:<path>:<rule>:<line>
```

## Tips

### ツールのバージョンの更新

ツールのバージョンは `mise use` で変更し、続けて `mise lock` を実行してください。

```sh
mise use uv@0.13.6
mise lock
```

`mise use` は `mise.toml` と `mise.lock` を一緒に更新しますが、Python など一部のツールでは、手元のプラットフォームのチェックサムを、インストールしたファイルから計算した値（`blake3:`）で記録します。`mise lock` を実行すると、ほかのプラットフォームと同じく配布元の値（`sha256:`）になります。`mise.toml` を直接編集した場合も、`mise lock` を実行してください。

CI は `mise.lock` に記録されたダウンロード URL とチェックサムでツールをインストールします。`mise lock` を実行して `mise.lock` が変わる状態だと、CI（`GitHub Actions CI` workflow）が失敗します。

### Dockerfile のベースイメージの更新

uv と Python は、`mise.toml` のバージョンと [`Dockerfile`](Dockerfile) のベースイメージのタグを同じにしてください。一致しない場合は CI（`Docker CI` workflow）が失敗します。`mise.toml` のバージョンに対応する `FROM` は次のとおりです。

- uv: `ghcr.io/astral-sh/uv:<version>@sha256:...` の 1 箇所
- Python: `python:<version>@sha256:...` と `python:<version>-slim@sha256:...` の 2 箇所（2 箇所とも同じバージョンにします）

自分でバージョンを上げるときは、[ツールのバージョンの更新](#ツールのバージョンの更新) の手順で `mise.toml` と `mise.lock` を更新してから、`Dockerfile` の `FROM` を同じバージョンに更新します。タグと一緒に、`@sha256:` に続く digest も新しいタグのものに更新してください（CI は digest までは確かめません）。次のコマンドが `<image>:<version>@sha256:...` の形式で出力するので、`FROM` の後ろのイメージ指定をそのまま置き換えてください。

```sh
docker buildx imagetools inspect ghcr.io/astral-sh/uv:0.13.6 --format 'ghcr.io/astral-sh/uv:0.13.6@{{.Manifest.Digest}}'
docker buildx imagetools inspect python:3.13.18 --format 'python:3.13.18@{{.Manifest.Digest}}'
docker buildx imagetools inspect python:3.13.18-slim --format 'python:3.13.18-slim@{{.Manifest.Digest}}'
```

Dependabot がベースイメージを更新した PR では、`Dockerfile` だけが変わります。バージョンが上がる PR では Docker CI が失敗するので、その PR のブランチで [ツールのバージョンの更新](#ツールのバージョンの更新) の手順を行い、`mise.toml` と `mise.lock` を `Dockerfile` と同じバージョンにそろえてください。digest だけが変わる PR では不要です。

`ghcr.io/astral-sh/uv` のバージョンを上げる PR は、そのバージョンの公開から 7 日たつまでマージしないでください。Dependabot は ghcr.io の公開日を取得できないため cooldown（7 日）が効かず、公開直後のバージョンで PR が作られることがあります。`mise.toml` の `minimum_release_age` も、`mise use uv@0.13.6` のようにバージョンを指定した場合は効きません。公開日は [uv のリリース一覧](https://github.com/astral-sh/uv/releases) で確認できます。

### Python バージョンの更新

Python のバージョンを上げる場合は、次をすべて行ってください。

1. `mise.toml` と `mise.lock` を更新する（[ツールのバージョンの更新](#ツールのバージョンの更新) を参照）
2. `Dockerfile` の Python の `FROM` を、タグと digest ごと更新する（[Dockerfile のベースイメージの更新](#dockerfile-のベースイメージの更新) を参照）
3. マイナーバージョン（3.13 から 3.14 など）を上げる場合は、`pyproject.toml` 内の以下を修正し、`uv lock` を実行する
   - `[project]` セクションの `requires-python`
   - `[tool.ruff]` セクションの `target-version`

### Dockerfile の lint

[`Dockerfile`](Dockerfile) には CI（`Docker CI` workflow）で [hadolint](https://github.com/hadolint/hadolint) と BuildKit のチェック（`docker build --check`）を掛けています。hadolint は CI も手元も `mise.toml` のバージョンを使うので、次のコマンドで CI と同じ確認ができます。

```sh
hadolint Dockerfile
docker build --check .
```

通常の `docker build` では BuildKit のチェック違反は警告で済みますが、CI の `docker build --check` は失敗するので、PR では止まります。

実行ユーザーは `USER 10001` のように UID を数値で指定してください。コンテナランタイムが非 root かどうかを判定できるようにするためで、`USER appuser` や `USER root` のように名前で指定すると hadolint の DL3066 で CI が失敗します。root に戻すときは `USER 0` と書きます。

`USER 10001:10001` のように GID まで書くと、`/etc/group` に登録した補助グループが解決されなくなります。`usermod -aG` などで足したグループを使う場合は、UID だけを指定してください。

### VSCode 設定

`.vscode/settings.json.example` に VSCode 設定のサンプルが入っています。必要に応じて `.vscode/settings.json` としてコピーして利用してください。

## 独自モジュール／パッケージの追加とインポート

1. `src/my_package/my_module.py` のように `src` 配下へモジュールを追加します
2. `pyproject.toml` の `[tool.uv]` から `package = false` を削除し、`[build-system]` と `[tool.hatch.build.targets.wheel]` を以下のように追加します

```toml
[build-system]
requires = ["hatchling"]
build-backend = "hatchling.build"

[tool.hatch.build.targets.wheel]
packages = [
  "src/my_package",
]
```

3. `uv sync` を実行します。

実行スクリプトからは、以下のようにモジュールを参照できます。

```python
from my_package.my_module import my_func
```

### テストからのインポート

初期設定では `pyproject.toml` の `[tool.uv]` に `package = false` が指定されているため、`src` 配下のコードは仮想環境にインストールされません。そのため、テストから `src` 配下のモジュールを import できるように、`pyproject.toml` で次のように `src` にパスを通しています。

```toml
[tool.pytest]
pythonpath = ["src"]
```

上記の手順でパッケージ化した場合は、`pythonpath = ["src"]` の行を削除できます。`[tool.pytest]` の他の設定（`testpaths` など）は残してください。
