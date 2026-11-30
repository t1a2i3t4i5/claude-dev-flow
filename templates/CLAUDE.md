# CLAUDE.md

このファイルは、コードを読んでも分からず、破ると静かに壊れる約束の索引。約束の本文・理由・過去の事故はリンク先を正本とする。

<!--
claude-dev-flow の雛形から作成。<...> を埋め、使わない節は消してよい。
ただし「開発コマンド」「触る前に読むもの」「破ると静かに壊れる約束」の 3 節は
dev-flow のスキルとレビュアーが読むので、見出し名を変えずに残すこと。
-->

## プロジェクト概要

<何を作っているかを 2〜3 行で。機能・技術スタック・環境は README.md を参照させる>

## 開発コマンド

dev-flow のスキル（`/implement`・`/independent-review` など）はこの表を読んでコマンドを実行する。使わない行は「なし」と書く。

| 用途 | コマンド |
| --- | --- |
| 既定ブランチ | `main` |
| セットアップ（依存の取得） | `<例: npm ci / uv sync / go mod download / bundle install>` |
| テスト（全件） | `<例: npm test / uv run pytest / go test ./...>` |
| テスト（1 ファイル） | `<例: npx vitest run <path> / uv run pytest <path> / go test ./<pkg>>` |
| 静的解析・型検査 | `<例: npm run lint && npx tsc --noEmit / uv run ruff check . / go vet ./...>` |
| 整形 | `<例: npx prettier --write <path> / uv run ruff format <path> / gofmt -w <path>>` |
| 生成物の再生成 | `なし` |
| テストの打ち切り時間 | `10 分` |

## アーキテクチャ

<データや依存の流れを 1〜2 行で。例: `routes → services → repositories → DB` の一方向。routes から repositories を直接呼ばない>

ディレクトリ構成は [README.md](README.md) を参照すること。

## 触る前に読むもの

| 触るもの | 読む文書 |
| --- | --- |
| アプリのコード全般 | [docs/design-notes.md](docs/design-notes.md)（設計上の約束・理由・過去の事故） |
| テスト | [docs/testing.md](docs/testing.md)（テスト規約と、破っても緑のまま通る落とし穴） |
| ブランチ・PR・レビュー・マージ | [docs/git-workflow.md](docs/git-workflow.md)（リスク判定表を含む） |
| issue | [docs/git-workflow.md](docs/git-workflow.md)（運用基準）、[.github/ISSUE_TEMPLATE/issue.md](.github/ISSUE_TEMPLATE/issue.md)（本文の型） |
| コマンド・環境・ディレクトリ構成 | [README.md](README.md) |

## 破ると静かに壊れる約束

<!--
1 行 1 約束で、結論だけを書く。理由と過去の事故は docs/design-notes.md に書き、ここから参照する。
「静かに壊れる」= 破ってもテスト・静的解析・ビルドが緑のまま通るもの。コンパイラが止めてくれるものは書かない。
-->

- `.claude/skills/` の `write-issue` `implement` `quick-review` `independent-review` `merge` と `.claude/agents/reviewer-*.md` は claude-dev-flow からの配布物。直接編集せず、claude-dev-flow 側を直して、claude-dev-flow の `scripts/install.sh` で取り込み直す（版は `.claude/dev-flow-version`）
- <例: 金額は整数（最小単位）で持ち、浮動小数を使わない（詳細は `docs/design-notes.md`）>
- <例: 日付の範囲指定は半開区間 `[開始, 終了)` で統一する>

## git 運用

ブランチ・PR・レビュー・マージは [docs/git-workflow.md](docs/git-workflow.md) を参照すること。
レビュー方式は変更リスクの 3 段階で選び、同文書の判定表に従うこと。

## 言語設定

- 常に日本語で会話する
- コメントも日本語で記述する
- エラーメッセージの説明も日本語で行う
- ドキュメントも日本語で生成する
