# Frontend Guide

## 结构

- `src/app`: app shell、provider、navigation、runtime config
- `src/features`: activity / auth / badges / checkin / fishing / home / leaderboard / media / mood / onboarding / profile / push / reminders / roleplay / weekly
- `src/shared`: shared api client 与共享导出

## 常用命令

```bash
npm install
npm run lint
npm test -- --runInBand
./start.sh local
./start.sh remote
```

## 设计原则

- 业务能力从 `features` 暴露，不从 `screens` 直接耦合。
- `src/services/api.js` 是兼容入口；新代码优先从 feature API 或 `shared/api/client` 取能力。
- 运行时配置统一收敛到 `src/app/config/*`。
- 当前前端主链路围绕游客/登录、首页场景（打卡 / 摸鱼）、排行榜与勋章、AI 周报、毒鸡汤与 AI 对线展开，推送提醒与设置为辅助能力。
