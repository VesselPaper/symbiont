# 共生之缚 Symbiont

类恶魔城（Metroidvania）2D 游戏，软件工程课程设计项目，第 2 组自主选题。

游戏设定在无魔法、蒸汽时代、神明尚存的深渊地牢。玩家扮演一名普通骑士，在献祭获取力量与守住人性之间抉择。地牢固定为三层，自下而上探索，献祭流与探索流两条成长路线并存：献祭流收集怪物肢体，经祭坛献祭改造部位；探索流依靠钩锁、二段跳、武器升级。第二层需在异教徒与工程师之间二选一，决定后续成长分支。结局按献祭次数结算，分为人类、异化、真结局三种。

## 一、目录

- [一、目录](#一目录)
- [二、技术架构](#二技术架构)
- [三、快速开始](#三快速开始)
- [四、团队协作：成员同步与提交指南](#四团队协作成员同步与提交指南)
- [五、项目结构](#五项目结构)
- [六、致谢（第三方资产）](#六致谢第三方资产)

## 二、技术架构

```
┌─────────────────────────────────────────────────────────┐
│  client/  Godot 4.7 客户端（纯 GDScript）                │
│  autoload 单例: EventBus / GameManager / DataDB /        │
│  SaveSystem / Settings / Network（离线优先）             │
│  scenes / scripts / components / data(JSON)              │
└───────────────┬───────────────────────┬─────────────────┘
                │ REST (离线队列)         │ JSON 数据读取
                ▼                       ▼
┌────────────────────────┐   ┌────────────────────────────┐
│  server/ FastAPI 后端   │   │  client/data/*.json         │
│  MySQL: 账号/远程存档/   │   │  (由 database 生成，勿手改)  │
│  统计埋点/排行榜         │   │            ▲                │
└───────────┬────────────┘   │            │ tools/data/db_export.py
            │                │            │
┌───────────▼────────────┐   │  ┌─────────┴────────────────┐
│  deploy/ docker-compose │   │  │  database/game_data/     │
│  mysql8 + server +      │   └──│  SQLite 游戏内容库        │
│  game-web(nginx)        │      │  (schema.sql/seed.sql)   │
└─────────────────────────┘      └──────────────────────────┘
```

游戏静态数据源位于 `database/game_data`，为 SQLite 库，其中 schema 与 seed 即课程要求提交的数据库脚本文件。数据经 `tools/data/db_export.py` 导出为 `client/data/*.json`，运行时由 `DataDB` 单例加载。修改数据的方式为修改 SQL 后重新导出，不直接改动代码。

课程交付文档位于 `doc` 根目录，共七份，对齐老师要求的功能分析、接口设计、详细设计、部署文档、操作说明、源文件说明、数据库脚本。文件名不带序号，交付编号与文件的对应关系维护在 `doc/项目计划与流程.md` 的映射表。

## 三、快速开始

运行游戏共三步：

1. 打开 Godot。若本机未安装，先运行一次 `scripts\setup.ps1`，脚本会完成环境初始化并安装对应版本。
2. 在 Godot 项目管理器中点击导入，选择 `client\project.godot`。
3. 点击运行按钮或按 F5，游戏启动。

回归测试需在项目根目录执行：

```powershell
scripts\test_all.ps1   # 依次运行数据管道、后端 pytest、Godot 无头回归
```

新手教学共八个环节，依次为移动、跳跃、拾剑、攻击、下劈、战斗、拾取肢体、献祭；第一层锈钟回廊包含入口、钟厅、台阶、祭坛厅、层门；第二层铸炉与圣坛包含 NPC 二选一与封印门；第三层守门者之厅包含 Boss 与两种结局，入口旧货梯可返回起点进入真结局路线。若仅需查看第一层，可在教学关内按 F2 跳转。角色具备待机、走路、跳跃、挥砍、下劈、受击、倒地、复活动作；史莱姆、木桩、祭坛、铁剑、尸体与关卡装饰均由代码建模，音频由 `tools/audio/audio_synth.py` 合成。教学提示显示在屏幕底部，只显示当前一环，完成即切换到下一句。

## 四、团队协作：成员同步与提交指南

代码托管于 GitHub。协作遵循两条原则：开工前更新本地仓库，完成后提交并推送。

> 小组约定：小改动直接推送 main，main 未设置分支保护。美术重做、动画系统、存档格式、剧情大段重写等大范围改动，先建立分支，执行完整回归后再合回 main。

### 首次获取仓库

```
git clone https://github.com/VesselPaper/symbiont.git   # 下载仓库到当前目录
cd symbiont                                             # 进入项目目录
scripts\setup.ps1                                       # 初始化开发环境，安装依赖与对应版本 Godot
```

环境初始化完成后即可运行游戏。若本机已存在旧版本目录，先删除再重新克隆；未安装 Git 时先访问 https://git-scm.com 安装。

### 每次开工前更新本地仓库

```
git pull   # 拉取远端最新提交
```

### 完成后提交

小范围改动，包括修改数值、修正提示、补充台词：

```
git checkout main                      # 切换到 main 分支
git pull                               # 拉取远端最新提交
git add .                             # 暂存全部改动
git commit -m "fix: 具体修改内容"       # 提交并写明改动
git push                              # 推送到远端
```

大范围改动，包括美术重做、动画系统、存档格式、剧情重写。先建立备份分支留出回退路径，再在任务分支上提交：

```
git branch backup/local-日期                    # 建立备份分支，日期按当天填写
git push -u origin backup/local-日期            # 推送备份分支
git checkout -b feature/任务编号-简述           # 建立任务分支
git add .                                       # 暂存全部改动
git commit -m "feat: 具体新增内容"              # 提交并写明新增内容
git push -u origin feature/任务编号-简述        # 推送任务分支并建立远端跟踪
```

### 协作规范

- 分支命名采用 `feature/<任务卡编号>-<简述>`、`fix/<简述>`、`docs/<简述>`、`chore/<简述>`。
- 提交信息格式为 `类型: 具体内容`，类型取 feat、fix、docs、chore。
- 一次只处理一张任务卡，小步提交，便于回退。
- 推送前执行 `scripts/test_all.ps1`，确认全部通过。
- 不得使用强制推送，该操作会覆盖远端他人提交。

## 五、项目结构

```
client/      # Godot 4.7 客户端
server/      # FastAPI 后端
database/    # 数据库工程
tools/       # 工具脚本
deploy/      # docker 部署
art/         # 美术源文件
doc/         # 课程文档与课堂作业，根目录放老师要求的文件，doc/doc 放仓库自有文档
share/       # 技术分享材料
scripts/     # 构建与发布脚本
lab/         # 课堂演示用的存档服务
.github/     # CI 与仓库模板
同步文件夹/   # 供新会话了解项目的同步文档
```

client 下八个子文件夹依次为 assets 运行时素材、autoload 全局单例、components 跨场景零件、data 导出的 JSON、scenes 场景、scripts 逻辑、shots 开发期截图、tests 无头测试。server 下为 app 与 tests，deploy 下为 nginx、html、web-shell，详见各目录 readme。

## 六、致谢（第三方资产）

- [Noto Sans CJK](https://github.com/googlefonts/noto-cjk)（SIL OFL，中文字体）
- [Godot Engine](https://godotengine.org)（MIT）
