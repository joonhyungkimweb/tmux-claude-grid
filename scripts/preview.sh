#!/usr/bin/env bash
# 우측 프리뷰 판: 상태 파일이 가리키는 대상 판을 1초마다 캡처해 보여준다.
#   q → 스위처 닫기
set -u
state_file="$1"

# 스위처 윈도우 id는 자기 판($TMUX_PANE) 기준으로 확보해 둔다.
switcher_win="$(tmux display-message -pt "$TMUX_PANE" '#{window_id}')"

cur_label=""

render() {
    local rows
    rows="$(tput lines)"
    # 화면 버퍼를 한 번에 출력해 깜빡임 최소화
    {
        printf '\033[H'                                  # 커서 홈
        # 뒤쪽 빈 줄 제거 후 창 높이에 맞게 마지막 줄들만 표시
        # (autowrap을 꺼 두었으므로 긴 줄은 오른쪽 끝에서 잘린다)
        printf '%s' "$body" \
            | sed -e :a -e '/^[[:space:]]*$/{$d;N;ba' -e '}' \
            | tail -n "$rows" \
            | sed $'s/$/\033[0m\033[K/'                  # 줄마다 색 리셋+잔상 제거
        printf '\033[0m\033[J'                           # 남은 영역 지우기
    }
}

printf '\033[?25l\033[?7l'                  # 커서 숨김 + autowrap 끔
trap 'printf "\033[?25h\033[?7h"' EXIT
trap 'exit 0' HUP TERM INT

while true; do
    target=""; label=""
    IFS='|' read -r target label < "$state_file" 2>/dev/null || true
    if [ -n "$target" ] && body="$(tmux capture-pane -pet "$target" 2>/dev/null)"; then
        :
    else
        body=$'\n  (세션이 종료되었습니다)'
    fi
    if [ "$label" != "$cur_label" ]; then               # 보더 라벨을 선택된 세션명으로
        cur_label="$label"
        tmux select-pane -T "${label:-Claude Code}" -t "$TMUX_PANE" 2>/dev/null
    fi
    render
    if read -rsn1 -t 1 key; then
        case "$key" in
            q|Q) tmux kill-window -t "$switcher_win" ;;
        esac
    fi
done
