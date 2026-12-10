class_name ElixirMeter
extends RefCounted
## Elixir: recupera sozinho e fica mais rápido conforme o minuto da batalha.
## Minutos: 1º e 2º normal, 3º dobrado, 4º (prorrogação) dobrado, 5º triplicado.

var amount: float = 5.0
var max_amount: float = 10.0
var seconds_per_elixir: float = 2.8
var multipliers: Array[float] = [1.0]


func _init() -> void:
	var s := Balance.section("elixir")
	max_amount = float(s.get("max", 10))
	amount = float(s.get("start", 5))
	seconds_per_elixir = float(s.get("seconds_per_elixir", 2.8))
	multipliers.clear()
	for m in s.get("minute_multipliers", [1]):
		multipliers.append(float(m))


func multiplier_at(battle_seconds: float) -> float:
	var minute := int(floor(maxf(0.0, battle_seconds) / 60.0))
	return multipliers[mini(minute, multipliers.size() - 1)]


func regen_per_second(battle_seconds: float) -> float:
	return multiplier_at(battle_seconds) / seconds_per_elixir


func update(delta: float, battle_seconds: float) -> void:
	amount = minf(max_amount, amount + regen_per_second(battle_seconds) * delta)


func can_pay(cost: int) -> bool:
	return amount >= float(cost)


func pay(cost: int) -> bool:
	if not can_pay(cost):
		return false
	amount -= float(cost)
	return true
