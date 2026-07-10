#!/usr/bin/env bash
# claude-switcher: tmux 전체에서 실행 중인 Claude Code 세션을 골라 점프하는 플러그인
CURRENT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# 사용자 설정 키 (기본: S = Shift+s) — tmux.conf에서 `set -g @claude-switcher-key "g"` 로 변경 가능
key="$(tmux show-option -gqv '@claude-switcher-key')"
key="${key:-S}"

tmux bind-key "$key" run-shell "$CURRENT_DIR/scripts/switcher.sh"
