#!/usr/bin/env bash

set -euo pipefail

# goaway API smoke：发布验收默认入口。
# 用法: ./ops/scripts/smoke-api.sh [BASE_URL]   （默认 http://127.0.0.1:8080）
# 凭据（真实用户链路，可选其一）:
#   SMOKE_AUTH_TOKEN                      直接注入 token（优先）
#   SMOKE_AUTH_USERNAME + SMOKE_AUTH_PASSWORD   账号密码登录
#   两者都没有时尝试 POST /api/auth/demo-login（仅本地/测试环境启用，生产 403 则跳过该段）
# 可选项:
#   SMOKE_ADMIN_SECRET   设置后额外验证带 X-Admin-Secret 的 /admin/meta 200
#   SMOKE_WEEKLY=1       额外跑周报 SSE（有 LLM 成本）
#   SMOKE_ROLEPLAY=1     额外跑 AI 对线 SSE（有 LLM 成本）
#   SMOKE_ALLOW_WRITE    是否执行 real-user 写链路（打卡/摸鱼上报/画像覆写/推送设备注册）。
#                        localhost / 127.0.0.1 默认 1；远端/生产默认 0（仅只读探活、游客边界与 admin 门禁）。
#                        对远端显式传 1 时，务必使用专用测试账号，避免污染真实数据。

# Auto-load local credentials file if present (gitignored, never committed).
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
if [ -f "$SCRIPT_DIR/.smoke.env" ]; then
  # shellcheck disable=SC1091
  source "$SCRIPT_DIR/.smoke.env"
fi

BASE_URL="${1:-http://127.0.0.1:8080}"
BASE_URL="${BASE_URL%/}"

SMOKE_AUTH_TOKEN="${SMOKE_AUTH_TOKEN:-}"
SMOKE_AUTH_USERNAME="${SMOKE_AUTH_USERNAME:-}"
SMOKE_AUTH_PASSWORD="${SMOKE_AUTH_PASSWORD:-}"
SMOKE_ADMIN_SECRET="${SMOKE_ADMIN_SECRET:-}"
SMOKE_WEEKLY="${SMOKE_WEEKLY:-0}"
SMOKE_ROLEPLAY="${SMOKE_ROLEPLAY:-0}"

# 写操作防误伤：本地默认放开，远端/生产默认关闭（见头部注释）。
case "$BASE_URL" in
  http://localhost*|http://127.0.0.1*) SMOKE_ALLOW_WRITE_DEFAULT=1 ;;
  *) SMOKE_ALLOW_WRITE_DEFAULT=0 ;;
esac
SMOKE_ALLOW_WRITE="${SMOKE_ALLOW_WRITE:-$SMOKE_ALLOW_WRITE_DEFAULT}"

AUTH_TOKEN=""

log_phase() {
  echo "[smoke-api][$1] $2"
}

# skip_phase: print a skip notice and continue (not a failure).
skip_phase() {
  echo "[smoke-api][skip] $1"
}

fail() {
  echo "[smoke-api] $1"
  exit 1
}

json_get() {
  local path="$1"
  node -e '
const fs = require("fs");
const path = process.argv[1];
const input = fs.readFileSync(0, "utf8");
const segments = path.split(".").filter(Boolean);
try {
  let value = JSON.parse(input);
  for (const segment of segments) {
    if (value == null) process.exit(2);
    if (/^\d+$/.test(segment)) {
      value = value[Number(segment)];
    } else {
      value = value[segment];
    }
  }
  if (value === undefined || value === null) process.exit(2);
  process.stdout.write(typeof value === "string" ? value : JSON.stringify(value));
} catch {
  process.exit(1);
}
' "$path"
}

json_assert() {
  local path="$1"
  local expected="$2"
  local actual
  actual="$(json_get "$path")"
  if [ "$actual" != "$expected" ]; then
    fail "assertion failed for $path: expected '$expected', got '$actual'"
  fi
}

http_status() {
  # usage: http_status METHOD PATH [curl args...]
  local method="$1"
  local path="$2"
  shift 2
  curl -sS -o /dev/null -w '%{http_code}' -X "$method" "$BASE_URL$path" "$@"
}

