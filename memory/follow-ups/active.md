# Active（当前冲刺事项）

> 只放当前冲刺内正在进行 / 待开始的事项；完成后删除或迁移。

## S1 — 文档事实化 + 部署链路恢复（进行中）

- [x] what-to-eat 遗留文件归档（`memory/archive/what-to-eat/`、`ops/ecs/archive/what-to-eat/`）
- [x] `AGENTS.md` 重写为 goaway 事实
- [x] `memory/api-contracts.md` / `deployment.md` / `runtime-modes.md` / `glossary.md` 重写
- [x] `docs/provider-matrix.md` 重写
- [x] `CLAUDE.md` / `README.md` 当前进度更新
- [x] `ops/ecs/goaway-backend.service` 新建；`deploy-backend.sh` / `remote-release.sh` / `verify-backend.sh` 默认值切到 goaway
- [x] `ops/scripts/smoke-api.sh` 重写为 goaway 主链路
- [x] `frontend/start.sh` bundle 默认值 `com.868299.eat` → `com.868299.goaway`
- [ ] 生产侧手工动作（不在仓库内）：按 `backend/DEPLOY_ECS.md` 确认 `/etc/systemd/system/goaway-backend.service` 与本仓库副本一致；用新 smoke 对 `https://goaway.868299.com` 跑一次全绿

## S2（待开始）

- schema baseline 重建 + 迁移管理（见 tech-debt 的权威条目，不在这里重复）
- moderation provider 最小闭环（见 tech-debt）

## S3（待开始）

- 契约同步扩量、前端测试补强（见 tech-debt）
- Android 计划重写（见 tech-debt）
