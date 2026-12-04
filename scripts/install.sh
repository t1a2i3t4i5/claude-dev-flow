#!/usr/bin/env bash
# claude-dev-flow を対象プロジェクトへ導入・更新する。
#
# 使い方:
#   scripts/install.sh <導入先プロジェクトのパス>
#
# やること:
#   1. plugins/dev-flow/skills/* と agents/*.md を <導入先>/.claude/ にコピーする（毎回上書き）
#      前回の導入で配った物のうち、今回の配布に無くなった物は削除する
#   2. templates/ の中身を <導入先> にコピーする（既に在るファイルは上書きしない）
#   3. <導入先>/.claude/dev-flow-version に版と配布物の一覧を書く
#
# 配布物（1 の対象）は導入先で直接編集しない。直すときは claude-dev-flow 側を直して再実行する。

set -euo pipefail

src_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
plugin_dir="$src_root/plugins/dev-flow"
templates_dir="$src_root/templates"

if [[ $# -ne 1 ]]; then
  echo "使い方: $0 <導入先プロジェクトのパス>" >&2
  exit 2
fi

target=$(cd "$1" && pwd)

if ! git -C "$target" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  echo "導入先が git リポジトリではありません: $target" >&2
  exit 1
fi
if [[ $target == "$src_root" ]]; then
  echo "claude-dev-flow 自身には導入できません" >&2
  exit 1
fi

version_file="$target/.claude/dev-flow-version"

# --- 1. 配布物（スキル・エージェント） -------------------------------------

# 前回配った物を消す（今回の配布に無くなった物を残さないため）
if [[ -f $version_file ]]; then
  while IFS= read -r line; do
    case $line in
      "managed: "*)
        rel=${line#managed: }
        # .claude/skills/<名前> と .claude/agents/<名前>.md の 1 階層だけを消す。
        # 名前に / が入る行（../../src など）や . / .. は、記録が壊れているとみなして触らない
        case $rel in
          .claude/skills/*|.claude/agents/*.md) ;;
          *) echo "不正な記録を無視: $line" >&2; continue ;;
        esac
        name=${rel#.claude/*/}
        if [[ -z $name || $name == */* || $name == . || $name == .. ]]; then
          echo "不正な記録を無視: $line" >&2
          continue
        fi
        rm -rf -- "${target:?}/$rel"
        ;;
    esac
  done <"$version_file"
fi

mkdir -p "$target/.claude/skills" "$target/.claude/agents"
managed=()

for skill in "$plugin_dir"/skills/*/; do
  name=$(basename "$skill")
  rm -rf -- "${target:?}/.claude/skills/$name"
  cp -R "$skill" "$target/.claude/skills/$name"
  managed+=(".claude/skills/$name")
  echo "配布: .claude/skills/$name"
done

for agent in "$plugin_dir"/agents/*.md; do
  name=$(basename "$agent")
  cp "$agent" "$target/.claude/agents/$name"
  managed+=(".claude/agents/$name")
  echo "配布: .claude/agents/$name"
done

# --- 2. 雛形（在るものは上書きしない） ---------------------------------------

while IFS= read -r -d '' file; do
  rel=${file#"$templates_dir"/}
  dest="$target/$rel"
  if [[ -e $dest ]]; then
    echo "既存のため雛形を置かず: $rel"
  else
    mkdir -p "$(dirname "$dest")"
    cp "$file" "$dest"
    echo "雛形を追加: $rel"
  fi
done < <(find "$templates_dir" -type f -print0 | sort -z)

# --- 3. 版の記録 -----------------------------------------------------------

plugin_version=$(sed -n 's/.*"version"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' \
  "$plugin_dir/.claude-plugin/plugin.json" | head -n 1)
source_commit=$(git -C "$src_root" rev-parse --short HEAD 2>/dev/null || echo "unknown")

{
  echo "# claude-dev-flow から scripts/install.sh で導入した配布物の記録。手で編集しない。"
  echo "version: ${plugin_version:-unknown}"
  echo "source_commit: $source_commit"
  for rel in "${managed[@]}"; do
    echo "managed: $rel"
  done
} >"$version_file"

echo
echo "完了: dev-flow ${plugin_version:-unknown} ($source_commit) を $target に導入しました"

# --- 導入先の前提を確かめる -------------------------------------------------

warn=0
if ! grep -q '^## 開発コマンド' "$target/CLAUDE.md" 2>/dev/null; then
  echo "注意: CLAUDE.md に「## 開発コマンド」節がありません。templates/CLAUDE.md を参考に追加してください" >&2
  warn=1
fi
if ! grep -q '高リスク条件' "$target/docs/git-workflow.md" 2>/dev/null; then
  echo "注意: docs/git-workflow.md に「高リスク条件」がありません。templates/docs/git-workflow.md を参考に追加してください" >&2
  warn=1
fi
if grep -rqs '<例:' "$target/CLAUDE.md" "$target/docs/git-workflow.md"; then
  echo "注意: CLAUDE.md または docs/git-workflow.md に未記入の <例: ...> が残っています" >&2
  warn=1
fi
if [[ $warn -eq 0 ]]; then
  echo "前提の確認: 問題なし"
fi
