# client

- assets：运行时素材，美术分层图、音频、字体、着色器
- autoload：全局单例，EventBus、GameManager、DataDB、SaveSystem、Settings、Network
- components：跨场景复用的零件，公共基类、绘图工具、底座、美术、对话、提示、状态机、着色器
- data：从游戏内容库导出的 JSON，生成物，禁止手改
- scenes：场景文件，主菜单、各层关卡、玩家、敌人、道具、界面、音频
- scripts：GDScript 逻辑，按世界、玩家、实体、道具、界面、音频分类
- shots：开发期截图，doc 子目录放场景文档配图
- tests：Godot 无头回归测试与截图探针
