# git 運用ガイド

このリポジトリのブランチ・PR・レビュー・マージ運用をまとめる。各スキルの実行手順は `.claude/skills/<name>/SKILL.md` を正本とする。

<!-- claude-dev-flow の雛形から作成。「高リスク条件」と「重大度の補足」はプロジェクトに合わせて必ず書き換える。 -->

## 運用方針

- **GitHub Flow** を採用し、`main` へ直接 push しない
- 機能・修正ごとにブランチと PR を作る
- 変更リスクに応じた方式でレビューする
- **squash merge + ブランチ削除**を使い、`main` は PR 1 つ = 1 コミットにして revert しやすくする
- GitHub の操作は `gh api`（REST）で行う。`gh issue` / `gh pr create` などは GraphQL を使うため、Claude Code のクラウドセッションでは失敗する（`gh pr diff` は REST なので使える）

## issue の運用

issue は実装を始めるための必須書類ではない。**後で扱う仕事と、実装前に残す価値がある仕様判断の記録**として使う。

### issue を作らない場合

- 今すぐ着手する、やることが明確な小変更
- 1 つの PR で完結する UI 調整・不具合修正・リファクタリング・docs 修正
- 実装しながら安全に決められる内部構造の変更

この場合は直接実装し、PR 本文に目的・変更内容・確認方法を書く。

### issue を作る場合

- 今すぐ着手せず、バックログに残す
- 利用者から見える仕様について判断を残す
- 複数 PR に分かれる
- 下の「高リスク条件」に当たる
- PR で見つかった別件を、現在の差分へ混ぜず後回しにする

高リスク変更では、移行後のデータ、失敗時の扱い、回帰テストを完了条件へ追加する。

迷ったら、今すぐ実装する明確な作業は issue なし、後で思い出す必要がある作業は issue ありとする。

### 作成時の確認

ユーザーが「issue にして」「issue を作って」「起票して」と明示した依頼は、issue 作成までを承認済みとして扱う。重要な仕様判断が残っていなければ、本文を再掲してもう一度承認を求めない。

「issue の形に整理したい」「案を見たい」という依頼では作成せず、本文案を提示する。

明らかな重複がないかは作成前に確認する。ただし、過去の全 issue・PR を網羅的に調査することは通常の必須工程にしない。

本文の型は [Issue Template](../.github/ISSUE_TEMPLATE/issue.md)、AI からの起票手順は `write-issue` スキルを正本とする。

## 通常の開発フロー

### Step 1. 機能ブランチを切る

```bash
git fetch origin main
git switch -c feat/budget-alert origin/main
```

Claude Code のクラウドセッションで作業ブランチが指定されている場合は、それを使う。

#### ブランチ命名規則

| プレフィックス | 用途 | 例 |
| --- | --- | --- |
| `feat/` | 新機能 | `feat/budget-alert` |
| `fix/` | バグ修正 | `fix/token-expiry-handling` |
| `refactor/` | 挙動を変えない整理 | `refactor/extract-auth-service` |
| `chore/` | 依存更新・設定・雑務 | `chore/bump-deps` |
| `docs/` | ドキュメントのみ | `docs/setup-guide` |
| `test/` | テスト追加・修正 | `test/add-auth-tests` |

ブランチ名は `kebab-case`（小文字 + ハイフン）を使う。

### Step 2. 作業 & コミット

論理単位でコミットする。コミットメッセージは日本語でよい。

### Step 3. push して PR を作成

```bash
git push -u origin feat/budget-alert
gh api repos/{owner}/{repo}/pulls -f title='<タイトル>' -f head=feat/budget-alert -f base=main -F body=@<本文のパス>
```

<CI があれば: PR を作成・更新すると GitHub Actions の `<ジョブ名>` が動く。失敗した CI はマージ前に修正する>

### Step 4. レビューする — 変更リスクで方式を選ぶ

変更内容を次の 3 段階に分けて、レビュー方式を選ぶ。**この表と直後の高リスク条件が、リスク判定の唯一の情報源。** 高リスク条件を先に確認し、1 つでも該当すれば高リスク、該当しなければ通常とする。

| 段階 | レビュー方式 | 実行者 |
| --- | --- | --- |
| 軽微 | レビューなし（CI のみ） | — |
| 通常 | 別コンテキストのレビュアー 1 名（`/quick-review`） | Claude が自発起動してよい |
| 高リスク | 3 者独立レビュー（`/independent-review`） | ユーザーが明示的に実行する |

#### 高リスク条件

次のどれか 1 つでも該当する変更は、高リスクとして扱う。**ファイルパスや関数名で機械的に判定できる形で書く。**

