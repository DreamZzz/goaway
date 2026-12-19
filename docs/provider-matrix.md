# Provider Matrix（goaway）

> 外部能力全部走 provider 模式：`app.*.provider` 配置键 + `APP_*` env var，
> `@ConditionalOnProperty` 在 `platform/provider/` 下条件装配。业务代码只依赖接口。
> 更新时间：2026-12-19（按当前代码盘点）。

| 能力 | 配置键 | Env | 实现 | 本地默认 | 生产 |
|---|---|---|---|---|---|
| 媒体存储 | `app.media.storage.provider` | `APP_MEDIA_STORAGE_PROVIDER` | `local`（本地磁盘）、`oss`（阿里云 OSS，bucket `goaway-media`） | `local` | `oss` |
| 短信登录 | `app.auth.sms.provider` | `APP_AUTH_SMS_PROVIDER` | 仅 `LogSmsSender`（验证码打日志） | `log` | 未开放（**代码中无 aliyun 实现**，见 tech-debt） |
| 密码找回邮件 | `app.auth.password-reset.provider` | `APP_AUTH_PASSWORD_RESET_PROVIDER` | `log`、`mail`（SMTP，`app.mail.*`） | `log` | `mail` |
| LLM（周报/对线/毒舌/毒鸡汤增强） | `app.llm.provider` | `APP_LLM_PROVIDER` | `mock`、`openai-compatible`（键 `app.llm.openai.*`，生产 base-url `https://api.deepseek.com/v1`，model `deepseek-chat`；场景路由见 `platform/llm/LlmSceneConfig`） | `mock` | `openai-compatible` |
| 远程推送 | `app.push.provider` | `APP_PUSH_PROVIDER` | `log`、`apns`（JDK HttpClient HTTP/2 直连，.p8 token 鉴权，topic `com.868299.goaway`） | `log` | `apns` |
| 内容审核 | `app.moderation.provider` | `APP_MODERATION_PROVIDER` | **无任何实现**（死配置，见 tech-debt） | `passthrough` | 未启用 |
| 行为埋点 | `app.analytics.provider` | `APP_ANALYTICS_PROVIDER` | `log`、`noop`、`umeng`（**UmengAnalyticsSender 有 TODO，服务端上报未实现**） | `log` | 待定（RN SDK 为主通道？见 tech-debt） |

## 相关开关（非 provider 但有环境依赖）

| 键 | Env | 说明 |
|---|---|---|
| `app.admin.secret` | `APP_ADMIN_SECRET` | 运营台 `X-Admin-Secret`；未配置一律 401 |
| `app.push.apns.*` | `APP_PUSH_APNS_KEY_P8/KEY_ID/TEAM_ID/PRODUCTION` | APNs token 鉴权凭据 |
| `app.taunt.enabled` | `APP_TAUNT_ENABLED` | 毒舌推送总开关（默认 true） |
| `app.demo.test-login.enabled` | — | demo_guest 测试登录，默认开（生产建议关闭） |

## 新增 provider 的检查清单

1. 接口 + 至少一个实现 + `@ConditionalOnProperty` 条件装配
2. 更新本表
3. `memory/deployment.md` / `backend/DEPLOY_ECS.md` 的 env 示例
