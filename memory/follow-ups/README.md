# Follow-up 索引

goaway 仓库的遗留事项归口索引。派生源 what-to-eat 的历史 follow-up 已归档到
`memory/archive/what-to-eat/follow-ups/`，与本仓库当前工作无关。

## 文件分工

| 文件 | 用途 |
|---|---|
| `active.md` | 当前冲刺内的进行中 / 待办事项 |
| `release-watch.md` | 发布相关观察项、上线后验证、审核风险 |
| `tech-debt.md` | 明确延期、需要择机处理的技术债（每项只在这里） |

## 当前状态快照（2026-12-19）

- 产品主体 Phase 1~3 已落地：打卡 / 摸鱼 / 榜单 / 勋章 / AI 周报 / 毒鸡汤 / AI 对线 IM / APNs 推送 / 运营台。
- S1 冲刺（文档事实化 + 部署链路恢复）已完成；S2/C（schema baseline 重建 + Flyway）已完成：
  `bootstrap.sql` 重写为 15 张 goaway 表、Flyway `V1__baseline.sql` 落地、`ddl-auto` 收紧为 `validate`（2026-12-19 双路径实跑验证）。
- 剩余遗留：moderation provider 死配置、契约同步只登记 User、Umeng 服务端埋点未实现、SMS 无真实 provider。

## 规则

- 同一事项只放一个 authoritative 文件。
- 完成后立即删除或迁移到本 README 的历史记录（或直接删，git 里有历史）。
- 新发现的延期事项写入 `tech-debt.md`，冲刺任务写入 `active.md`，发布观察写入 `release-watch.md`。
