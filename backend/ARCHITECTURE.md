# Backend Architecture

## Package Rules

- `com.goaway.contexts`
  - Business contexts only.
  - Each context is organized as `api`, `application`, `domain`, `infrastructure`.
- `com.goaway.platform`
  - Cross-cutting technical capabilities such as security, config, and external provider abstractions.
- `com.goaway.shared`
  - Context-agnostic response models and shared helpers.

## Current Contexts

- `account`
  - Owns the `User` aggregate and authentication workflows: username+password+captcha register/login, guest session, Apple login, demo-login（测试环境）, token 签发与账号注销。
- `workprofile`
  - Owns the workplace profile（`WorkProfile`），经 `/api/profile/work` GET/PUT 维护，供打卡薪资、周报等场景使用。
- `checkin`
  - Owns check-in（打卡）与薪资进度：`CheckinRecord`，每日幂等打卡，`/api/checkin` 与 `/api/checkin/summary`。
- `fishing`
  - Owns fishing sessions（摸鱼计时）：`FishingSession`，`/api/fishing/report` 上报摸鱼秒数，`/api/fishing/summary` 查询当日累计。
- `activity`
  - Owns activity events（`ActivityEvent`：WATER / SMOKE / POOP / FISH）、勋章规则引擎与 `BadgeDefinition`；对外为 `/api/activity/events`、`/api/activity/summary`、`/api/badges`。
- `leaderboard`
  - Owns 匿名全站排行榜：`/api/leaderboard`，按 board / dimension / period 查询（含游客可读的公开榜面）。
- `weekly`
  - Owns AI 周报：LLM 生成 + SSE 流式输出 + 周报存档（`WeeklyReport`），`/api/weekly/reports`。
- `mood`
  - Owns 每日毒鸡汤：内置语料，无 UGC，`/api/soup/daily` 与 `/api/soup/random`。
- `roleplay`
  - Owns AI 对线 IM：persona 列表与 SSE 流式对话（`/api/roleplay/personas`、`/api/roleplay/chat/stream`），配套 `ContentReport` 举报入口。
- `taunt`
  - Owns 毒舌推送内容：`TauntLog`，`/api/taunt/inbox` 收件、`/api/taunt/preview` 与 `/api/taunt/test` 调试。
- `push`
  - Owns push device 注册（`PushDevice`）、推送偏好与 active 上报：`/api/push/devices`、`/api/push/prefs`、`/api/push/active`；APNs 投递实现在 `platform/provider/push`。
- `analytics`
  - Owns 服务端埋点接入：`/api/analytics/events`（202 异步）；当前 provider 为 log 实现，友盟签名上报未实现（见 follow-ups/tech-debt）。
- `media`
  - Owns 文件上传与存储策略（local / oss provider 切换）。
- `admin`
  - Internal console（运营台）：`X-Admin-Secret` 保护，定位为查询 / 诊断 / 补齐 / 重试，不开放危险写操作。

## Dependency Direction

- `api` -> `application`
- `application` -> `domain` and `infrastructure`
- `domain` must not depend on `api`
- `platform` can be used by any context for technical concerns, but business rules stay inside `contexts/*`

## API 向后兼容规则（App 发布后适用）

App 发布后线上会存在多个客户端版本同时运行。所有后端改动必须遵守：

| 操作 | 规则 |
|---|---|
| DTO 字段 | 只增不删；新增字段必须有默认值，旧客户端不传时不能抛错 |
| 枚举值 | 只增不删不改名；前端对未知枚举值应能降级 |
| API 路径 | 已上线路径不可变更；需重构时保留旧路径代理到新实现 |
| 接口行为 | 修改已有接口逻辑前确认旧版客户端在新行为下不崩溃 |
| DB Schema | 当前 `ddl-auto=update` 且无迁移工具（治理计划见 `memory/follow-ups/tech-debt.md`）；新增列必须 nullable 或有默认值，不可删除/重命名已有列 |

任何违反上述规则的改动视为 **breaking change**，必须在动手前与用户确认。

## Notes

- `User` 聚合统一在 `account`；auth / profile / 账号注销是同一 domain 上的不同入口。
- 公共 API 均为不带版本的路径（`/api/**`）；运营台在 `/admin/**`（`X-Admin-Secret` 保护）。
- 游客拦截由 `requireRealUserId()` 承担（游客可访问的公开面见 `memory/api-contracts.md`）；`GuestAccessControlFilter` 中 meal 时代路径清单为遗留死代码，待清理。
