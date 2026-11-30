---
name: merge
description: レビュー済みの PR を squash マージし、ブランチを片付けてローカルの既定ブランチを最新化する。ユーザーが `/merge` を明示実行したときだけ使い、自然文からは起動しない。
argument-hint: "[PR番号]"
arguments: pr
disable-model-invocation: true
allowed-tools:
  - Bash(git rev-parse:*)
  - Bash(git status:*)
  - Bash(git branch:*)
  - Bash(git fetch:*)
  - Bash(git log:*)
  - Bash(git merge --ff-only:*)
  - Bash(git worktree list:*)
  - Bash(gh api:*)
  - ExitWorktree
---

PR を squash マージし、ブランチを消して `main` を最新化します。**マージ後の後始末までで終わります** — 実装もレビューも修正もしません。

PR: `$pr`

以下の `main` は既定ブランチです。`CLAUDE.md` の「開発コマンド」で別の既定ブランチが指定されていれば読み替えます。

GitHub の操作はすべて `gh api`（REST）で行います。`gh pr merge` / `gh pr view` / `gh pr checks` / `gh pr edit` / `gh repo view` は GraphQL を使うため、クラウドセッションでは失敗します。`{owner}/{repo}` は `gh api` が現在のリポジトリの remote から埋めます。

## 0. `/merge` の実行を承認として扱う

ユーザーが `/merge` を実行したことをマージまでの承認として扱います。本文を再掲して確認し直しません。レビュー済みかどうかも聞き返しません。`disable-model-invocation: true` を維持し、自然文からこのスキルを起動しません。

worktree の削除は別です。ユーザーが「ワークツリーも消していいよ」と明示したときだけ手順 6 を実行します。

## 1. 対象 PR を決める

`$pr` の先頭の `#` を落として判定します。

- **数値** → その PR
- **空** → 現在のブランチの PR。`gh api 'repos/{owner}/{repo}/pulls?state=open&head=<owner>:<現在のブランチ>' --jq '.[].number'` で探し、0 件なら伝えて終了、2 件以上なら一覧を出して番号の指定を求めて終了

対象を決めたら、次で状態を取ります。

```bash
gh api repos/{owner}/{repo}/pulls/<番号> --jq '{
  number, title, state, merged, draft, mergeable, mergeable_state,
  head_ref: .head.ref, head_sha: .head.sha, head_repo: .head.repo.full_name,
  base_ref: .base.ref, base_repo: .base.repo.full_name }'
```

`head_repo` と `base_repo` が異なる（または `head_repo` が `null`）なら **fork 由来の PR** として扱います。

PR が見つからない、または `state` が `open` でないときは、そのまま伝えて終了します。作り直しません。

## 2. マージできる状態か外部変更前に確かめる

CI の結果は head のコミットに対して取ります。GitHub Actions は check-runs、外部 CI は commit status に載るので、両方見ます。

```bash
gh api 'repos/{owner}/{repo}/commits/<head_sha>/check-runs?per_page=100' \
  --jq '.check_runs[] | "\(.name)\t\(.status)\t\(.conclusion)"'
gh api repos/{owner}/{repo}/commits/<head_sha>/status \
  --jq '"total=\(.total_count) state=\(.state)", (.statuses[] | "\(.context)\t\(.state)")'
```

commit status は `total_count` が 0 のとき `state` が `pending` を返します。**`total=0` なら commit status は「無し」として扱い、pending と判定しないこと。**

次の順序で判定します。

1. `base_ref` が `main` 以外 — このスキルは main 向け PR だけを扱うと伝えて終了
2. `draft` が `true` — draft 解除後にやり直すよう伝えて終了
3. check-run の `conclusion` が `failure` / `timed_out` / `cancelled` / `action_required`、または commit status に `failure` / `error` がある — どれが落ちたかを伝えて終了
4. check-run の `status` が `completed` 以外、または commit status に `pending` がある — 実行中のチェックを伝え、完了後に `/merge` を再実行するよう案内して終了
5. `mergeable` が `null`（GitHub が計算中） — 数秒おいて手順 1 の取得をやり直す。2 回取り直しても `null` なら伝えて終了
6. `mergeable` が `false` — main との衝突を伝えて終了
7. `mergeable_state` が `clean` / `has_hooks` 以外 — GitHub が示した状態（`blocked` = 必須レビューや保護ルール未充足、`behind` = main の取り込みが必要、など）を伝えて終了。`unstable`（必須でないチェックの失敗）は手順 3 で止まっているはずなので、ここに来たら落ちたチェック名を添えて終了

すべての条件を通るまで、手順 3 以降の外部状態を変更しません。

**落ちた CI をこのスキルの中で直しません。** 直すのは実装側の仕事です。

## 3. 積み上げ PR があれば先に付け替える

fork 由来でないときだけ、このブランチを base にしている open PR を探します。fork の head ブランチは本家リポジトリの base になれず、同名の本家ブランチを検索すると無関係な PR を付け替えうるためです。

