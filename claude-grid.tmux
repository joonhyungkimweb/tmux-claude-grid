#!/usr/bin/env bash
# claude-grid: tmux 전체에서 실행 중인 Claude Code 세션들을 그리드뷰로 보여주는 플러그인
CURRENT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# 사용자 설정 키 (기본: g) — tmux.conf에서 `set -g @claude-grid-key "g"` 로 변경 가능
key="$(tmux show-option -gqv '@claude-grid-key')"
key="${key:-g}"

tmux bind-key "$key" run-shell "$CURRENT_DIR/scripts/grid.sh"
