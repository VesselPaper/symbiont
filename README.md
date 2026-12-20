# 共生之缚 Symbiont

类恶魔城（Metroidvania）2D 游戏，软件工程课程设计项目，第 2 组自主选题。

玩家从落钟井醒来，和寄生体共用一具身体。第一幕由五个区域、十五间相连的房间组成。帮机械师修好水泵后，可以穿蒸汽靴穿越断轨，也可以提前在泵房改造双腿。归还名牌、分配余汽和解开礼堂的旧信匣，会改变升井时听见的声音。第一幕在升降机处结束。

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
│  MySQL: 远程存档/       │   │  (由 database 生成，勿手改)  │
│  统计埋点                │   │            ▲                │
└───────────┬────────────┘   │            │ tools/data/db_export.py
            │                │            │
┌───────────▼────────────┐   │  ┌─────────┴────────────────┐
│  deploy/ docker-compose │   │  │  database/game_data/     │
│  mysql8 + server +      │   └──│  SQLite 游戏内容库        │
│  game-web(nginx)        │      │  (schema.sql/seed.sql)   │
└─────────────────────────┘      └──────────────────────────┘
```

游戏静态数据源位于 `database/game_data`，为 SQLite 库，其中 schema 与 seed 即课程要求提交的数据库脚本文件。数据经 `tools/data/db_export.py` 导出为 `client/data/*.json`，运行时由 `DataDB` 单例加载。修改数据的方式为修改 SQL 后重新导出，不直接改动代码。

仓库自有文档位于 `doc/doc`，各代码文件的用途和关键函数见 [代码文件解析](doc/doc/代码文件解析.md)，剧情策划、台词、地图设计和建模优化的代码功能与逻辑关系见 [剧情台词地图建模代码解析](doc/doc/剧情台词地图建模代码解析.md)，Word 版本见 [剧情台词地图建模代码解析.docx](doc/doc/剧情台词地图建模代码解析.docx)，怪物属性和主角攻击数值见 [战斗数值整理](doc/doc/战斗数值整理.md)。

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

在 Godot 打开 client 工程后按 F5 从主菜单运行。新游戏播放 104 秒的《雨幕》。主角在雨中尾随教会，被掳后坠入落钟井。长按 Esc 1.2 秒可以跳过，继续存档直接进入地图。主角闭眼横身坠地。选择生后起身，第一次向石眼献祭后恢复远视。沿岩洞走到屏幕边缘即可换景，铁匠铺和矿车棚保留按键出入。主角的整身帧在构建时绘制，首领、怪物和三位居民各有动作图集。窗口图标和桌面版图标用主角头盔画像。主菜单可查井下手册，旅记可查交班残页。长按 Esc 跳过序章，A 和 D 移动，空格跳跃，S 加空格下穿薄台，J 攻击，空中按住 S 再按 J 下劈，K 互动，Shift 使用移动能力，Q 喝药，M 查看地图，Tab 打开旅记。菜单里用方向键或 WASD 移动焦点，K 确认。存档按第一幕房间恢复，旧地图存档不再读取。详见 [第一幕试玩说明](doc/doc/第一幕试玩说明.md)。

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
tools/       # 工具脚本，含美术处理、数据管道和报告生成
deploy/      # docker 部署
art/         # 美术源文件，player 放主角手绘的奔跑、跳跃、攻击帧，cels 放主角图集用的原画，sprites_src/player 放人物分层模板和逐帧序列图，tiles_src/terrain_preview 放五区包边地形预览素材
doc/         # 课程文档与课堂作业，根目录放老师要求的文件，doc/doc 放仓库自有文档
share/       # 技术分享材料
scripts/     # 构建与发布脚本
lab/         # 课堂演示用的存档服务
.github/     # CI 与仓库模板
同步文件夹/   # 供新会话了解项目的同步文档
```

client 下八个子文件夹依次为 assets 运行时素材含五区包边地形纹理、autoload 全局单例、components 跨场景零件、data 导出的 JSON、scenes 场景、scripts 逻辑含 1.5 倍主角缩放、紧锁惯性镜头、无缝地形衔接、守灯街村落背景、铁匠铺矿车棚室内以及三阶锻刃商店和守卫动态血量数值体系、shots 开发期截图及全部场景截图、tests 无头测试。server 下为 app 与 tests，deploy 下为 nginx、html、web-shell，详见各目录 readme。

## 六、致谢（第三方资产）

- [Noto Sans CJK](https://github.com/googlefonts/noto-cjk)（SIL OFL，中文字体）
- [Godot Engine](https://godotengine.org)（MIT）
