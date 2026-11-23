-- 靶场专用初始化：直连数据库、默认口令、用户枚举这几关共用。
--
-- 为什么单独一个文件：项目的建库脚本不掺靶场的东西，
-- 这里的账号只服务教学，删掉这个文件项目照样跑。
--
-- 明文存储那一关不再造"上一代遗留表"这种道具：
-- 报名表 range_users 里的身份证号、手机号本来就是明文存的，连上库就能直接看见。

-- 给"直连数据库"这一关准备的弱口令账号：只给读权限，风险刚好是"库被拖走"
CREATE USER IF NOT EXISTS 'range'@'%' IDENTIFIED BY 'range123';
GRANT SELECT ON symbiont.* TO 'range'@'%';
FLUSH PRIVILEGES;

USE symbiont;

-- 早先版本给明文关造过一张 legacy_credentials 表，现在改成直接看报名表，把它清掉
DROP TABLE IF EXISTS legacy_credentials;
