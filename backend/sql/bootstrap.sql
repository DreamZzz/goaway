-- goaway baseline schema (PostgreSQL)
--
-- Maintenance rule:
-- - 本文件是新环境一键建库的 schema baseline，与
--   `src/main/resources/db/migration/V1__baseline.sql` 保持同构（表/列/约束名一致）。
-- - 自 Flyway 引入后，所有表结构变更一律走 `db/migration/V{n}__xxx.sql`，
--   不再直接改本文件；本文件仅在引入新 baseline 版本时同步重写。
-- - 表结构、字段语义、关系或迁移策略变化时，必须同次更新就地注释。
--
-- 结构来源：2026-12-19 从 goaway_db 生产库 `pg_dump --schema-only` 导出核对。
-- 约束命名说明：以 `uk` + 随机串命名的唯一约束来自实体上的
-- `@Column(unique = true)`（Hibernate 自动命名），为与既有生产库保持一致而保留原名，
-- 逻辑含义见各表注释。

-- users:
-- - 账号根表：登录凭据（密码/手机号/Apple）、基础资料、登录失败计数。
-- - email / phone / apple_user_id / username 均唯一（phone、apple 可为空）。
CREATE TABLE IF NOT EXISTS users (
    id BIGSERIAL PRIMARY KEY,
    username VARCHAR(50) NOT NULL,
    display_name VARCHAR(50),
    email VARCHAR(100) NOT NULL,
    phone VARCHAR(20),
    password VARCHAR(120) NOT NULL,
    avatar_url VARCHAR(255),
    bio VARCHAR(200),
    gender VARCHAR(20),
    birthday DATE,
    region VARCHAR(100),
    apple_user_id VARCHAR(255),
    failed_login_attempts INTEGER NOT NULL DEFAULT 0,
    created_at TIMESTAMP,
    updated_at TIMESTAMP,
    CONSTRAINT ukr43af9ap4edm43mmtq01oddj6 UNIQUE (username),
    CONSTRAINT uk6dotkott2kjsp8vw4d0m25fb7 UNIQUE (email),
    CONSTRAINT ukdu5v5sr43g5bfnji4vb8hg5s3 UNIQUE (phone),
    CONSTRAINT ukhy4e6lnpk9umvwr00axmu3pgx UNIQUE (apple_user_id)
);

-- guest_profiles:
-- - 游客档案：按 installation 指纹哈希（SHA-256 hex，64 位）识别游客，1:1 挂到内部游客账号。
-- - 记录试用配额（trial_max_count / trial_used_count）、首末次出现 IP 哈希、
--   风控封禁窗口（blocked_until）与最近活跃时间。仅存哈希，不落原始设备标识。
CREATE TABLE IF NOT EXISTS guest_profiles (
    id BIGSERIAL PRIMARY KEY,
    user_id BIGINT NOT NULL,
    installation_hash VARCHAR(64) NOT NULL,
    trial_max_count INTEGER NOT NULL,
    trial_used_count INTEGER NOT NULL,
    first_seen_ip_hash VARCHAR(64),
    last_seen_ip_hash VARCHAR(64),
    blocked_until TIMESTAMP,
    last_auth_at TIMESTAMP,
    last_seen_at TIMESTAMP,
    created_at TIMESTAMP,
    updated_at TIMESTAMP,
    CONSTRAINT uk71u2kjkb5uuf2g47vwuhse2m3 UNIQUE (user_id),
    CONSTRAINT uk_guest_profiles_installation_hash UNIQUE (installation_hash),
    CONSTRAINT fkgutdrdvn7eri46j18y9lkvra4 FOREIGN KEY (user_id) REFERENCES users (id)
);

-- work_profiles:
-- - 职场档案（1:1 user）：城市 / 行业 / 岗位类型 / 上下班时间，为毒鸡汤与周报提供语境。
-- - hated_* 三字段是用户登记的"对线对象"人设（昵称 / 关系 / 特征），AI 对线据此生成。
CREATE TABLE IF NOT EXISTS work_profiles (
    id BIGSERIAL PRIMARY KEY,
    user_id BIGINT NOT NULL,
    nickname VARCHAR(30),
    city VARCHAR(40),
    industry VARCHAR(40),
    job_type VARCHAR(40),
    gender VARCHAR(16),
    work_start VARCHAR(8),
    work_end VARCHAR(8),
    hated_nickname VARCHAR(40),
    hated_relation VARCHAR(40),
    hated_traits VARCHAR(300),
    created_at TIMESTAMP,
    updated_at TIMESTAMP,
    CONSTRAINT ukj8ardu4yw0217gb3pxt8owesg UNIQUE (user_id)
);
CREATE INDEX IF NOT EXISTS idx_work_profiles_city ON work_profiles (city);
CREATE INDEX IF NOT EXISTS idx_work_profiles_industry ON work_profiles (industry);
CREATE INDEX IF NOT EXISTS idx_work_profiles_job_type ON work_profiles (job_type);

