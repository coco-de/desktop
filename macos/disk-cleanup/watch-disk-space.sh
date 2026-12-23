#!/bin/sh
# 맥 디스크의 여유 공간을 한 시간마다 한 줄씩 기록하고, 부족하면 macOS 알림을 띄운다.
# 아무것도 지우지 않는다.
#
# 알림 기준: 여유가 전체의 20%(MIN_FREE_PCT) 아래. 맥마다 디스크 크기가 달라 GB 가 아니라 비율로 본다
#   (2TB 맥은 약 370GB, 1TB 맥은 약 185GB). 같은 알림은 24시간(ALERT_EVERY_H)에 한 번만 띄우고,
#   여유가 기준 위로 돌아오면 초기화해 다음에 부족해졌을 때 바로 다시 알린다.
#
# 기록의 '24시간 변화' 로 얼마나 빨리 차는지 볼 수 있다. 약 90일치를 남긴다.
#
# 설치: mac-setup.sh 가 ~/.local/bin 에 두고 launchd(im.cocode.disk-space-watch, 1시간 주기)로 등록한다.
# 기록: ~/Library/Logs/disk-space-watch.log
# 기준·대상 전체 설명: macos/disk-cleanup/README.md

MIN_FREE_PCT=${MIN_FREE_PCT:-20}
ALERT_EVERY_H=${ALERT_EVERY_H:-24}
LOG="$HOME/Library/Logs/disk-space-watch.log"
STATE="$HOME/Library/Caches/im.cocode.disk-space-watch.alerted"

# 표준 df 형식(-P): 2번째 칸이 전체, 4번째 칸이 여유 (KB)
set -- $(df -Pk "$HOME" 2>/dev/null | awk 'NR==2{print $2, $4}')
total=${1:-0}; free=${2:-0}
[ "$total" -gt 0 ] || { echo "$(date '+%Y-%m-%d %H:%M:%S') ⚠ 디스크 용량을 읽지 못함"; exit 0; }
free_gb=$((free / 1048576))
pct=$((free * 100 / total))

# 24시간 전(23~48시간 전 중 가장 가까운 기록)과 비교한다
from=$(perl -MPOSIX -e 'print strftime("%Y-%m-%d %H:%M:%S", localtime(time - 48*3600))')
to=$(perl -MPOSIX -e 'print strftime("%Y-%m-%d %H:%M:%S", localtime(time - 23*3600))')
old=$(awk -v a="$from" -v b="$to" '{ t = $1 " " $2 } t >= a && t <= b && $3 == "여유" { v = $4 } END { sub(/GB/, "", v); print v }' "$LOG" 2>/dev/null)
change=""
[ -z "$old" ] || change=" · 24시간 변화 $(printf '%+d' $((free_gb - old)))GB"
echo "$(date '+%Y-%m-%d %H:%M:%S') 여유 ${free_gb}GB (${pct}%)$change"

if [ "$pct" -ge "$MIN_FREE_PCT" ]; then
  rm -f "$STATE"
elif [ -z "$(find "$STATE" -mmin -$((ALERT_EVERY_H * 60)) 2>/dev/null)" ]; then
  # 문구는 인자로 넘긴다 — AppleScript 문자열 안에 끼워 넣지 않는다
  if osascript -e 'on run argv' -e 'display notification (item 1 of argv) with title (item 2 of argv)' -e 'end run' \
       "여유 ${free_gb}GB (${pct}%)$change. 기록: ~/Library/Logs/disk-space-watch.log" "맥 디스크가 부족합니다" >/dev/null 2>&1; then
    mkdir -p "${STATE%/*}" && : > "$STATE"
  else
    echo "$(date '+%Y-%m-%d %H:%M:%S') ⚠ 알림을 띄우지 못함 — 여유 ${pct}% (기준 ${MIN_FREE_PCT}%)"
  fi
fi

# 한 시간에 한 줄 — 2400줄을 넘으면 뒤쪽 2200줄(약 90일)만 남긴다
if [ -f "$LOG" ] && [ "$(wc -l < "$LOG")" -gt 2400 ]; then
  tail -2200 "$LOG" > "$LOG.tmp" && mv "$LOG.tmp" "$LOG" || rm -f "$LOG.tmp"
fi
exit 0
