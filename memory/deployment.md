# Deployment（goaway）

> 部署步骤的事实源是 `backend/DEPLOY_ECS.md`（2026-06-23 生产验证过）。本文件只记录拓扑、
> 端口约定与环境变量清单，避免两处重复维护步骤。

## 拓扑

- 阿里云 ECS：`root@101.37.209.236`（与 social-app / what-to-eat 同机）。
- 域名：`goaway.868299.com`（Nginx TLS，SSE 路由关 `proxy_buffering`，配置见 `ops/ecs/nginx.goaway.868299.com.conf`）。
- App：Spring Boot 监听 `127.0.0.1:8090`。
  - 端口约定：**本地开发 8080**（`server.port=${SERVER_PORT:8080}`）；**生产 `SERVER_PORT=8090`**
    （8080=social-app、8081=what-to-eat 已占用）。8090 不对外开放，仅经 Nginx HTTPS。
- 数据库：PostgreSQL `goaway_db`。本地用户 `app_user`；生产用户 `goaway_user`。
- 进程：systemd 单元 `goaway-backend`，`User=deploy`，副本见 `ops/ecs/goaway-backend.service`
  （实际单元在服务器 `/etc/systemd/system/`）。
- 目录布局：`/opt/goaway/backend/{current,shared,releases}`；生产 env 在
  `/opt/goaway/backend/shared/.env`（600 / deploy:deploy）。
- 日志：`journalctl -u goaway-backend`。

## 关键环境变量（生产 `.env`）

| 变量 | 值 / 说明 |
|---|---|
| `SERVER_PORT` | `8090` |
| `APP_ADMIN_SECRET` | 运营台 `X-Admin-Secret`；未配置则 `/admin/**` 一律 401 |
| `APP_MEDIA_STORAGE_PROVIDER` | `oss`（bucket `goaway-media`） |
| `APP_AUTH_SMS_PROVIDER` | 短信（本地 `log`） |
| `APP_AUTH_PASSWORD_RESET_PROVIDER` | `mail` |
| `APP_LLM_PROVIDER` | `openai-compatible`（deepseek-chat），`app.llm.openai.*` |
| `APP_PUSH_PROVIDER` | `apns`，topic `com.868299.goaway`，需 `APP_PUSH_APNS_KEY_P8/KEY_ID/TEAM_ID` |
| `APP_ANALYTICS_PROVIDER` | 见 provider-matrix（umeng 服务端实现未落地，见 tech-debt） |
| `APP_TAUNT_ENABLED` | 毒舌推送总开关 |
| `SPRING_JPA_HIBERNATE_DDL_AUTO` | `validate`（Flyway 落地后收紧；表结构变更一律走迁移文件） |

完整清单与本地/生产对照见 `docs/provider-matrix.md` 与 `backend/DEPLOY_ECS.md`。

## Schema 管理（Flyway）

- 迁移文件：`backend/src/main/resources/db/migration/V{n}__*.sql`；`spring.flyway.enabled=true`、
  `baseline-on-migrate=true`（均可 env 覆盖）。
- **新环境**：只需建空库（`scripts/bootstrap.sh`），应用首次启动自动应用 `V1__baseline.sql`，无需手工建表。
- **既有库**（生产 `goaway_db`）：首次启动时 `baseline-on-migrate` 将 `flyway_schema_history`
  记为 version 1 BASELINE，不重跑 V1（2026-12-19 已实跑验证）。
- 此后所有表结构变更必须新增 `V{n}__*.sql`，**禁止修改 V1**；`ddl-auto=validate` 会在启动时
  拦截实体与 schema 的漂移。
- `backend/sql/bootstrap.sql` 是 V1 baseline 的同构快照（供人工审阅 / 手工重建），
  改迁移文件时必须同步更新它。

## 发布验收

0. 首次走 `.github/workflows/deploy-backend.yml` 自动发布前的前置检查：在 ECS 确认
   `/opt/goaway/backend/releases` 与 `/opt/goaway/backend/shared/releases` 存在且属主为 `deploy:deploy`。
1. 打包：`cd backend && mvn -DskipTests package`（产物 `goaway-backend-0.0.1-SNAPSHOT.jar`）。
2. 部署脚本：`ops/ecs/deploy-backend.sh`（简单覆盖式）或 `ops/ecs/remote-release.sh deploy`（releases + 回滚）。
3. 机器侧验证：`ops/ecs/verify-backend.sh`（服务 active + 本地/公网探针）。
4. API smoke：`./ops/scripts/smoke-api.sh https://goaway.868299.com`（凭据经 `ops/scripts/.smoke.env` 注入）。
