# 术语表（goaway）

- `platform`: 后端横切层，承载 config / security / provider / llm（LlmSceneConfig 场景→模型路由）。
- `contexts`: 后端业务域。当前：`account / media / analytics / workprofile / checkin / fishing /
  weekly / mood / leaderboard / activity / admin / roleplay / push / taunt`。
- `checkin`（打卡）: 上班打卡 + 薪资进度（今天已赚多少）。
- `fishing`（摸鱼）: 摸鱼计时上报，摸鱼榜数据源。
- `activity`: 行为事件（WATER / SMOKE / POOP 等）+ 勋章规则引擎，事件级落库。
- `workprofile`: 打工人画像（城市/行业/上下班时间/最讨厌的人）。
- `roleplay`（AI 对线）: 人设流式对线聊天（SSE），LLM 生成。
- `taunt`（毒舌推送）: 定时/场景/召回触发的主动毒舌文案，LLM 千人千面生成 + APNs 推送。
- `mood`: 毒鸡汤 / 树洞（当前语料内置）。
- `weekly`: AI 周报（LLM + SSE）。
- `push`: 设备 token 注册、推送偏好、活跃水位。
- `admin`: 内部运营台（`X-Admin-Secret` 保护，查询/诊断/补齐/重试）。
- `app`: 前端壳层（导航、Auth Context、runtime 配置）。
- `features`: 前端能力模块出口（15 个，见 AGENTS.md Repository Map）。
- `shared`: 前端共享 API client / 生成契约模型 / 通用工具。
- `provider`: 外部能力切换点（media / sms / password-reset / llm / push / moderation / analytics），
  由 `APP_*` env var 激活，见 `docs/provider-matrix.md`。
