-- ============================================================
-- 共生之缚 Symbiont —— 服务器数据库 Schema（MySQL 8）
-- 版本: v1（M0）
-- 说明: 远程存档 / 统计埋点
-- 执行: mysql -u root -p < database/schema.sql
-- 对应: server/app/models.py（SQLAlchemy 模型与之一致）
-- ============================================================

CREATE DATABASE IF NOT EXISTS symbiont
  DEFAULT CHARACTER SET utf8mb4
  DEFAULT COLLATE utf8mb4_unicode_ci;
USE symbiont;

-- 远程存档（按设备与槽位）
CREATE TABLE IF NOT EXISTS saves (
  id         BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  device_id  VARCHAR(64)     NOT NULL,
  slot       TINYINT UNSIGNED NOT NULL DEFAULT 1,
  save_data  JSON            NOT NULL,      -- 与客户端存档 Schema v1 一致
  updated_at DATETIME        NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  UNIQUE KEY uk_saves_device_slot (device_id, slot)
) ENGINE=InnoDB;

-- 统计埋点（游戏事件流：献祭/死亡/结局/时长……）
CREATE TABLE IF NOT EXISTS events (
  id         BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  event      VARCHAR(64)     NOT NULL,
  payload    JSON            NULL,
  created_at DATETIME        NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  KEY idx_events_created (created_at),
  KEY idx_events_event (event)
) ENGINE=InnoDB;
