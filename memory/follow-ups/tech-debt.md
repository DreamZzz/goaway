# Tech Debt（延期事项权威清单）

> 每项只在这里。完成后删除。

## P0

### schema 无版本化管理，bootstrap.sql 失真

- `backend/sql/bootstrap.sql` 仍是 meal 时代 18 张旧表；goaway 实际 14 个实体（CheckinRecord / FishingSession / ActivityEvent / BadgeDefinition / PushDevice / TauntLog / WeeklyReport / ContentReport / WorkProfile 等）一张都不在。
- 无 Flyway / Liquibase，生产靠 `ddl-auto=update` 盲改。
- 计划：短期用 `pg_dump --schema-only` 反向重建 baseline；中期引入 Flyway 并把 `ddl-auto` 收紧为 `validate`。**在任何下一次表结构变更前完成**。

## P1

### moderation provider 死配置

- `app.moderation.provider=passthrough` 存在，但代码无任何读取方 / 实现。AI 生成内容只有用户举报（ContentReport）兜底。
- 计划：先做接口 + Passthrough 实现消除死配置，接入周报生成与对线回复出口；真实审核（阿里云内容安全）等有合规压力再切。

### UmengAnalyticsSender 未实现（TODO）

- 服务端埋点只打日志。需决策：补签名 POST，或明确 RN SDK 为主通道、后端留痕即可（倾向后者）。

### SMS 登录无真实实现

- `SmsSender.ProviderMode` 只有 `LOG`；代码中不存在 aliyun 实现（CLAUDE.md / DEPLOY_ECS.md 中
  "生产切 aliyun" 的表述超前于代码）。确认产品是否开放手机号登录：不开放则删掉相关表述，开放则补实现。

### App Store 资产文档缺失

- 原 `frontend/APP_STORE_ASSETS.md` 是 what-to-eat 的上架资产（bundle `com.868299.eat`、订阅商品 ID、eat.868299.com URL 等），已归档到 `memory/archive/what-to-eat/APP_STORE_ASSETS.md` 仅作参考。
- goaway 需重建自己的上架资产文档（App 名称「狗啊喂」、bundle `com.868299.goaway`、无 IAP、goaway.868299.com 的 privacy/support/marketing URL），提交前完成；ASC 元数据任务本身由 `docs/APPSTORE_CHECKLIST.md` M3 跟踪。

### Android 计划缺失

- `memory/archive/what-to-eat/follow-ups/android-plan.md` 是派生源内容。goaway 需要自己的 Android 阶段计划（当前 iOS-first，Android 只需不破坏）。
- Android 原生层仍是派生源遗留：包名 `com.eat868299`、`MealVoiceRecorderModule/Package`（派生源的语音录音模块，goaway 无对应功能但仍在 MainApplication 注册）。app_name 已改为「狗啊喂」；包名迁移与模块去留在制定 Android 计划时一并处理。

## P2

### 契约同步只登记 User

- `contracts/model-sync.config.json` 未登记 checkin / fishing / badges / leaderboard / push / taunt / weekly 等 DTO；前端靠手写 api.js，漂移风险大。

### 前端测试覆盖薄

- 仅 8 个测试文件 vs 15 个 feature。优先补：榜单计算、勋章 tiers、reminders scheduler、imStore。

### GuestAccessControlFilter 死代码

- `isForbiddenForGuest` 仍列 meal / subscription / inventory / users 路径（what-to-eat 遗留），goaway 语境下实际由 `requireRealUserId()` 承担游客拦截。待清理，避免误导。

### 本地端口口径疑点

- `frontend/src/app/config/runtime.js` iOS 本地默认 `127.0.0.1:18080`，proxyTarget 是 `8080`，两者不一致，需澄清（可能是有意为之的 dev proxy 约定）。
