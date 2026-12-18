# tools

- art：美术素材处理，单张角色图抠底对齐成 113x200 透明帧，多格整图按行列或按连通块拆成逐帧，跳跃按五行拆成五套并保持源图原始像素，从成品帧切出空头盔道具。cels 把主角整帧图打包成图集和目录，待机、奔跑、跳跃和攻击用 art/player 的手绘帧
- audio：音频生成与体检，合成底层、曲目定义、素材导入、响度与频谱检查
- data：数据管道，build_game_data.py 建 SQLite，db_export.py 导出 JSON
- report：文档转换，场景文档生成、Markdown 转 docx、周报填充
- tests：工具自身的 pytest
