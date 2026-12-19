# Backend Validation Guide

## 本地最小验证

```bash
cd backend
./start.sh local
```

另开终端：

```bash
./ops/scripts/smoke-api.sh                                # 默认 http://127.0.0.1:8080
./ops/scripts/smoke-api.sh https://goaway.868299.com      # 生产发布验收
```

smoke 覆盖：健康检查（actuator UP）→ captcha → 游客链路（guest / soup / 公开榜 / personas，游客写操作应 401）→ admin 鉴权 → 真实用户链路（checkin / fishing / activity / badges / leaderboard / workprofile / push / taunt / weekly / analytics）。真实用户凭据通过 `ops/scripts/.smoke.env`（gitignored）注入：`SMOKE_AUTH_TOKEN` 或 `SMOKE_AUTH_USERNAME/PASSWORD`，都没有时尝试 demo-login（生产 403 自动跳过该段）。可选段：`SMOKE_ADMIN_SECRET`、`SMOKE_WEEKLY=1`、`SMOKE_ROLEPLAY=1`（后两者有 LLM 成本）。

## provider 验证建议

- 大模型：切 `APP_LLM_PROVIDER=openai-compatible`，验证 AI 周报生成与 AI 对线回复（SSE `delta`/`done` 事件）。
- 推送：切 `APP_PUSH_PROVIDER=apns` 并配置 ApnsJwt（key id / team id / .p8），真机验证毒舌推送投递；sandbox/production 由 `APP_PUSH_APNS_PRODUCTION` 控制（切换时机见 `docs/APPSTORE_CHECKLIST.md` M5）。
- 埋点：`APP_ANALYTICS_PROVIDER` 当前仅 log 实现（`/api/analytics/events` 返回 202）；友盟服务端签名未实现，RN SDK 为主通道（决策见 `memory/follow-ups/tech-debt.md`）。
- 邮件：切 `APP_AUTH_PASSWORD_RESET_PROVIDER=mail`，验证找回密码验证码投递。
- 短信：当前仅 `log` 实现，手机号登录未开放（见 `memory/follow-ups/tech-debt.md`）。
- 存储：切 `APP_MEDIA_STORAGE_PROVIDER=oss`，验证上传返回绝对地址。

## 回归接口

- `GET /api/auth/captcha`
- `POST /api/auth/guest`（需 `X-Guest-Installation-Id` UUID 头）
- `POST /api/auth/register`
- `POST /api/auth/login`
- `GET /api/checkin/summary`
- `POST /api/checkin`（每日幂等）
- `POST /api/fishing/report`
- `GET /api/fishing/summary`
- `POST /api/activity/events`
- `GET /api/activity/summary`
- `GET /api/badges`
- `GET /api/leaderboard`
- `GET /api/profile/work` / `PUT /api/profile/work`
- `POST /api/push/devices`
- `GET /api/push/prefs` / `PUT /api/push/prefs`
- `GET /api/soup/daily`
- `GET /api/roleplay/personas`
- `GET /api/weekly/reports`
- `GET /api/taunt/inbox`
- `POST /api/analytics/events`（202）
