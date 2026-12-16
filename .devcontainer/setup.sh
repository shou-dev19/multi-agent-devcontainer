#!/bin/bash
# pipefail: curl のダウンロード失敗を見逃さずに停止する
set -exo pipefail

echo "Starting Dev Container setup..."

# ---------------------------------------------------------
# 1. マウントしたボリュームの権限を node ユーザーに修正
# devcontainer.json の mounts で作成されたディレクトリは
# root 所有になることがあるため、ここで node に変更します
# ---------------------------------------------------------
echo "Fixing volume permissions..."

# 事前に必要なディレクトリを作成
sudo mkdir -p /home/node/.config/gh \
              /home/node/.cache/antigravity

# マウント対象およびホームディレクトリ配下の所有権を node ユーザーに一元変更
sudo chown -R node:node /home/node/.gemini \
                        /home/node/.claude \
                        /home/node/.codex \
                        /home/node/.config \
                        /home/node/.cache

# ---------------------------------------------------------
# 2. Git config
# ---------------------------------------------------------
if [ -z "$(git config --global user.email)" ]; then
    if [ -n "$GIT_USER_EMAIL" ]; then
        echo "Configuring global git user.email from environment..."
        git config --global user.email "$GIT_USER_EMAIL"
    else
        echo "GIT_USER_EMAIL not set, skipping git config user.email..."
    fi
fi

if [ -z "$(git config --global user.name)" ]; then
    if [ -n "$GIT_USER_NAME" ]; then
        echo "Configuring global git user.name from environment..."
        git config --global user.name "$GIT_USER_NAME"
    else
        echo "GIT_USER_NAME not set, skipping git config user.name..."
    fi
fi

# ---------------------------------------------------------
# 3. CLI ツールのインストール
# ---------------------------------------------------------
echo "Installing Antigravity CLI..."
# インストール済みの場合は、インストーラー側でスキップされます
curl -fsSL https://antigravity.google/cli/install.sh | bash

# 別名 (~/.bashrc) はセットアップ完了前に開いたターミナルへ反映されないため、
# PATH 上のコマンドとして配置する
sudo tee /usr/local/bin/agyyolo > /dev/null <<'EOS'
#!/bin/sh
exec "$HOME/.local/bin/agy" --dangerously-skip-permissions "$@"
EOS
sudo chmod 755 /usr/local/bin/agyyolo

echo "Installing Claude CLI..."
if command -v claude &> /dev/null; then
    echo "Claude CLI already installed, skipping."
else
    curl -fsSL https://claude.ai/install.sh | bash
fi

echo "Installing Codex CLI..."
if command -v codex &> /dev/null; then
    echo "Codex CLI already installed, skipping."
else
    curl -fsSL https://chatgpt.com/codex/install.sh | CODEX_NON_INTERACTIVE=1 sh
fi

# リモート接続（remote-services.sh）を常駐させるために使う
echo "Installing tmux..."
if command -v tmux &> /dev/null; then
    echo "tmux already installed, skipping."
else
    sudo apt-get update
    sudo apt-get install -y --no-install-recommends tmux
fi

echo "Dev Container setup complete!"
