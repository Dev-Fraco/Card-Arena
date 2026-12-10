class_name Balance
extends RefCounted
## Valores configuráveis do jogo, lidos de res://resources/config/balance.json.
## Para mudar um valor, edite o JSON: nenhum script precisa ser alterado.

const PATH := "res://resources/config/balance.json"
static var _data: Dictionary = {}


static func section(section_name: String) -> Dictionary:
	if _data.is_empty():
		_data = _read(PATH)
	var s = _data.get(section_name, {})
	if typeof(s) == TYPE_DICTIONARY:
		return s
	return {}


static func _read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		push_error("Configuração não encontrada: %s" % path)
		return {}
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(parsed) == TYPE_DICTIONARY:
		return parsed
	push_error("JSON inválido em %s" % path)
	return {}