```bash
gh api 'repos/{owner}/{repo}/pulls?state=open&base=<head_ref>&per_page=100' --jq '.[] | "#\(.number) \(.title)"'
```

該当があれば、番号を控え、**ブランチを消す前に**1 件ずつ付け替えます。付け替えに成功した番号も記録します。

```bash
gh api -X PATCH repos/{owner}/{repo}/pulls/<子PR番号> -f base=main --jq .base.ref
```

途中で 1 件でも失敗したら、成功済みの子 PR をすべて元の親ブランチへ戻して終了します。

```bash
gh api -X PATCH repos/{owner}/{repo}/pulls/<成功済みの子PR番号> -f base=<head_ref> --jq .base.ref
```

戻せなかった子 PR があれば、その番号と現在の base を報告します。子 PR の付け替えがすべて完了するまで親 PR をマージしません。

順番を逆にすると子 PR は base が付け替わらず**クローズされ、reopen も base の変更も通らなくなります**。GitHub が子 PR を自動で付け替えるのは Web UI の Delete branch などに限られ、REST API の ref 削除はその経路を通りません。

squash 後の main と子ブランチの変更箇所が重なるとコンフリクトすることがあります。親 PR のマージ後に子 PR の状態を取り直し、実際にコンフリクトしている場合だけ rebase が別途要ると手順 7 で報告します。

## 4. マージする

```bash
gh api -X PUT repos/{owner}/{repo}/pulls/<番号>/merge -f merge_method=squash -f sha=<head_sha>
```

`sha` を渡すので、手順 1 で確認した head から更新されていればマージは失敗します。新しい head の CI と状態を確認し直さず、そのままマージしません。

API が失敗した、または結果が不明な場合は、最初に `gh api repos/{owner}/{repo}/pulls/<番号> --jq '{state, merged}'` で実際の状態を取り直します。

- `merged` が `true` — 子 PR の base は `main` のままにし、未完了のブランチ削除と `main` 最新化を続ける
- `merged` が `false` — 手順 3 で付け替えた子 PR をすべて元の base に戻し、親 PR をマージできなかった理由（API の応答本文）と rollback の結果を報告して終了

マージされていないのに子 PR を `main` 向きのまま残しません。rollback に失敗した子 PR があれば、その番号と現在の base を明記します。

fork 由来でないときだけ、マージ成功後に head ブランチを削除します。

```bash
gh api -X DELETE repos/{owner}/{repo}/git/refs/heads/<head_ref>
```

リポジトリ設定の「マージ後にブランチを自動削除」が有効なら、すでに消えていて 404 / 422 が返ります。その場合は削除済みとして扱います。fork 由来のときは DELETE を実行しません。本家の同名 ref を誤って消さないため、fork 側のブランチは残し、手順 7 でその旨を報告します。

## 5. ローカルの `main` を最新化する

```bash
git fetch origin main
```

- 現在のブランチが `main` で、`git status --porcelain` が空 → `git merge --ff-only origin/main`。失敗したら（ローカルに未 push のコミットがある）伝えて、そのまま残す
- 現在のブランチが `main` 以外 → 何もしない（作業中のブランチを勝手に切り替えない）。`git worktree list` に `main` を checkout している worktree があれば、そのパスで `git merge --ff-only origin/main` を実行すると最新化できる、と報告に添える

ローカルの `main` ブランチを強制的に書き換えません。

## 6. worktree を片付ける — 明示されたときだけ

手順 0 でユーザーが worktree の削除まで頼んでいて、かつ現在地が Claude Code の worktree（`.claude/worktrees/` 配下）のときだけ実行します。そうでなければ worktree は触りません。

`git status --porcelain` と `git rev-parse HEAD` を先に見ます。未コミットの差分や未追跡ファイルがある、またはローカル HEAD が手順 1 で控えた `head_sha` と異なる場合は、**消す前に**破棄対象を列挙してユーザーに確認します。追加の破棄を承認されなければ worktree を残します。

クリーンかつ HEAD が `head_sha` と一致する場合は、PR に含まれたコミットだけが残っているため、`ExitWorktree` を `action: "remove", discard_changes: true` で呼びます。

## 7. 報告する

付け替えた子 PR があれば、親 PR のマージ後に `gh api repos/{owner}/{repo}/pulls/<子PR番号> --jq '{number, title, mergeable, mergeable_state}'` で状態を取り直します。

- マージした PR の番号とタイトル
- 削除したブランチ、または fork 由来などで削除しなかった理由
- 更新後の `origin/main` の tip（`git rev-parse --short origin/main`）と、ローカルの `main` を更新したかどうか
- 付け替えた子 PR があれば、その番号と再取得した状態。実際にコンフリクトしている場合だけ「rebase が別途要る」旨
- 片付けた worktree、または残した理由

## 規約はここに写さない

リスク判定表とレビュー方式、ブランチ命名はプロジェクトの `docs/git-workflow.md` が正本です。ここに書くのはマージと後始末の手順だけです。
