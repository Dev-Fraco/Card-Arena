extends Node3D
## Cena de batalha: monta a arena e a câmera olhando de cima do lado do jogador.

@onready var builder: ArenaBuilder = $Arena


func _ready() -> void:
	builder.build()
	var cam: Camera3D = $Camera
	var hd := ArenaLayout.half_depth()
	cam.position = Vector3(0, 22.0, hd + 6.0)
	cam.look_at(Vector3(0, 0, 0), Vector3.UP)
