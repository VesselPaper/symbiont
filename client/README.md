# client

- assets：运行时素材，逐帧美术、分层图、音频、字体、着色器
- autoload：全局单例，EventBus、GameManager、DataDB、SaveSystem、Settings、Network
- components：跨场景复用的零件，公共基类、绘图工具、底座、斩击碎屑和菜单控件、对话、提示、状态机、着色器
- data：从游戏内容库导出的 JSON，生成物，禁止手改
- scenes：场景文件，主菜单、落井序章、第一幕、玩家、敌人、道具、界面、音频
- scripts：GDScript 逻辑，expedition 放第一幕，world 放落井序章、营火和镜头
- shots：开发期截图，doc 子目录放场景文档配图，scenes 子目录放当前版本全部场景实机截图
- tests：主菜单入口和世界场景依赖检查、Godot 无头回归测试与截图探针
