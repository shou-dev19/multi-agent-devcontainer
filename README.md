# AI Agent Workspace

Claude Code、Codex CLI、Antigravity CLI を同じ Dev Container で利用するための開発環境です。VS Code または Cursor でコンテナを起動すれば、各 CLI をすぐに使い始められます。

## 含まれる主なツール

- [Claude Code](https://code.claude.com/docs/en/overview)
- [Codex CLI](https://learn.chatgpt.com/docs/codex/cli)
- [Antigravity CLI](https://github.com/google-antigravity/antigravity-cli)（`agy`）
- Git、GitHub CLI（`gh`）

コンテナは Node.js 24（Debian Trixie）をベースにしています。

## 使い方

1. このリポジトリをクローンします。
2. VS Code または Cursor でリポジトリを開き、**Reopen in Container** を実行します。
3. コンテナの作成完了後、ターミナルで使いたい CLI を実行します。

```bash
claude
codex
agy
```

初回起動時は、各 CLI の案内に従ってテーマ設定や認証を行ってください。

## 設定の永続化

以下の設定ディレクトリは Docker の名前付きボリュームにマウントされるため、コンテナをリビルドしても認証情報や設定が保持されます。

- Claude Code: `/home/node/.claude`
- Antigravity CLI: `/home/node/.gemini`
- Codex CLI: `/home/node/.codex`
- GitHub CLI: `/home/node/.config/gh`

認証をやり直したい場合は、対応する Docker ボリュームを削除してください。

## 任意の環境変数

コンテナ内の Git のユーザー情報は、`GIT_USER_NAME` と `GIT_USER_EMAIL` が設定されている場合に初回セットアップで自動設定されます。`.env` から環境変数を読み込む場合は、[`.devcontainer/devcontainer.json`](.devcontainer/devcontainer.json) の `runArgs` を有効にしてください。