assert_status() {
  # usage: assert_status EXPECTED METHOD PATH [curl args...]
  local expected="$1"
  local method="$2"
  local path="$3"
  shift 3
  local actual
  actual="$(http_status "$method" "$path" "$@")"
  if [ "$actual" != "$expected" ]; then
    fail "$method $path expected status $expected, got $actual"
  fi
}

api_get() {
  local path="$1"
  shift || true
  curl -fsS "$BASE_URL$path" \
    -H "Authorization: Bearer $AUTH_TOKEN" \
    "$@"
}

api_post_json() {
  local path="$1"
  local body="$2"
  curl -fsS -X POST "$BASE_URL$path" \
    -H "Authorization: Bearer $AUTH_TOKEN" \
    -H 'Content-Type: application/json' \
    -d "$body"
}

api_put_json() {
  local path="$1"
  local body="$2"
  curl -fsS -X PUT "$BASE_URL$path" \
    -H "Authorization: Bearer $AUTH_TOKEN" \
    -H 'Content-Type: application/json' \
    -d "$body"
}

assert_stream_contains() {
  local output="$1"
  local needle="$2"
  local label="$3"
  if ! printf '%s' "$output" | grep -q "$needle"; then
    fail "missing $label in stream output"
  fi
}

# ── health ────────────────────────────────────────────────────────────────────
log_phase "health" "checking actuator health"
health_response="$(curl -fsS "$BASE_URL/actuator/health")"
printf '%s' "$health_response" | json_assert status UP

# ── auth-captcha ──────────────────────────────────────────────────────────────
log_phase "auth" "checking captcha endpoint (permitAll)"
curl -fsS "$BASE_URL/api/auth/captcha" >/dev/null

# ── guest ─────────────────────────────────────────────────────────────────────
# 游客链路：一次 guest 换取 token，验证公开面可见、账号型接口被 401 拦截。
# 注意 auth 有频控（5 次/600s），本脚本 guest 只调用一次。
log_phase "guest" "issuing guest session and checking guest boundary"
installation_id="$(node -e 'console.log(require("crypto").randomUUID())')"
guest_response="$(curl -fsS -X POST "$BASE_URL/api/auth/guest" \
  -H "X-Guest-Installation-Id: $installation_id")"
GUEST_TOKEN="$(printf '%s' "$guest_response" | json_get token)"
[ -n "$GUEST_TOKEN" ] || fail "guest login succeeded but token is empty"
printf '%s' "$guest_response" | json_assert isGuest true

soup_response="$(curl -fsS "$BASE_URL/api/soup/daily" \
  -H "Authorization: Bearer $GUEST_TOKEN" \
  -H "X-Guest-Installation-Id: $installation_id")"
printf '%s' "$soup_response" | json_get text >/dev/null

boards_response="$(curl -fsS "$BASE_URL/api/leaderboard/boards" \
  -H "Authorization: Bearer $GUEST_TOKEN" \
  -H "X-Guest-Installation-Id: $installation_id")"
printf '%s' "$boards_response" | json_get .0.key >/dev/null

personas_response="$(curl -fsS "$BASE_URL/api/roleplay/personas" \
  -H "Authorization: Bearer $GUEST_TOKEN" \
  -H "X-Guest-Installation-Id: $installation_id")"
printf '%s' "$personas_response" | json_get .0.code >/dev/null

# 游客 token 调 /api/checkin：GuestAccessControlFilter 不拦该路径，由 requireRealUserId 抛 401。
assert_status "401" "POST" "/api/checkin" \
  -H "Authorization: Bearer $GUEST_TOKEN" \
  -H "X-Guest-Installation-Id: $installation_id"
# 完全匿名（无 token）调 /api/checkin：Spring Security 默认 authenticated，应 401。
assert_status "401" "POST" "/api/checkin"

# ── admin ─────────────────────────────────────────────────────────────────────
log_phase "admin" "checking admin secret guard (missing secret must be 401)"
assert_status "401" "GET" "/admin/meta"
if [ -n "$SMOKE_ADMIN_SECRET" ]; then
  assert_status "200" "GET" "/admin/meta" -H "X-Admin-Secret: $SMOKE_ADMIN_SECRET"
else
  skip_phase "admin secret smoke; set SMOKE_ADMIN_SECRET to enable"
fi

