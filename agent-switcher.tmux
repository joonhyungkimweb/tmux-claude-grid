#!/usr/bin/env bash
# agent-switcher: tmux 전체에서 실행 중인 CLI 에이전트(Claude Code, Codex 등) 세션을 골라 점프하는 플러그인
CURRENT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# tmux 명령 프롬프트에서 `agent-switcher`로 실행할 수 있게 한다.
tmux set-option -s 'command-alias[100]' \
    "agent-switcher=run-shell \"$CURRENT_DIR/scripts/switcher.sh\""

# 사용자가 키를 명시한 경우에만 바인딩한다.
key="$(tmux show-option -gqv '@agent-switcher-key')"

[ -n "$key" ] && tmux bind-key "$key" run-shell "$CURRENT_DIR/scripts/switcher.sh"
