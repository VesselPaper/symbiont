extends CharacterBody2D
## 敌人公共骨架。
##
## 四个敌人原来各自写了一份扣血、重力下落、找玩家的代码，这里抽成一份。
## 真正有差异的部分留在子类：受击闪什么颜色、播什么音效、死亡怎么演出，
## 由子类实现 _flash_hit、_play_hit_sfx、_on_damaged、_die 这几个钩子。
##
## 子类在 _ready 里把自己脚本顶部的 GRAVITY、MAX_FALL_SPEED 赋给这里两个变量，
## 不要改常量本身，避免同一份数值出现两处。

var hp: int = 1
var max_hp: int = 1
## 已经死掉的敌人不再吃伤害，也不会重复播死亡演出
var is_dying := false
var gravity := 1600.0
var max_fall_speed := 900.0


## 唯一入口：扣血、播受击表现、判定死亡。子类不要各写一份。
func take_damage(amount: int) -> void:
	if hp <= 0 or is_dying:
		return
	hp = maxi(hp - amount, 0)
	_flash_hit()
	_play_hit_sfx()
	_on_damaged()
	if hp <= 0:
		_die()


## 受击闪色，子类按自己的视觉节点实现。
func _flash_hit() -> void:
	pass


## 受击音效。普通敌人统一用 enemy_hit，首领换 boss_hit 时覆写本方法。
func _play_hit_sfx() -> void:
	GameManager.play_sfx("enemy_hit", -2.0)


## 扣血之后的额外反应，守门者在半血进二阶段就挂在这里。
func _on_damaged() -> void:
	pass


## 死亡演出，子类覆写并保留自己的动画与信号顺序。
func _die() -> void:
	is_dying = true


## 按 "player" 分组找玩家，无效时返回 null，调用方要判空。
func _get_player() -> Node2D:
	return get_tree().get_first_node_in_group("player")


## 不在地面时按各自的重力与下落上限加速。
func _apply_gravity(delta: float) -> void:
	if not is_on_floor():
		velocity.y = minf(velocity.y + gravity * delta, max_fall_speed)
