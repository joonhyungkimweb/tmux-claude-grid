#!/usr/bin/env bash
# 실행 중인 Claude Code 판(pane)들을 찾아
# "좌측 목록 | 우측 프리뷰" 레이아웃의 윈도우를 만든다.
set -u
CURRENT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SWITCHER_NAME="claude-switcher"

# 스위처를 연 위치(클라이언트의 현재 세션/판) — 최초 선택 결정에 사용
IFS='|' read -r origin_sess origin_pane current_win_name \
    < <(tmux display-message -p '#{session_name}|#{pane_id}|#{window_name}')

# ── 토글: 이미 스위처 윈도우에 있으면 닫고 종료 ──────────────────────
if [ "$current_win_name" = "$SWITCHER_NAME" ]; then
    tmux kill-window
    exit 0
fi

# 기존 스위처 윈도우가 있으면 제거 (현재 세션 기준)
tmux kill-window -t "=$SWITCHER_NAME" 2>/dev/null

# ── Claude Code가 돌고 있는 판 찾기 ─────────────────────────────────
# 각 판의 tty에 붙은 프로세스 목록에서 claude를 찾는다
targets=()
labels=()
sessions=()
while IFS='|' read -r pane_id pane_tty sess win_idx pane_idx win_name path; do
    tty_short="${pane_tty#/dev/}"
    if ps -o args= -t "$tty_short" 2>/dev/null \
        | grep -Eq '(^|[ /])claude([ ]|$)' ; then
        targets+=("$pane_id")
        labels+=("${sess}:${win_idx}.${pane_idx} ${win_name} (${path##*/})")
        sessions+=("$sess")
    fi
done < <(tmux list-panes -a -F '#{pane_id}|#{pane_tty}|#{session_name}|#{window_index}|#{pane_index}|#{window_name}|#{pane_current_path}')

if [ "${#targets[@]}" -eq 0 ]; then
    tmux display-message "claude-switcher: 실행 중인 Claude Code 세션이 없습니다"
    exit 0
fi

# ── 최초 선택: 스위처를 연 위치 기준 ────────────────────────────────
# 지금 있는 판 그 자체 > 같은 세션의 첫 Claude 판 > 목록 첫 항목
init=""
sess_match=""
for ((i = 0; i < ${#targets[@]}; i++)); do
    [ "${targets[$i]}" = "$origin_pane" ] && { init="$i"; break; }
    [ -z "$sess_match" ] && [ "${sessions[$i]}" = "$origin_sess" ] && sess_match="$i"
done
init="${init:-${sess_match:-0}}"

# ── 좌측 목록 | 우측 프리뷰 윈도우 생성 ─────────────────────────────
# 선택 상태는 임시 파일로 전달 (list.sh가 쓰고 preview.sh가 읽는다)
state_file="$(mktemp "${TMPDIR:-/tmp}/claude-switcher.XXXXXX")"
printf '%s|%s\n' "${targets[$init]}" "${labels[$init]}" > "$state_file"

read -r switcher_win list_pane < <(tmux new-window -n "$SWITCHER_NAME" -P -F '#{window_id} #{pane_id}' \
    "$(printf '%q %q' "$CURRENT_DIR/list.sh" "$state_file")")
tmux split-window -t "$switcher_win" -h -l '68%' \
    "$(printf '%q %q' "$CURRENT_DIR/preview.sh" "$state_file")"

# 스위처 윈도우에서만 활성 판 테두리 강조 + 보더 상단 라벨
tmux set-window-option -t "$switcher_win" pane-active-border-style 'fg=colour214,bold'
tmux set-window-option -t "$switcher_win" pane-border-style 'fg=colour240'
tmux set-window-option -t "$switcher_win" pane-border-status top
tmux set-window-option -t "$switcher_win" pane-border-format \
    '#{?pane_active,#[fg=colour214 bold],#[fg=colour245]} #{pane_title} #[default]'

tmux select-pane -t "$list_pane"
