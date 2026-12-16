#!/bin/bash
# Claude Code と Antigravity CLI（agy）のリモート接続を、tmux の main セッションで起動する。
# devcontainer.json の postStartCommand から実行する。手で実行した場合も、動いていないものだけ起動する。
#
#   bash .devcontainer/remote-services.sh                           起動する
#   bash .devcontainer/remote-services.sh --dry-run                 何を起動するかだけ表示する
#   bash .devcontainer/remote-services.sh run <コマンド> [引数...]  （内部用）導入を待ってから実行する
set -u

# 呼び出し元の PATH に ~/.local/bin が無くても CLI を見つけられるようにする
export PATH="$HOME/.local/bin:$PATH"

script=$(readlink -f -- "${BASH_SOURCE[0]}")
# このリポジトリのルート（.devcontainer の親）
workspace=$(dirname -- "$(dirname -- "$script")")

# CLI の導入前に起動すると command not found になるため、使えるようになるまで待つ
wait_and_run() {
    local name=$1 limit=${REMOTE_WAIT_TIMEOUT:-1800} interval=${REMOTE_WAIT_INTERVAL:-2}
    local deadline=$((SECONDS + limit)) waiting=0

    trap 'exit 130' INT
    until timeout --foreground --kill-after=1s 10s "$name" --version </dev/null >/dev/null 2>&1; do
        if (( SECONDS >= deadline )); then
            printf '%s を実行できません。.devcontainer/setup.sh のログを確認してください。↑ → Enter でやり直せます。\n' "$name" >&2
            exit 1
        fi
        if (( ! waiting )); then
            printf '%s のインストール完了を待っています（最長 %d 分。Ctrl+C で中止）。\n' "$name" "$(((limit + 59) / 60))"
            waiting=1
        fi
        sleep "$interval"
    done
    exec "$@"
}

# tmux の外（VS Code のターミナルなど）で起動したものも数える。
# ディレクトリを渡した場合は、そこで動いているプロセスだけを対象にする
is_running() {
    local pattern=$1 directory=$2 pid
    for pid in $(pgrep -u "$(id -u)" -f -- "$pattern"); do
        [[ -n $directory && $(readlink -- "/proc/$pid/cwd") != "$directory" ]] || return 0
    done
    return 1
}

# シェルの初期化中に入力が捨てられないよう、最初の表示を待ってから送る
send_command() {
    local pane=$1 command=$2 deadline=$((SECONDS + 5)) screen
    while (( SECONDS < deadline )); do
        screen=$(tmux -u capture-pane -p -t "$pane") || return 1
        [[ $screen != *[![:space:]]* ]] || break
        sleep 0.05
    done
    tmux -u send-keys -t "$pane" -l -- "$command" \; send-keys -t "$pane" Enter
}

# start_service <ウィンドウ名> <プロセスの正規表現> <対象ディレクトリ（空なら全体）> <コマンド> [引数...]
start_service() {
    local name=$1 pattern=$2 directory=$3 pane command
    shift 3

    if tmux -u list-windows -t '=main:' -F '#{window_name}' 2>/dev/null | grep -Fxq -- "$name"; then
        printf '%s: tmux のウィンドウがあるためスキップします。\n' "$name"
        return 0
    fi
    if is_running "$pattern" "$directory"; then
        printf '%s: 既に動いているためスキップします。\n' "$name"
        return 0
    fi
    if (( dry_run )); then
        printf '%s: 起動する\n' "$name"
        return 0
    fi

    if ! tmux -u has-session -t '=main' 2>/dev/null \
        && ! tmux -u new-session -d -s main -c "$workspace" \
        && ! tmux -u has-session -t '=main' 2>/dev/null; then
        printf '%s: tmux の main セッションを作れませんでした。\n' "$name" >&2
        return 1
    fi
    # 同時に実行された別の処理が同名のウィンドウを作っていれば、-S は何も作らない
    if ! pane=$(tmux -u new-window -d -S -P -F '#{pane_id}' -t '=main:' -n "$name" -c "$workspace"); then
        printf '%s: tmux のウィンドウを作れませんでした。\n' "$name" >&2
        return 1
    fi
    [[ -n $pane ]] || return 0

    printf -v command 'bash %q run' "$script"
    command+=$(printf ' %q' "$@")
    if ! send_command "$pane" "$command"; then
        printf '%s: 起動コマンドを送れませんでした。\n' "$name" >&2
        return 1
    fi
    printf '%s: 起動コマンドを送りました。\n' "$name"
}

dry_run=0
case ${1:-} in
    run) shift; wait_and_run "$@" ;;
    --dry-run) dry_run=1 ;;
    '') ;;
    *) printf '使い方: bash .devcontainer/remote-services.sh [--dry-run]\n' >&2; exit 2 ;;
esac

if ! command -v tmux >/dev/null 2>&1; then
    printf 'tmux が見つかりません。.devcontainer/setup.sh のログを確認してください。\n' >&2
    exit 1
fi

result=0
# Claude のリモートコントロールはディレクトリごと、agy は端末に 1 つ
start_service claude-remote '^([^ ]*/)?claude remote-control( |$)' "$workspace" \
    claude remote-control || result=1
# コンテナでは systemd が動かないため、デーモン登録（start）ではなく serve を直接起動する
start_service agy-remote '^([^ ]*/)?agy remote-control serve( |$)' '' \
    agy remote-control serve || result=1
exit "$result"
