# Release Watch（发布观察项）

> 发布前后需要观察 / 验证的事项。上线验证通过后删除。

## 最近发布动作

- 2026-06-26：App Store 审核相关修复（APNs .p8、bundle `com.868299.goaway`），见 `docs/APPSTORE_CHECKLIST.md`。

## 待观察

- 新 `ops/scripts/smoke-api.sh` 对生产 `https://goaway.868299.com` 首次全绿验证（本次 S1 重写后尚未在生产跑过）。
  - 注意写操作防误伤：对远端/生产默认 `SMOKE_ALLOW_WRITE=0`，只跑只读探活、游客边界与 admin 门禁；
    如需连 real-user 写链路（打卡/摸鱼/画像/推送注册）一起验，显式 `SMOKE_ALLOW_WRITE=1` 并在
    `ops/scripts/.smoke.env` 里配置**专用测试账号**，避免污染真实数据。
- 首次切 `.github/workflows/deploy-backend.yml` 自动发布前，先在 ECS 确认
  `/opt/goaway/backend/releases` 与 `/opt/goaway/backend/shared/releases` 目录存在且属主为 `deploy:deploy`，
  否则首轮 GitHub Actions 部署会因目录缺失/权限失败。
- 生产 systemd 单元 `goaway-backend`：仓库新增 `ops/ecs/goaway-backend.service` 副本后，确认 `/etc/systemd/system/` 内实际单元与本副本一致。
- `docs/APPSTORE_CHECKLIST.md` 中的 B1（AI 对线强制登录风险）、B2（privacy/support 页面 401）是否在最新审核周期已消除。
