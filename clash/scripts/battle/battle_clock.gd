class_name BattleClock
extends RefCounted
## Cronômetro da batalha: três minutos normais e depois a prorrogação.

enum Phase { REGULAR, OVERTIME, ENDED }

var elapsed: float = 0.0
var regular_seconds: float = 180.0
var overtime_seconds: float = 120.0
var phase: Phase = Phase.REGULAR


func _init() -> void:
	var s := Balance.section("battle")
	regular_seconds = float(s.get("regular_seconds", 180))
	overtime_seconds = float(s.get("overtime_seconds", 120))


func update(delta: float) -> void:
	if phase == Phase.ENDED:
		return
	elapsed += delta
	if elapsed >= regular_seconds + overtime_seconds:
		elapsed = regular_seconds + overtime_seconds
		phase = Phase.ENDED
	elif elapsed >= regular_seconds:
		phase = Phase.OVERTIME


func time_left() -> float:
	return maxf(0.0, regular_seconds + overtime_seconds - elapsed)
