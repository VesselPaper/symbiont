-- 靶场专用初始化：直连数据库、默认口令、用户枚举、明文存储这四关共用。
--
-- 为什么单独一个文件：项目的建库脚本不掺靶场的东西，
-- 这里的账号和表只服务教学，删掉这个文件项目照样跑。

-- 给"直连数据库"这一关准备的弱口令账号：只给读权限，风险刚好是"库被拖走"
CREATE USER IF NOT EXISTS 'range'@'%' IDENTIFIED BY 'range123';
GRANT SELECT ON symbiont.* TO 'range'@'%';
FLUSH PRIVILEGES;

USE symbiont;

-- 给"明文存储"这一关准备的老表：模拟上一代系统迁移时留下的明文口令
CREATE TABLE IF NOT EXISTS legacy_credentials (
  username VARCHAR(64) PRIMARY KEY,
  password VARCHAR(128) NOT NULL,
  note VARCHAR(255) DEFAULT ''
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

INSERT IGNORE INTO legacy_credentials (username, password, note) VALUES
  ('alice', 'alice123', '2023 年注册，历史系统迁移'),
  ('bob', 'bob2024', '2023 年注册，历史系统迁移'),
  ('admin', 'admin888', '运营账号，未改过默认口令');
