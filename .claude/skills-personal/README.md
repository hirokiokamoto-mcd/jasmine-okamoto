# skills-personal

個人用の Claude Code skill を置く場所です。

## このフォルダの位置づけ

- **チーム共有スキル**: `.claude/skills/` 配下に置かれ、Claude Code が自動的に読み込みます。
- **個人用スキル（このフォルダ）**: 各メンバーが自由に追加できる領域です。Claude Code はこのフォルダを読み込みません。

「まだチーム共通にするほど熟していない」「自分の作業ドメイン専用」といったスキルを気軽に push するための場所です。PJ ごとに使いたいスキルを導入（シンボリックリンクを張る／コピー）して利用する想定です。

## 命名規則

`skills-personal/<github-username>/<skill-name>/SKILL.md` に個人用のスキルを追加してください。

```
.claude/skills-personal/
├── README.md
├── user-1/
│   ├── sync-pr/       # PR 作成スキル
│   │   └── SKILL.md
│   └── analyze/       # データ分析スキル
│       └── SKILL.md
└── user-2/
    └── review/        # レビュースキル
        └── SKILL.md
```

## Claude に使わせるには

Claude Code は `.claude/skills/` 配下のみを読みます。個人スキルを導入したいときは、以下のいずれかで `.claude/skills/` に配置してください。

**A: コピー方式**

```bash
# プロジェクトルートで実行
cp -r .claude/skills-personal/<github-username>/<skill-name> .claude/skills/<skill-name>
```

注：元ファイルと複製の二重管理になるため、編集したら再コピーが必要です。

**B: シンボリックリンク方式**

```bash
# プロジェクトルートで実行
ln -s ../skills-personal/<github-username>/<skill-name> .claude/skills/<skill-name>
```

注：環境によっては動作しない可能性があるので、動作確認しておくことを推奨します。