-- checkin_records:
-- - 每日打卡：每用户每天至多一条（uk_checkin_user_date），streak_count 为连续打卡天数。
CREATE TABLE IF NOT EXISTS checkin_records (
    id BIGSERIAL PRIMARY KEY,
    user_id BIGINT NOT NULL,
    checkin_date DATE NOT NULL,
    streak_count INTEGER NOT NULL,
    created_at TIMESTAMP,
    CONSTRAINT uk_checkin_user_date UNIQUE (user_id, checkin_date)
);
CREATE INDEX IF NOT EXISTS idx_checkin_user_date ON checkin_records (user_id, checkin_date);

-- fishing_sessions:
-- - 摸鱼时长：每用户每天一行（uk_fishing_user_date），total_seconds 为当日累计摸鱼秒数。
CREATE TABLE IF NOT EXISTS fishing_sessions (
    id BIGSERIAL PRIMARY KEY,
    user_id BIGINT NOT NULL,
    session_date DATE NOT NULL,
    total_seconds BIGINT NOT NULL,
    updated_at TIMESTAMP,
    CONSTRAINT uk_fishing_user_date UNIQUE (user_id, session_date)
);
CREATE INDEX IF NOT EXISTS idx_fishing_user_date ON fishing_sessions (user_id, session_date);

-- activity_events:
-- - 行为事件流水（摸鱼/喝水/抽烟/蹲坑等），驱动勋章规则引擎与榜单聚合。
-- - type 枚举：WATER / SMOKE / POOP / FISH；duration_seconds 为事件时长（秒）。
CREATE TABLE IF NOT EXISTS activity_events (
    id BIGSERIAL PRIMARY KEY,
    user_id BIGINT NOT NULL,
    type VARCHAR(16) NOT NULL,
    duration_seconds INTEGER,
    occurred_at TIMESTAMP,
    CONSTRAINT activity_events_type_check CHECK (type IN ('WATER', 'SMOKE', 'POOP', 'FISH'))
);
CREATE INDEX IF NOT EXISTS idx_activity_time ON activity_events (occurred_at);
CREATE INDEX IF NOT EXISTS idx_activity_user_type_time ON activity_events (user_id, type, occurred_at);

-- badge_definitions:
-- - 勋章定义（运营配置）：badge_key 全局唯一；rule_json 为规则引擎 DSL；
--   kind 区分勋章类别；enabled / sort_order 控制展示。
CREATE TABLE IF NOT EXISTS badge_definitions (
    id BIGSERIAL PRIMARY KEY,
    badge_key VARCHAR(40) NOT NULL,
    title VARCHAR(80) NOT NULL,
    description VARCHAR(200),
    icon VARCHAR(40),
    kind VARCHAR(16),
    rule_json TEXT NOT NULL,
    enabled BOOLEAN NOT NULL,
    sort_order INTEGER NOT NULL,
    created_at TIMESTAMP,
    updated_at TIMESTAMP,
    CONSTRAINT uk_badge_def_key UNIQUE (badge_key)
);

-- user_badges:
-- - 用户获得勋章记录：同一用户同一勋章唯一（uk_user_badge）。
CREATE TABLE IF NOT EXISTS user_badges (
    id BIGSERIAL PRIMARY KEY,
    user_id BIGINT NOT NULL,
    badge_key VARCHAR(40) NOT NULL,
    earned_at TIMESTAMP,
    CONSTRAINT uk_user_badge UNIQUE (user_id, badge_key)
);
CREATE INDEX IF NOT EXISTS idx_user_badges_user ON user_badges (user_id);

-- leaderboard_definitions:
-- - 榜单定义（运营配置）：board_key 全局唯一；score_expr_json 为计分表达式，
--   having_rule_json 为过滤规则；period_default 为默认统计周期；unit 为数值单位。
CREATE TABLE IF NOT EXISTS leaderboard_definitions (
    id BIGSERIAL PRIMARY KEY,
    board_key VARCHAR(40) NOT NULL,
    title VARCHAR(80) NOT NULL,
    score_expr_json TEXT NOT NULL,
    having_rule_json TEXT,
    period_default VARCHAR(8),
    unit VARCHAR(16),
    enabled BOOLEAN NOT NULL,
    sort_order INTEGER NOT NULL,
    created_at TIMESTAMP,
    updated_at TIMESTAMP,
    CONSTRAINT uk_lb_def_key UNIQUE (board_key)
);

