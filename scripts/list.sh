#!/usr/bin/env bash
# 좌측 목록 판: Claude Code 세션 목록 + 상태 아이콘
#   j/k 또는 ↑/↓ → 선택 (우측 프리뷰가 따라 바뀜)
#   Enter → 해당 세션으로 점프   q → 닫기
set -u
state_file="$1"

# 스위처 윈도우 id는 이동 전에 자기 판($TMUX_PANE) 기준으로 확보해 둔다.
switcher_win="$(tmux display-message -pt "$TMUX_PANE" '#{window_id}')"
tmux select-pane -T 'Claude Code 세션' -t "$TMUX_PANE" 2>/dev/null

targets=(); labels=(); icons=()
sel=0
tick=0

# 최초 선택은 switcher.sh가 상태 파일에 넣어둔 대상(스위처를 연 세션 기준)을 따른다
cur_target=""
[ -s "$state_file" ] && IFS='|' read -r cur_target _ < "$state_file"

# 선택된 대상을 상태 파일에 기록 → 우측 프리뷰가 읽어간다.
# 기록 후 프리뷰 판에 wake 키를 보내 1초 폴링 대기를 즉시 깨운다.
# (macOS 기본 bash 3.2는 소수점 read timeout을 지원하지 않아 폴링 단축 불가)
preview_pane=""
publish() {
    if [ "${#targets[@]}" -gt 0 ]; then
        cur_target="${targets[$sel]}"
        printf '%s|%s\n' "$cur_target" "${labels[$sel]}" > "$state_file.tmp" \
            && mv "$state_file.tmp" "$state_file"       # 원자적 교체 (부분 읽기 방지)
    else
        cur_target=""
        : > "$state_file"
    fi
    if [ -z "$preview_pane" ]; then
        preview_pane="$(tmux list-panes -t "$switcher_win" -F '#{pane_id}' \
            | grep -v "^${TMUX_PANE}\$" | head -1)"
    fi
    [ -n "$preview_pane" ] && tmux send-keys -t "$preview_pane" r 2>/dev/null
}

# Claude Code가 돌고 있는 판 재탐색 (선택은 pane id 기준으로 유지)
scan() {
    local pane_id pane_tty sess win_idx pane_idx win_name path tty_short i
    local prev_target="$cur_target"
    targets=(); labels=()
    while IFS='|' read -r pane_id pane_tty sess win_idx pane_idx win_name path; do
        tty_short="${pane_tty#/dev/}"
        ps -o args= -t "$tty_short" 2>/dev/null \
            | grep -Eq '(^|[ /])claude([ ]|$)' || continue
        targets+=("$pane_id")
        labels+=("${sess}:${win_idx}.${pane_idx} ${win_name} (${path##*/})")
    done < <(tmux list-panes -a -F '#{pane_id}|#{pane_tty}|#{session_name}|#{window_index}|#{pane_index}|#{window_name}|#{pane_current_path}')
    sel=0
    for ((i = 0; i < ${#targets[@]}; i++)); do
        [ "${targets[$i]}" = "$prev_target" ] && sel="$i"
    done
    publish
}

# 화면 하단부 텍스트로 Claude 상태를 추정하는 휴리스틱
#   ● 입력 대기 / ✳ 작업 중 / ❓ 확인 필요 / ✖ 종료
icon_for() {
    local plain
    if ! plain="$(tmux capture-pane -pet "$1" 2>/dev/null)"; then
        printf '✖'; return
    fi
    plain="$(printf '%s' "$plain" | tail -n 20 | sed $'s/\x1b\\[[0-9;]*m//g')"
    if printf '%s' "$plain" | grep -q 'Do you want'; then
        printf '❓'
    elif printf '%s' "$plain" | grep -Eq 'esc to interrupt|… \([0-9]'; then
        printf '✳'
    else
        printf '●'
    fi
}

update_icons() {
    local i
    icons=()
    for ((i = 0; i < ${#targets[@]}; i++)); do
        icons[i]="$(icon_for "${targets[$i]}")"
    done
}

render() {
    local rows i icon color
    rows="$(tput lines)"
    printf '\033[H'
    if [ "${#targets[@]}" -eq 0 ]; then
        printf '\n  \033[2m실행 중인 Claude Code 세션 없음\033[0m\033[K'
    fi
    for ((i = 0; i < ${#targets[@]}; i++)); do
        icon="${icons[$i]:-·}"
        case "$icon" in
            ●) color=$'\033[38;5;114m' ;;
            ❓) color=$'\033[38;5;203m' ;;
            ✖) color=$'\033[38;5;240m' ;;
            *) color=$'\033[38;5;245m' ;;
        esac
        if [ "$i" -eq "$sel" ]; then
            printf '\033[30;48;5;214;1m %s %s \033[0m\033[K\n' "$icon" "${labels[$i]}"
        else
            printf ' %s%s\033[0m %s\033[K\n' "$color" "$icon" "${labels[$i]}"
        fi
    done
    printf '\033[0m\033[J'                               # 남은 영역 지우기
    printf '\033[%d;1H\033[2m j/k C-n/C-p 선택 · Enter 이동 · q 닫기\033[0m\033[K' "$rows"
}

jump() {
    [ "${#targets[@]}" -gt 0 ] || return
    local target="${targets[$sel]}" sess win
    # 대상 판이 이미 죽었으면 빈 문자열이 반환된다(rc=0) — 점프 중단
    sess="$(tmux display-message -p -t "$target" '#{session_name}')"
    [ -n "$sess" ] || return
    win="$(tmux display-message -p -t "$target" '#{window_index}')"
    tmux switch-client -t "$sess"
    tmux select-window -t "${sess}:${win}"
    tmux select-pane -t "$target"
    tmux kill-window -t "$switcher_win" 2>/dev/null
}

printf '\033[?25l\033[?7l'                  # 커서 숨김 + autowrap 끔
trap 'printf "\033[?25h\033[?7h"; rm -f "$state_file"' EXIT
trap 'exit 0' HUP TERM INT

scan
update_icons
while true; do
    render
    if read -rsn1 -t 1 key; then
        if [ "$key" = $'\x1b' ]; then               # 화살표 키(ESC 시퀀스) 처리
            rest=""
            read -rsn2 -t 1 rest 2>/dev/null || true
            key="$key$rest"
        fi
        case "$key" in
            j|$'\x0e'|$'\x1b[B')                                        # j / C-n / ↓ (끝에서 처음으로 순환)
                [ "${#targets[@]}" -gt 0 ] && { sel=$(( (sel + 1) % ${#targets[@]} )); publish; } ;;
            k|$'\x10'|$'\x1b[A')                                        # k / C-p / ↑ (처음에서 끝으로 순환)
                [ "${#targets[@]}" -gt 0 ] && { sel=$(( (sel - 1 + ${#targets[@]}) % ${#targets[@]} )); publish; } ;;
            "")  jump ;;                            # Enter
            q|Q) tmux kill-window -t "$switcher_win" ;;
        esac
        continue    # 키 입력 직후엔 무거운 갱신 없이 바로 다시 그린다
    fi
    tick=$((tick + 1))
    [ $((tick % 3)) -eq 0 ] && scan                 # 3초마다 세션 목록 갱신
    update_icons
done
