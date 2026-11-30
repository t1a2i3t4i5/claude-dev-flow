# CLAUDE.md

このリポジトリは、Claude Code 用の開発フロー（スキル・レビュアー・雛形）を複数のプロジェクトへ配るための置き場。概要・導入手順・構成は [README.md](README.md) を参照すること。

## 破ると静かに壊れる約束

- `plugins/dev-flow/skills/` と `agents/` にプロジェクト固有の内容（言語・フレームワーク・コマンド・ファイルパス・業務ルール）を書かない。固有の内容は導入先の `CLAUDE.md` と `docs/` に置き、スキルからは「読め」とだけ参照する。例に出すパスやコマンドは複数言語に通じる一般的なものにする
- スキルとレビュアーが導入先から読む節名（`CLAUDE.md` の「開発コマンド」「触る前に読むもの」「破ると静かに壊れる約束」、`docs/git-workflow.md` の「高リスク条件」「重大度の補足」「ブランチ命名規則」）を変えるときは、`templates/`、`scripts/install.sh` の前提チェック、README の「導入したあとに埋めるもの」表を同じコミットで揃える。片方だけ変えると、導入済みのプロジェクトでスキルが節を見つけられなくなる
- GitHub の操作は `gh api`（REST）で書く。`gh issue` / `gh pr create` / `gh pr view` / `gh pr list` / `gh pr merge` / `gh pr checks` / `gh pr edit` / `gh repo view` は GraphQL を使うため、クラウドセッションでは失敗する。`gh pr diff` は REST なので使ってよい
- スキル内の相対リンク（`../../../docs/...`）を使わない。プラグインとして入れた場合と `install.sh` で入れた場合で位置が変わるため、導入先のファイルは「プロジェクトの `docs/git-workflow.md`」のようにリポジトリルートからのパスで書く
- エージェントを呼ぶ `subagent_type` は名前空間なし（`reviewer-quick`）で書く。`install.sh` で入れた場合はこれでしか解決されない
- 重大度表の正本は `plugins/dev-flow/skills/independent-review/SKILL.md` だけ。`quick-review` からは参照させ、写さない
- 配布物を変えたら `plugins/dev-flow/.claude-plugin/plugin.json` の `version` を上げる（導入先の `.claude/dev-flow-version` に記録され、どの版を入れたかの手掛かりになる）
- `templates/` を変えても、導入済みのプロジェクトには反映されない（`install.sh` は既存ファイルを上書きしない）。導入済みのプロジェクトに必要な変更なら、README か変更内容の説明で手作業の追従を案内する

## 確かめ方

```bash
# 一時的な git リポジトリに導入して、配布・雛形・版の記録・前提チェックを確かめる
tmp=$(mktemp -d) && git -C "$tmp" init -q && scripts/install.sh "$tmp" && ls -R "$tmp/.claude" && cat "$tmp/.claude/dev-flow-version"
```

`bash -n scripts/install.sh` で構文を、`shellcheck scripts/install.sh`（入っていれば）で警告を確かめる。

## 言語設定

- 常に日本語で会話する
- コメントも日本語で記述する
- ドキュメントも日本語で生成する