# ── real-user chain ───────────────────────────────────────────────────────────
resolve_auth_token() {
  if [ -n "$SMOKE_AUTH_TOKEN" ]; then
    printf '%s' "$SMOKE_AUTH_TOKEN"
    return 0
  fi
  if [ -n "$SMOKE_AUTH_USERNAME" ] && [ -n "$SMOKE_AUTH_PASSWORD" ]; then
    local response token
    response="$(curl -fsS -X POST "$BASE_URL/api/auth/login" \
      -H 'Content-Type: application/json' \
      -d "$(printf '{"username":"%s","password":"%s"}' "$SMOKE_AUTH_USERNAME" "$SMOKE_AUTH_PASSWORD")")" \
      || { echo "[smoke-api] login request failed" >&2; return 1; }
    token="$(printf '%s' "$response" | json_get token)"
    [ -n "$token" ] || { echo "[smoke-api] login succeeded but token is empty" >&2; return 1; }
    printf '%s' "$token"
    return 0
  fi
  # demo-login 兜底：仅测试环境启用；生产返回 403 时静默跳过。
  local combined status body token
  combined="$(curl -sS -X POST "$BASE_URL/api/auth/demo-login" -w $'\n__SMOKE_STATUS__%{http_code}' || true)"
  status="${combined##*__SMOKE_STATUS__}"
  body="${combined%%__SMOKE_STATUS__*}"
  if [ "$status" = "200" ]; then
    token="$(printf '%s' "$body" | json_get token)"
    [ -n "$token" ] || { echo "[smoke-api] demo-login succeeded but token is empty" >&2; return 1; }
    printf '%s' "$token"
    return 0
  fi
  echo "[smoke-api] demo-login unavailable (status $status)" >&2
  return 1
}

AUTH_TOKEN="$(resolve_auth_token || true)"

if [ -z "$AUTH_TOKEN" ]; then
  skip_phase "real-user chain; set SMOKE_AUTH_TOKEN, or SMOKE_AUTH_USERNAME + SMOKE_AUTH_PASSWORD (demo-login also disabled)"
elif [ "$SMOKE_ALLOW_WRITE" != "1" ]; then
  skip_phase "real-user write chain (checkin/fishing/activity/workprofile/push); remote targets default to read-only — pass SMOKE_ALLOW_WRITE=1 with a dedicated test account to enable"
