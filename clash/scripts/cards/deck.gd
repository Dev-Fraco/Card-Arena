class_name Deck
extends RefCounted
## Baralho de batalha: a mão (quatro cartas), a fila de rotação e a próxima carta.
## Ao usar uma carta, ela vai para o fim da fila e a primeira da fila entra no lugar dela.

var hand: Array[String] = []
var queue: Array[String] = []


func _init(cards: Array[String] = [], hand_size: int = 4) -> void:
	for i in range(cards.size()):
		if i < hand_size:
			hand.append(cards[i])
		else:
			queue.append(cards[i])


func next_card() -> String:
	if queue.is_empty():
		return ""
	return queue[0]


func can_play(card_id: String) -> bool:
	return hand.has(card_id)


func play(card_id: String) -> bool:
	var idx := hand.find(card_id)
	if idx == -1:
		return false
	queue.append(card_id)
	hand[idx] = queue.pop_front()
	return true


# Valida um baralho antes da batalha. Devolve uma mensagem de erro, ou "" se estiver certo.
static func validate(cards: Array[String], owned: Array[String], size: int) -> String:
	if cards.size() != size:
		return "O baralho precisa ter %d cartas." % size
	var seen := {}
	for c in cards:
		if seen.has(c):
			return "Carta repetida no baralho: %s" % c
		if not CardDB.has_card(c):
			return "Carta desconhecida: %s" % c
		if not owned.has(c):
			return "Carta não desbloqueada: %s" % c
		seen[c] = true
	return ""
