## 本次 PR 内容

<!-- 用一句话说明改动内容与对应任务卡 -->

## 关联

- 任务卡：`docs/tasks/M?-??-*.md`（无任务卡的改动，请先补建任务卡）
- Issue：Closes #

## 改动范围

<!-- 列出改动的目录与文件，须与任务卡的改动文件范围一致；范围外文件不得修改 -->

-

## 验收

以下各项全部通过方可合并。

- [ ] 数据管道：`python tools/data/build_game_data.py` 与 `python tools/data/db_export.py` 均无报错
- [ ] 测试：`pytest tools/tests server` 全部通过
- [ ] 客户端冒烟：`godot --headless --path client --script res://tests/smoke_test.gd` 输出 `[smoke] PASS`
- [ ] CI 通过
- [ ] 未修改范围外代码、未修改既定接口与信号签名、未新增功能
- [ ] 数值未写死，统一存放在 `database/game_data` 或 JSON 中
- [ ] 若修改接口、信号或表结构，已同步更新 `doc/系统接口设计文档.md` 或 `doc/系统详细设计.md`

## 截图与试玩说明

<!-- 涉及画面、手感、界面时必填；纯逻辑或文档改动填不涉及 -->

## 遗留问题

<!-- 无遗留问题时填无 -->