else
  # ── checkin ────────────────────────────────────────────────────────────────
  log_phase "checkin" "checking in (idempotent) and reading summary"
  checkin_response="$(api_post_json "/api/checkin" '{}')"
  printf '%s' "$checkin_response" | json_assert checkedInToday true
  summary_response="$(api_get "/api/checkin/summary")"
  printf '%s' "$summary_response" | json_assert checkedInToday true

  # ── fishing ────────────────────────────────────────────────────────────────
  log_phase "fishing" "reporting a 600s fishing session and reading summary"
  fishing_response="$(api_post_json "/api/fishing/report" '{"seconds":600}')"
  printf '%s' "$fishing_response" | json_get todaySeconds >/dev/null
  fishing_summary="$(api_get "/api/fishing/summary")"
  today_seconds="$(printf '%s' "$fishing_summary" | json_get todaySeconds)"
  [ "$today_seconds" -ge 600 ] || fail "fishing todaySeconds expected >= 600, got $today_seconds"

  # ── activity ───────────────────────────────────────────────────────────────
  log_phase "activity" "recording a WATER event and reading summary"
  api_post_json "/api/activity/events" '{"type":"WATER"}' >/dev/null
  activity_summary="$(api_get "/api/activity/summary")"
  water_count="$(printf '%s' "$activity_summary" | json_get water)"
  [ "$water_count" -ge 1 ] || fail "activity water expected >= 1, got $water_count"

  # ── badges ─────────────────────────────────────────────────────────────────
  log_phase "badges" "reading badge wall"
  badges_response="$(api_get "/api/badges")"
  printf '%s' "$badges_response" | json_get series >/dev/null

  # ── leaderboard ────────────────────────────────────────────────────────────
  log_phase "leaderboard" "reading fishing leaderboard (day/all)"
  leaderboard_response="$(api_get "/api/leaderboard?board=fishing&dimension=all&period=day")"
  printf '%s' "$leaderboard_response" | json_assert board fishing

  # ── workprofile ────────────────────────────────────────────────────────────
  log_phase "workprofile" "upserting work profile and reading it back"
  profile_response="$(api_put_json "/api/profile/work" '{
    "nickname": "smoke-test",
    "city": "上海",
    "industry": "互联网",
    "jobType": "研发",
    "workStart": "09:00",
    "workEnd": "18:00"
  }')"
  printf '%s' "$profile_response" | json_assert nickname smoke-test
  profile_readback="$(api_get "/api/profile/work")"
  printf '%s' "$profile_readback" | json_assert nickname smoke-test

  # ── push ───────────────────────────────────────────────────────────────────
  log_phase "push" "registering device, updating prefs and marking active"
  device_token="smoke-device-$(date +%s)"
  api_post_json "/api/push/devices" "{\"deviceToken\":\"$device_token\",\"platform\":\"ios\"}" >/dev/null
  prefs_response="$(api_get "/api/push/prefs")"
  printf '%s' "$prefs_response" | json_get frequency >/dev/null
  updated_prefs="$(api_put_json "/api/push/prefs" '{"enabled":true,"frequency":"NORMAL","quietStart":23,"quietEnd":7}')"
  printf '%s' "$updated_prefs" | json_assert frequency NORMAL
  api_post_json "/api/push/active" '{}' >/dev/null

  # ── taunt ──────────────────────────────────────────────────────────────────
  log_phase "taunt" "reading taunt inbox (incremental sync)"
  api_get "/api/taunt/inbox?sinceId=0" >/dev/null

  # ── weekly ─────────────────────────────────────────────────────────────────
  log_phase "weekly" "reading weekly report list"
  api_get "/api/weekly/reports" >/dev/null

  # ── analytics ──────────────────────────────────────────────────────────────
  log_phase "analytics" "reporting an analytics event (permitAll, expect 202)"
  assert_status "202" "POST" "/api/analytics/events" \
    -H 'Content-Type: application/json' \
    -d '{"eventName":"smoke_test","properties":{"source":"smoke-api"}}'
fi

# ── weekly stream (optional, has LLM cost) ───────────────────────────────────
if [ "$SMOKE_WEEKLY" = "1" ] && [ -n "$AUTH_TOKEN" ]; then
  log_phase "weekly-stream" "streaming weekly report generation (delta/done events)"
  weekly_stream_output="$(curl -fsS -N -X POST "$BASE_URL/api/weekly/reports/stream" \
    -H "Authorization: Bearer $AUTH_TOKEN")"
  assert_stream_contains "$weekly_stream_output" 'event:delta' 'delta event'
  assert_stream_contains "$weekly_stream_output" 'event:done' 'done event'
elif [ "$SMOKE_WEEKLY" = "1" ]; then
  skip_phase "weekly stream smoke; requires a real-user token"
else
  skip_phase "weekly stream smoke; set SMOKE_WEEKLY=1 to enable"
fi

# ── roleplay stream (optional, has LLM cost) ─────────────────────────────────
if [ "$SMOKE_ROLEPLAY" = "1" ] && [ -n "$AUTH_TOKEN" ]; then
  log_phase "roleplay-stream" "streaming an AI roleplay reply (delta/done events)"
  persona_code="$(printf '%s' "$personas_response" | json_get .0.code)"
  roleplay_stream_output="$(curl -fsS -N -X POST "$BASE_URL/api/roleplay/chat/stream" \
    -H "Authorization: Bearer $AUTH_TOKEN" \
    -H 'Content-Type: application/json' \
    -d "$(printf '{"persona":"%s","messages":[{"role":"user","content":"今天摸鱼摸得怎么样？"}]}' "$persona_code")")"
  assert_stream_contains "$roleplay_stream_output" 'event:delta' 'delta event'
  assert_stream_contains "$roleplay_stream_output" 'event:done' 'done event'
elif [ "$SMOKE_ROLEPLAY" = "1" ]; then
  skip_phase "roleplay stream smoke; requires a real-user token"
else
  skip_phase "roleplay stream smoke; set SMOKE_ROLEPLAY=1 to enable"
fi

echo "[smoke-api] all checks passed for $BASE_URL"
