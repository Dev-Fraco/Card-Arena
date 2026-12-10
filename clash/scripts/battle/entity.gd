class_name Entity
extends RefCounted
## Unidade ou torre em batalha: dados de combate e posição. Sem nós de cena.

var id: int = 0
var side: int = 0
var card_id: String = ""
var is_tower := false
var is_king := false
var active := true
var alive := true
var counted := false
var hp := 0.0
var max_hp := 0.0
var damage := 0.0
var speed := 0.0
var range_value := 1.0
var cooldown_max := 1.0
var cooldown := 0.0
var attack := "melee"
var target_mode := "any"
var flying := false
var radius := 0.5
var area := 0.0
var heal_amount := 0.0
var pos := Vector3.ZERO
var target: Entity = null
var retarget_timer := 0.0


func take_damage(amount: float) -> void:
	if not alive or amount <= 0.0:
		return
	hp = maxf(0.0, hp - amount)
	if is_tower:
		active = true
	if hp <= 0.0:
		alive = false


func heal_by(amount: float) -> void:
	if alive and amount > 0.0:
		hp = minf(max_hp, hp + amount)
