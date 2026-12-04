# claude-dev-flow

Claude Code で「issue → 実装 → リスク別レビュー → マージ」を回すための開発フロー一式。言語やフレームワークに依存しない部分だけをまとめ、プロジェクト固有の約束は各プロジェクトの `CLAUDE.md` と `docs/` に書く。

## 入っているもの

| 種類 | 名前 | 役割 | 起動する人 |
| --- | --- | --- | --- |
| スキル | `write-issue` | 曖昧な要望を整理して軽量な issue を作る | Claude が自発起動してよい |
| スキル | `implement` | issue 番号から実装・テスト・PR 作成まで通す | Claude が自発起動してよい |
| スキル | `quick-review` | 通常リスクの差分を別コンテキストの 1 名でレビュー | Claude が自発起動してよい |
| スキル | `independent-review` | 高リスクの差分を観点別の 3 名で独立レビューし、「テストが効いていない」指摘だけ実測する | ユーザーが明示実行 |
| スキル | `merge` | squash マージ、子 PR の付け替え、ブランチ削除 | ユーザーが明示実行 |
| エージェント | `reviewer-quick` | `quick-review` 用の通しレビュアー | スキルから起動 |
| エージェント | `reviewer-correctness` / `reviewer-design` / `reviewer-tests-docs` | `independent-review` 用の観点別レビュアー | スキルから起動 |
| 雛形 | `templates/` | `CLAUDE.md`、`docs/git-workflow.md`・`design-notes.md`・`testing.md`、issue テンプレート、`.claude/settings.json` | 導入時に 1 度だけコピー |

## 考え方

- **CLAUDE.md は約束の索引にする。** 本文・理由・過去の事故は `docs/` に書き、CLAUDE.md からリンクする。書くのは「破ってもテストが緑のまま通る」約束だけ
- **スキルに規約を写さない。** スキルとレビュアーは手順と止まる条件だけを持ち、規約は毎回プロジェクトの文書を読む。写すと片方だけが更新されて陳腐化する
- **レビューは変更リスクの 3 段階で選ぶ。** 軽微はレビューなし、通常は 1 名、高リスクは観点別の 3 名。高リスクの条件はファイルパスで機械的に判定できる形で各プロジェクトに書く
- **レビュアーは既存の判断を読まない。** PR のコメントや issue を読ませず、まだ誰も指摘していない欠陥を探させる。重大度は統一表で依頼元が付ける
- **テストは壊して確かめる。** 書いたテストは実装を壊して赤くなることを実測する。「効いていない」という指摘も壊して真偽を決める
- **GitHub の操作は `gh api`（REST）だけで行う。** `gh issue` や `gh pr create` は GraphQL を使い、Claude Code のクラウドセッションでは失敗するため

## 導入する

### クラウドセッションの場合（推奨）

クラウドセッションは、リポジトリの設定に書いたプラグインのマーケットプレイス（`extraKnownMarketplaces`）を読み込まない。一方、リポジトリにコミットされた `.claude/skills/` と `.claude/agents/` は必ず読み込まれる。そこで **`scripts/install.sh` で配布物を各プロジェクトへコピーしてコミットする**。

導入したいプロジェクトのクラウドセッションで、次のように頼む。

> claude-dev-flow（t1a2i3t4i5/claude-dev-flow）をこのセッションに追加して、`scripts/install.sh` でこのプロジェクトに導入して。そのあと CLAUDE.md の「開発コマンド」と docs/git-workflow.md の「高リスク条件」をこのプロジェクトに合わせて埋めて

Claude が行う手順は次のとおり。

```bash
git clone --depth 1 https://github.com/t1a2i3t4i5/claude-dev-flow <作業用の場所>/claude-dev-flow
<作業用の場所>/claude-dev-flow/scripts/install.sh <導入先プロジェクトのパス>
```

### 手元の PC の場合

上と同じく `install.sh` で導入できる。プラグインとして使うこともできる（この場合スキル名は `/dev-flow:implement` のように名前空間付きになる）。

```bash
claude plugin marketplace add t1a2i3t4i5/claude-dev-flow
claude plugin install dev-flow@claude-dev-flow
```

プラグインとして入れた場合、スキルからレビュアーを呼ぶ名前（`reviewer-quick` など）が名前空間なしで解決されるかは未確認。動かなければ `install.sh` で導入する。

## 導入したあとに埋めるもの

`install.sh` は雛形を「既に在るファイルは上書きしない」でコピーする。既存のプロジェクトでは、雛形を見ながら次を手で足す。

| ファイル | 必要なもの | 読むもの |
| --- | --- | --- |
| `CLAUDE.md` | 「開発コマンド」表（既定ブランチ・セットアップ・テスト・静的解析・整形・生成物・打ち切り時間） | `implement`、`independent-review`、全レビュアー |
| `CLAUDE.md` | 「触る前に読むもの」表、「破ると静かに壊れる約束」 | `implement`、全レビュアー |
| `docs/git-workflow.md` | リスク判定表、**高リスク条件**、ブランチ命名規則、issue の運用、（任意）重大度の補足 | `write-issue`、`implement`、`quick-review`、`independent-review`、`merge` |
| `docs/design-notes.md` | 設計上の約束（約束・理由・確かめ方・過去の事故） | `implement`、`reviewer-design`、`reviewer-quick` |
| `docs/testing.md` | テスト規約（破っても緑になるもの） | `implement`、`reviewer-tests-docs`、`reviewer-quick` |
| `.github/ISSUE_TEMPLATE/issue.md` | issue 本文の型 | `write-issue`、`implement` |

`install.sh` は最後に、「開発コマンド」節・「高リスク条件」・未記入の `<例: ...>` が残っていないかを確かめて表示する。

## 更新する

claude-dev-flow 側を直してから、各プロジェクトで `install.sh` をもう一度実行し、差分をコミットする。配布物（`.claude/skills/` の 5 本と `.claude/agents/reviewer-*.md`）は毎回上書きされ、今回の配布に無くなった物は削除される。雛形は上書きされない。導入した版は `.claude/dev-flow-version` に記録される。

**配布物を導入先で直接編集しない。** 次の更新で消える。プロジェクト固有の事情は配布物ではなく、そのプロジェクトの `CLAUDE.md` と `docs/` に書く。

## 構成

```
claude-dev-flow/
├── .claude-plugin/marketplace.json   # プラグインのマーケットプレイス定義
├── plugins/dev-flow/
│   ├── .claude-plugin/plugin.json    # プラグイン定義（version はここ）
│   ├── skills/                       # 配布するスキル 5 本
│   └── agents/                       # 配布するレビュアー 4 体
├── templates/                        # 新規プロジェクト用の雛形
└── scripts/install.sh                # 導入・更新スクリプト
```
