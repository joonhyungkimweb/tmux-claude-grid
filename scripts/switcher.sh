#!/usr/bin/env bash
# claude-switcher: tmux 전체에서 실행 중인 Claude Code 판을 fzf 팝업으로 골라 점프
#   switcher.sh              → 런처: 사전 점검 후 display-popup 열기 (키 바인딩이 호출)
#   switcher.sh pick <s> <p> → 팝업 내부: fzf 목록 + 프리뷰 (s/p = 연 위치의 세션/판)
#   switcher.sh list         → 목록 한 줄씩 출력 (fzf 최초 목록·ctrl-r reload용)
#   switcher.sh preview <id> → 대상 판 캡처 출력 (fzf preview용)
set -u
SELF="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/$(basename "${BASH_SOURCE[0]}")"

# 대상 에이전트(기본 claude|codex)가 돌고 있는 판 탐색
#   → "pane_id \t session \t 표시라벨" 출력
# 에이전트 → 세션명 순으로 정렬해 같은 에이전트·세션끼리 묶이게 하고,
# 라벨 맨 앞에 에이전트명을 고유 색으로 표시한다 (fzf --ansi가 렌더링).
list() {
    local procs pane_id pane_tty sess win_idx pane_idx win_name path
    local tty_short agent color
    procs="$(tmux show-option -gqv '@claude-switcher-procs')"
    procs="${procs:-claude|codex}"
    while IFS='|' read -r agent pane_id sess win_idx pane_idx win_name path; do
        case "$agent" in
            claude) color=$'\033[1;38;5;214m' ;;
            codex)  color=$'\033[1;38;5;111m' ;;
            *)      color=$'\033[1;38;5;245m' ;;
        esac
        printf '%s\t%s\t%s%-6s\033[0m \033[38;5;110m%s\033[0m:%s.%s %s (%s)\n' \
            "$pane_id" "$sess" "$color" "$agent" \
            "$sess" "$win_idx" "$pane_idx" "$win_name" "${path##*/}"
    done < <(while IFS='|' read -r pane_id pane_tty sess win_idx pane_idx win_name path; do
        tty_short="${pane_tty#/dev/}"
        agent="$(ps -o args= -t "$tty_short" 2>/dev/null \
            | grep -Eo "(^|[ /])(${procs})([ ]|\$)" \
            | head -1 | tr -d ' /' )"
        [ -n "$agent" ] || continue
        printf '%s|%s|%s|%s|%s|%s|%s\n' \
            "$agent" "$pane_id" "$sess" "$win_idx" "$pane_idx" "$win_name" "$path"
    done < <(tmux list-panes -a \
        -F '#{pane_id}|#{pane_tty}|#{session_name}|#{window_index}|#{pane_index}|#{window_name}|#{pane_current_path}') \
        | sort -t'|' -k1,1 -k3,3 -s)
}

# 일정 간격(기본 0.5초)으로 대상 판을 캡처해 프리뷰 높이에 딱 맞는 프레임으로 출력한다.
# 프리뷰 창의 follow 옵션이 항상 마지막 프레임(=최신 화면)을 보여준다.
# 선택이 바뀌거나 fzf가 닫히면 fzf가 이 프로세스를 종료한다.
preview() {
    local target="$1" rows frame alive n i interval
    rows="${FZF_PREVIEW_LINES:-40}"
    interval="$(tmux show-option -gqv '@claude-switcher-preview-interval')"
    interval="${interval:-0.5}"
    while true; do
        alive=1
        if frame="$(tmux capture-pane -pet "$target" 2>/dev/null)"; then
            # 뒤쪽 빈 줄 제거 → 창 높이만큼 tail → 줄마다 색 리셋(잔상 방지)
            frame="$(printf '%s\n' "$frame" \
                | sed -e :a -e '/^[[:space:]]*$/{$d;N;ba' -e '}' \
                | tail -n "$rows" \
                | sed $'s/$/\x1b[0m/')"
        else
            alive=0
            frame=$'\n  (세션이 종료되었습니다)'
        fi
        # 프레임을 정확히 rows줄로 맞춰(위쪽 패딩) 이전 프레임을 밀어낸다
        n="$(printf '%s\n' "$frame" | wc -l)"
        for ((i = n; i < rows; i++)); do echo; done
        printf '%s\n' "$frame"
        [ "$alive" -eq 1 ] || break
        sleep "$interval"
    done
}

jump() {
    local target="$1" sess win
    # 대상 판이 이미 죽었으면 빈 문자열이 반환된다(rc=0) — 점프 중단
    sess="$(tmux display-message -p -t "$target" '#{session_name}')"
    [ -n "$sess" ] || return 0
    win="$(tmux display-message -p -t "$target" '#{window_index}')"
    tmux switch-client -t "$sess"
    tmux select-window -t "${sess}:${win}"
    tmux select-pane -t "$target"
}

pick() {
    local origin_sess="$1" origin_pane="$2"
    local lines init sess_match i pane sess rest selected

    lines="$(list)"
    [ -n "$lines" ] || exit 0                   # 런처 점검 이후 모두 종료된 경우

    # 최초 선택: 지금 있는 판 그 자체 > 같은 세션의 첫 에이전트 판 > 첫 항목
    init=""
    sess_match=""
    i=0
    while IFS=$'\t' read -r pane sess rest; do
        i=$((i + 1))
        [ "$pane" = "$origin_pane" ] && { init="$i"; break; }
        [ -z "$sess_match" ] && [ "$sess" = "$origin_sess" ] && sess_match="$i"
    done <<< "$lines"
    init="${init:-${sess_match:-1}}"

    # --track: ctrl-r로 목록을 다시 읽어도 현재 선택을 유지
    # --sync: 목록을 다 읽은 뒤 시작해야 start:pos(최초 선택)가 적용된다
    selected="$(printf '%s\n' "$lines" | fzf \
        --ansi --no-multi --track --sync \
        --delimiter=$'\t' --with-nth=3 \
        --layout=reverse --info=hidden \
        --prompt='Claude Code ❯ ' \
        --header='enter 이동 · esc 닫기 · ctrl-r 새로고침' \
        --preview="$(printf '%q preview {1}' "$SELF")" \
        --preview-window='right,68%,border-left,follow,noinfo' \
        --bind="start:pos($init)" \
        --bind="ctrl-r:reload($(printf '%q list' "$SELF"))+refresh-preview" \
    )" || exit 0                                # esc/ctrl-c 취소
    jump "$(printf '%s' "$selected" | cut -f1)"
}

main() {
    if ! command -v fzf >/dev/null 2>&1; then
        tmux display-message "claude-switcher: fzf가 필요합니다 (brew install fzf)"
        exit 0
    fi
    if [ -z "$(list)" ]; then
        tmux display-message "claude-switcher: 실행 중인 Claude Code 세션이 없습니다"
        exit 0
    fi

    local origin_sess origin_pane width height
    IFS='|' read -r origin_sess origin_pane \
        < <(tmux display-message -p '#{session_name}|#{pane_id}')

    width="$(tmux show-option -gqv '@claude-switcher-popup-width')"
    height="$(tmux show-option -gqv '@claude-switcher-popup-height')"
    tmux display-popup -E -w "${width:-90%}" -h "${height:-80%}" \
        "$(printf '%q pick %q %q' "$SELF" "$origin_sess" "$origin_pane")"
}

case "${1:-}" in
    list)    list ;;
    preview) preview "$2" ;;
    pick)    pick "$2" "$3" ;;
    *)       main ;;
esac
