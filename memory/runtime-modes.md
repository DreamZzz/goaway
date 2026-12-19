# 运行模式

## 后端

- `cd backend && ./start.sh local` — 加载 `.env.local` 或 `.env`，启动 Spring Boot（本地 8080，DB `goaway_db`/`app_user`）
- `cd backend && ./start.sh prod` — 生产口径（绑定 127.0.0.1:8090）

## 前端

- `./start.sh local` — iOS 模拟器 + 本地后端（loopback proxy → 127.0.0.1:8080）
- `./start.sh remote` — 直连远端 base URL（默认取 `APP_REMOTE_API_BASE_URL`，可用
  `frontend/.env.local` 注入；不经本地代理，避免 SSE 卡顿）
- `./start.sh device local|remote "设备名"` — 真机联调；remote 是连生产的主入口
- `./start.sh metro remote` — 只启动 Metro 并写运行时配置

补充：

- iOS bundle：`com.868299.goaway`（`frontend/start.sh` 的 `IOS_APP_BUNDLE_ID` 默认值与 pbxproj 一致）。
- 真机第一次跑 `device remote` 前，先用 Xcode 对同一 Team + Bundle 成功 Run 一次。

## 运行时配置

- 生成文件：`frontend/src/app/config/runtime.generated.js`
- 生成脚本：`frontend/scripts/write-runtime-config.js`（start.sh 调用）
- 本地静态默认（`src/app/config/runtime.js`）：iOS `127.0.0.1:18080` / proxyTarget `8080`，
  两者口径差异见 `memory/follow-ups/tech-debt.md`。

## 游客体验（现状）

- 游客 token：`POST /api/auth/guest` + 头 `X-Guest-Installation-Id`。
- 游客可见：毒鸡汤、榜单只读、人设列表、验证码等公开面；账号型能力（打卡/摸鱼/周报/对线/推送）
  由后端 `requireRealUserId()` 拦截，返回 401。
