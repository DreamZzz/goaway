# API Contracts（goaway）

> 事实源是代码本身（`backend/src/main/java/com/goaway/contexts/*/api`）。本文件是导航图：接口清单 + 鉴权口径。
> 更新时间：2026-12-19（按当前代码盘点，16 个 Controller）。

## 鉴权模型总览

| 层 | 规则 |
|---|---|
| permitAll | `/api/auth/**`、`/api/analytics/**`、GET `/api/leaderboard/**`、GET `/api/roleplay/personas`、GET `/api/soup/**`、GET `/uploads/**`、GET `/privacy` `/support` `/web/**`、actuator health |
| 登录用户 | 其余 `/api/**` 默认 authenticated |
| 真实用户 | 账号型能力在 controller 内 `requireRealUserId()`，游客 token 返回 401「请登录后使用该功能」 |
| 游客 | `POST /api/auth/guest` 需头 `X-Guest-Installation-Id`（UUID）；auth 限流默认 5 次 / 600s |
| 运营台 | `/admin/**` 靠 `X-Admin-Secret`（= `app.admin.secret`，未配置一律 401）+ AdminRateLimitFilter |

## 接口清单

### Auth — `/api/auth`（AuthController，全部 permitAll）

- `POST /register`、`GET /captcha`、`POST /login`、`POST /demo-login`（`app.demo.test-login.enabled` 默认开）、`POST /guest`
- `POST /sms/send`、`POST /login/sms`、`POST /apple`
- `POST /password/forgot|reset|change`、`POST /email/change/send-code`、`POST /email/change/confirm`

### Users — `/api/users`（UserController）

- `GET /{id}`、`PUT /{id}`、`DELETE /me`

### Activity — `/api/activity`（ActivityController，登录）

- `POST /events`，body `{type: WATER|SMOKE|POOP, durationSeconds?}` → 返回本次新解锁勋章列表（事件驱动勋章规则引擎）
- `GET /summary`

### Badges — `/api/badges`（BadgeController，登录）

- `GET`（全量勋章定义与用户进度）

### Checkin — `/api/checkin`（CheckinController，真实用户）

- `POST`（打卡）、`GET /summary`

### Fishing — `/api/fishing`（FishingController，真实用户）

- `POST /report`，body `{seconds: long ≥ 1}`、`GET /summary`

### Leaderboard — `/api/leaderboard`（LeaderboardController，GET permitAll）

- `GET /boards`
- `GET ?board=fishing&dimension=all&period=day`（游客可看；登录用户会带 currentRealUserId）

### Weekly — `/api/weekly/reports`（WeeklyController，真实用户）

- `POST /stream`（SSE，无请求体，基于本周使用数据生成 AI 周报）
- `GET`（列表）、`GET /{id}`

### Soup — `/api/soup`（SoupController，GET permitAll）

- `GET /daily`、`GET /random` → `{content}`

### Roleplay — `/api/roleplay`（RoleplayController）

- `GET /personas`（permitAll）
- `POST /chat/stream`（SSE，真实用户，body `{persona, customPersona, messages[]}`）
- `POST /report`，body `{content, reason, source}`（内容举报）

### Taunt — `/api/taunt`（TauntController，真实用户）

- `GET /inbox?sinceId=0`（升序 ≤ 50 条）
- `POST /preview`（仅生成不推送）、`POST /test`（生成 + APNs 推送）

### Push — `/api/push`（PushController，真实用户）

- `POST /devices`，body `{deviceToken, platform?}`（默认 ios）→「设备已注册」
- `GET /prefs`、`PUT /prefs`，body `{enabled, frequency, quietStart, quietEnd}`
- `POST /active`（活跃水位）

### WorkProfile — `/api/profile/work`（WorkProfileController，真实用户）

- `GET`、`PUT`，body `{nickname, city, industry, jobType, gender, workStart, workEnd, hatedRelation, hatedNickname, hatedTraits}`

### Analytics — `/api/analytics`（AnalyticsEventController，permitAll）

- `POST /events`、`POST /events/batch` → 202

### Uploads — `/api/uploads`（FileUploadController，登录）

- `POST /single`、`POST /multiple`、`DELETE /{fileName}`

### Admin — `/admin`（AdminController，X-Admin-Secret）

- `GET /meta`、`POST /rules/validate`
- badges CRUD + toggle；leaderboards CRUD + toggle

## 向后兼容约束

App 上线后：DTO 字段只增不删改、枚举只增、接口路径不变、schema 增量迁移（见 CLAUDE.md Working Principles）。

## 契约同步

后端 DTO 是唯一事实源，`contracts/model-sync.config.json` 当前只登记 `User`。其余 DTO 未纳入
`npm run sync-models`，见 `memory/follow-ups/tech-debt.md`。
