class_name ArenaLayout
extends RefCounted
## Geometria lógica da arena (sem nós de cena): lados, rio e pontes.
## Eixo X: largura (-width/2 a +width/2). Eixo Z: profundidade.
## Lado do jogador fica em Z positivo; lado do adversário em Z negativo.

enum Side { PLAYER, ENEMY, RIVER }


static func data() -> Dictionary:
	return Balance.section("arena")


static func half_width() -> float:
	return float(data().get("width", 12.0)) * 0.5


static func half_depth() -> float:
	return float(data().get("depth", 20.0)) * 0.5


static func river_half() -> float:
	return float(data().get("river_width", 2.4)) * 0.5


static func bridge_x() -> float:
	return float(data().get("bridge_x", 3.0))


static func side_of(pos: Vector3) -> int:
	if absf(pos.z) <= river_half():
		return Side.RIVER
	return Side.PLAYER if pos.z > 0.0 else Side.ENEMY


static func is_inside(pos: Vector3) -> bool:
	return absf(pos.x) <= half_width() and absf(pos.z) <= half_depth()


static func is_on_bridge(pos: Vector3) -> bool:
	var half_bridge := float(data().get("bridge_width", 2.2)) * 0.5
	return absf(absf(pos.x) - bridge_x()) <= half_bridge and absf(pos.z) <= river_half()


## Ponto de passagem mais próximo que leva a unidade do lado atual até o alvo.
## Fora do rio a passagem é o próprio alvo; cruzando o rio, escolhe a ponte mais próxima.
static func waypoint_towards(from: Vector3, target: Vector3) -> Vector3:
	var from_side := side_of(from)
	var target_side := side_of(target)
	var crosses := (from_side == Side.PLAYER and target_side == Side.ENEMY) or (from_side == Side.ENEMY and target_side == Side.PLAYER)
	if not crosses:
		return target
	var bx := bridge_x()
	var pick_x := bx if absf(from.x - bx) <= absf(from.x + bx) else -bx
	return Vector3(pick_x, 0.0, 0.0)
