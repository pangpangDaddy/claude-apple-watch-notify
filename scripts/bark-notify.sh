#!/usr/bin/env bash
# Bark 推送脚本 —— 给 Claude Code Stop hook 用
#
# 用法:
#   bark-notify.sh [body] [title]
#
# 环境变量:
#   BARK_KEY     必填，你的 Bark key
#   BARK_HOST    可选，默认 https://api.day.app
#   BARK_ICON    可选，图标 URL
#   BARK_SOUND   可选，提示音，默认 glass
#   BARK_GROUP   可选，分组，默认 ClaudeCode
#   BARK_LEVEL   可选，级别，默认 timeSensitive
#
# 示例 (settings.json):
#   {
#     "type": "command",
#     "command": "BARK_KEY=xxxxxx /path/to/bark-notify.sh '任务完成' || true"
#   }

set -u

BODY="${1:-任务完成}"
TITLE="${2:-Claude Code}"
SUBTITLE="$(basename "${PWD:-/}")"

BARK_KEY="${BARK_KEY:-}"
BARK_HOST="${BARK_HOST:-https://api.day.app}"
BARK_ICON="${BARK_ICON:-https://raw.githubusercontent.com/pangpangDaddy/claude-apple-watch-notify/main/icons/qiuqiu-256.png}"
BARK_SOUND="${BARK_SOUND:-glass}"
BARK_GROUP="${BARK_GROUP:-ClaudeCode}"
BARK_LEVEL="${BARK_LEVEL:-timeSensitive}"

if [[ -z "$BARK_KEY" ]]; then
  echo "bark-notify: BARK_KEY not set" >&2
  exit 0  # 静默失败，不阻塞 Claude Code
fi

# URL-encode 路径段
encode() { jq -rn --arg s "$1" '$s|@uri'; }

URL="${BARK_HOST}/${BARK_KEY}/$(encode "$TITLE")/$(encode "$BODY")"

curl -s -m 5 -G "$URL" \
  --data-urlencode "sound=${BARK_SOUND}" \
  --data-urlencode "group=${BARK_GROUP}" \
  --data-urlencode "level=${BARK_LEVEL}" \
  --data-urlencode "icon=${BARK_ICON}" \
  --data-urlencode "subtitle=${SUBTITLE}" \
  >/dev/null 2>&1 || true