-- weekly_reports:
-- - AI 周报：week_key 标识周（如 2026-W51）；input_text 为用户输入素材，content 为生成结果。
-- - status 枚举：GENERATING / DONE / FAILED（SSE 生成链路）。
CREATE TABLE IF NOT EXISTS weekly_reports (
    id BIGSERIAL PRIMARY KEY,
    user_id BIGINT NOT NULL,
    week_key VARCHAR(16),
    input_text TEXT,
    content TEXT,
    status VARCHAR(16) NOT NULL,
    created_at TIMESTAMP,
    updated_at TIMESTAMP,
    CONSTRAINT weekly_reports_status_check CHECK (status IN ('GENERATING', 'DONE', 'FAILED'))
);
CREATE INDEX IF NOT EXISTS idx_weekly_user_created ON weekly_reports (user_id, created_at);

-- content_reports:
-- - AI 内容举报：source 标注内容来源场景；handled 为运营处理标记。
-- - user_id 可空（游客也可举报）。
CREATE TABLE IF NOT EXISTS content_reports (
    id BIGSERIAL PRIMARY KEY,
    user_id BIGINT,
    source VARCHAR(24),
    content VARCHAR(1000) NOT NULL,
    reason VARCHAR(200),
    handled BOOLEAN NOT NULL,
    created_at TIMESTAMP
);
CREATE INDEX IF NOT EXISTS idx_content_reports_created ON content_reports (created_at);

-- push_devices:
-- - APNs 设备令牌：device_token 全局唯一（同一设备重复注册做覆盖），platform 区分 iOS/Android。
CREATE TABLE IF NOT EXISTS push_devices (
    id BIGSERIAL PRIMARY KEY,
    user_id BIGINT NOT NULL,
    device_token VARCHAR(200) NOT NULL,
    platform VARCHAR(16),
    created_at TIMESTAMP,
    updated_at TIMESTAMP,
    CONSTRAINT ukihgqld380esk9sfcmqhfpwbhw UNIQUE (device_token)
);
CREATE INDEX IF NOT EXISTS idx_push_devices_user ON push_devices (user_id);

-- push_preferences:
-- - 推送偏好（1:1 user）：enabled 总开关；frequency 枚举 OFF / LOW / NORMAL / HIGH；
--   quiet_start / quiet_end 为免打扰小时段（0-23，可跨天）；
--   last_taunt_at / last_active_at 供推送频控与召回策略使用。
CREATE TABLE IF NOT EXISTS push_preferences (
    id BIGSERIAL PRIMARY KEY,
    user_id BIGINT NOT NULL,
    enabled BOOLEAN NOT NULL,
    frequency VARCHAR(16) NOT NULL,
    quiet_start INTEGER,
    quiet_end INTEGER,
    last_taunt_at TIMESTAMP,
    last_active_at TIMESTAMP,
    created_at TIMESTAMP,
    updated_at TIMESTAMP,
    CONSTRAINT uk4pqdfmt56yhc48ll0u6vpx7xf UNIQUE (user_id),
    CONSTRAINT push_preferences_frequency_check CHECK (frequency IN ('OFF', 'LOW', 'NORMAL', 'HIGH'))
);

-- taunt_logs:
-- - 毒鸡汤/AI 对线推送留痕：trigger_type 枚举 SCHEDULED（定时）/ RECALL（召回）/
--   SCENE_MONDAY（周一场景）/ SCENE_FRIDAY（周五场景）；success 标记 APNs 是否送达受理。
CREATE TABLE IF NOT EXISTS taunt_logs (
    id BIGSERIAL PRIMARY KEY,
    user_id BIGINT NOT NULL,
    trigger_type VARCHAR(24) NOT NULL,
    content VARCHAR(200) NOT NULL,
    detail VARCHAR(200),
    success BOOLEAN NOT NULL,
    sent_at TIMESTAMP,
    CONSTRAINT taunt_logs_trigger_type_check CHECK (trigger_type IN ('SCHEDULED', 'RECALL', 'SCENE_MONDAY', 'SCENE_FRIDAY'))
);
CREATE INDEX IF NOT EXISTS idx_taunt_logs_user_time ON taunt_logs (user_id, sent_at);

-- llm_scene_config:
-- - 按场景的 LLM 接入配置（运营台可改）：主键为 scene，枚举 WEEKLY / GENERAL；
--   每场景独立 api_key / base_url / model / fallback_model / timeout_ms。
CREATE TABLE IF NOT EXISTS llm_scene_config (
    scene VARCHAR(32) PRIMARY KEY,
    api_key VARCHAR(255) NOT NULL,
    base_url VARCHAR(255) NOT NULL,
    model VARCHAR(128) NOT NULL,
    fallback_model VARCHAR(128),
    timeout_ms INTEGER NOT NULL,
    updated_at TIMESTAMP,
    CONSTRAINT llm_scene_config_scene_check CHECK (scene IN ('WEEKLY', 'GENERAL'))
);
