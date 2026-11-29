extends Area2D
## 可交互物公共骨架。
##
## 篝火、守钟人、阵营 NPC、调查点、回程货梯、钟绳、蒸汽靴宝箱、祭坛，
## 原来是八份一样的玩家进出判定：进圈置 true、出圈置 false、出圈藏提示。
## 这里抽一份，子类只实现自己的提示文字与交互结果。

## 玩家是否在交互范围内。子类原来自用的 _in_range、_player_in_range 统一到这里。
var _player_near := false
## 头顶提示框，由子类在 _build_prompt 里创建
var _prompt: Label


## 子类在 _ready 里调用一次，替代各自的两行信号连接。
func _connect_player_sensor() -> void:
	body_entered.connect(_on_player_sensor_entered)
	body_exited.connect(_on_player_sensor_exited)


func _on_player_sensor_entered(body: Node2D) -> void:
	if not body.is_in_group("player"):
		return
	_player_near = true
	_on_player_near_changed(true)


func _on_player_sensor_exited(body: Node2D) -> void:
	if not body.is_in_group("player"):
		return
	_player_near = false
	if _prompt != null:
		_prompt.visible = false
	_on_player_near_changed(false)


## 进出圈时子类要额外做的事，比如换提示文字、按是否已开启决定显示。
func _on_player_near_changed(near: bool) -> void:
	pass