<!-- 例。プロジェクトに合わせて書き換える。 -->

- **DB スキーマ・マイグレーション**: `<例: migrations/** / src/db/schema.ts>` に差分がある
- **お金・集計など、結果の正しさがそのまま利用者の損害になる計算**: `<例: src/billing/**>` に差分がある
- **既存データの削除・上書き**: `<例: delete* / update* を追加・変更する>`
- **認証・認可・秘密情報・個人情報**: `<例: src/auth/** / ログに出す値を変える>`
- **ツールチェーンの基準の変更**: `<例: 言語バージョンの下限、整形ツールの設定>`。全ファイルの再整形を招くため、コード変更がなくても高リスクとする

上記に該当しないアプリ・テストのコード変更と、CI 設定・`.claude/**`・`docs/**`・`README.md`・`CLAUDE.md`・依存定義の変更は通常。ただし、意味を変えない Markdown 修正（typo、リンク切れ、表記ゆれ、整形）だけの差分と、高リスク条件に該当しない生成物の再生成だけで手書きコードに差分がない回は軽微。軽微でも PR は作り、CI を通す。

#### 重大度の補足

`/independent-review` と `/quick-review` の重大度表（スキル側にある）を、このプロジェクトのどの事象に当てるかの例。表そのものは置き換えない。

<!-- 例。不要なら節ごと消してよい。 -->

- <例: 請求額が 1 円でもずれる → 重大>
- <例: 管理画面の表示崩れ → 中>

| コマンド | いつ使うか | 起動する人 |
| --- | --- | --- |
| `/quick-review [PR番号]` | 通常リスクの変更を別コンテキストの 1 名でレビュー | Claude が自発起動してよい |
| `/independent-review [PR番号]` | 高リスクの変更を観点別の 3 名でレビュー | ユーザーが明示的に実行 |
| `/security-review` | セキュリティ観点でレビュー | ユーザー |

- `/independent-review` は 3 体を同時起動するため、Claude 側から起動せずユーザーが明示する
- `/independent-review` が壊して確かめる実測を行うのは「テストが実質何も保証していない」系の指摘だけで、それ以外の [致命] [重大] は検証レシピを報告に載せて判断をユーザーへ返す
- `/quick-review` と `/implement` は標準工程を自然文でも動かせるよう、Claude が自発起動してよい

指摘を直したら同じブランチへ再 push する。PR は自動で更新される。

### Step 5. squash merge + ブランチ削除

`/merge` を使う。手で行う場合:

```bash
gh api -X PUT repos/{owner}/{repo}/pulls/<番号>/merge -f merge_method=squash -f sha=<head の SHA>
gh api -X DELETE repos/{owner}/{repo}/git/refs/heads/<ブランチ>
```

積み上げ PR の親を消す前には、必ず子 PR の base を `main` に付け替える（下のトラブルシューティング）。

## スキルで通す — `/write-issue`・`/implement`・`/merge`

| コマンド | 通す範囲 | 起動する人 |
| --- | --- | --- |
| `/write-issue` | 要望の整理から issue 作成まで | Claude が自発起動してよい |
| `/implement <issue 番号>` | Step 1〜3（ブランチ作成から PR 作成まで） | Claude が自発起動してよい |
| `/merge [PR 番号]` | Step 5（squash merge からローカルの `main` 最新化まで） | ユーザーが明示的に実行 |

`/merge` はユーザーがスラッシュコマンドとして明示実行したときだけ起動し、「マージしていいよ」などの自然文からは起動しない。base が `main` の PR だけを扱い、fork 由来の head ブランチは削除しない。実装もレビューも修正もせず、落ちた CI も直さない。

## トラブルシューティング

### 積み上げ PR の親をマージすると子 PR がクローズされる

子 PR の base が親ブランチのまま REST API や `git push origin --delete` で親の ref を消すと、子 PR は base が `main` へ付け替わるのではなくクローズされる。クローズ後は base が無いため reopen も base 変更も通らない。

親を消す前に、先に子の base を付け替える。

```bash
gh api -X PATCH repos/{owner}/{repo}/pulls/<子PR> -f base=main   # 先にこれ
gh api -X DELETE repos/{owner}/{repo}/git/refs/heads/<親ブランチ>
```

### 浅いクローンで `origin/main...HEAD` が `no merge base` になる

クラウドセッションのクローンは履歴が浅い。`git fetch --depth=200 origin main` で main の履歴を足してから取り直す。現在のブランチ名を足すのは、そのブランチがリモートにも在る場合だけにする（無いブランチ名を渡すと fetch 全体が失敗する）。
