class_name Balance
extends RefCounted
## Atributos, combate e poderes de cada personagem e torre.
## Ajuste os valores aqui, sem precisar mexer no resto do código.
##
## Unidades: distâncias em metros, velocidades em m/s, tempos em segundos.
##
## Campos principais:
##   hp            vida total
##   speed         velocidade de movimento (m/s)
##   range         distância de ataque (m)
##   damage        dano por ataque (ou por flecha / disparo)
##   cd            intervalo entre ataques (s)
##   windup        preparação antes do golpe (s); arqueiro puxa a corda nesse tempo
##   attack        tipo de ataque: "single" (alvo), "circle" (ao redor do próprio),
##                 "arc" (arco frontal), "explosion" (área no alvo),
##                 "arrow" (flecha física, torre lateral), "cannon" (canhão, torre central)
##   area          raio da área (para "circle", "explosion" e "cannon")
##   arc_deg       abertura do arco frontal (para "arc")
##   attack_move   fração da velocidade mantida enquanto ataca (0.5 = metade)
##   proj_speed    velocidade do projétil (0 = dano instantâneo)
##   aggro         distância em que o personagem percebe inimigos (torres: alcance)
##   radius        raio do corpo (colisão)
##   flying        voador (ignora obstáculos no chão e não colide com personagens terrestres)
##   anti_air      pode atingir voadores
##
## Campos de poder (automático):
##   power, power_cd, power_dur, power_value, power_radius, power_trigger
##
## Campos de torre:
##   tower_mult    multiplicador do dano contra torres (padrão 1.0 = mesmo dano)
##   king          torre central (canhão)
##   hp, range, damage, cd, attack, area, proj_speed, windup
##
## Movimento global (aceleração e comportamento dos alvos): ver motion().

static func motion() -> Dictionary:
	return {
		"accel": 2.2,        # aceleração em m/s² (suave, sem disparar)
		"decel": 3.2,        # desaceleração e mudança de direção em m/s²
		"tower_lock": true,  # true: quem escolheu uma torre não troca de alvo até ela cair
	}


static func defs() -> Dictionary:
	return {
		# ---------------------------------------------------------- Personagens
		"brutus": {
			"name": "BRUTUS", "power_name": "Escudo de aço",
			"power_desc": "Bloqueia parte do dano por alguns segundos.",
			"kind": "unit", "cost": 3, "color": Color(0.55, 0.55, 0.62),
			"hp": 3000, "speed": 1.9, "range": 1.8, "damage": 300, "cd": 1.5,
			"attack": "circle", "area": 1.8, "attack_move": 0.5,
			"proj_speed": 0.0, "aggro": 7.0, "radius": 0.6,
			"flying": false, "anti_air": false,
			"power": "escudo", "power_cd": 10.0, "power_dur": 3.0, "power_value": 0.5,
		},
		"ninja": {
			"name": "NINJA", "power_name": "Desaparecimento",
			"power_desc": "Fica invisível por um curto período.",
			"kind": "unit", "cost": 3, "color": Color(0.18, 0.18, 0.24),
			"hp": 1500, "speed": 3.4, "range": 1.5, "damage": 220, "cd": 0.8,
			"attack": "single", "area": 0.0, "attack_move": 0.7,
			"proj_speed": 0.0, "aggro": 7.0, "radius": 0.4,
			"flying": false, "anti_air": false,
			"power": "invisivel", "power_cd": 12.0, "power_dur": 2.5, "power_value": 0.35,
		},
		"volt": {
			"name": "VOLT", "power_name": "Pulso elétrico",
			"power_desc": "Desativa temporariamente equipamentos inimigos e atinge inimigos próximos.",
			"kind": "unit", "cost": 3, "color": Color(1.0, 0.85, 0.2),
			"hp": 1800, "speed": 2.4, "range": 5.0, "damage": 180, "cd": 1.2,
			"attack": "explosion", "area": 1.8, "attack_move": 0.5,
			"proj_speed": 14.0, "aggro": 7.0, "radius": 0.5,
			"flying": false, "anti_air": false,
			"power": "pulso", "power_cd": 8.0, "power_dur": 3.0, "power_value": 3.5, "power_radius": 3.5,
		},
		"valk": {
			"name": "VALK", "power_name": "Fúria",
			"power_desc": "Aumenta temporariamente a velocidade de movimento.",
			"kind": "unit", "cost": 2, "color": Color(0.9, 0.3, 0.6),
			"hp": 2500, "speed": 2.6, "range": 2.0, "damage": 260, "cd": 1.0,
			"attack": "arc", "arc_deg": 120.0, "area": 0.0, "attack_move": 0.6,
			"proj_speed": 0.0, "aggro": 7.0, "radius": 0.45,
			"flying": false, "anti_air": false,
			"power": "furia", "power_cd": 0.0, "power_dur": 3.0, "power_value": 1.6,
		},
		"medic": {
			"name": "MEDIC", "power_name": "Cura",
			"power_desc": "Recupera parte da vida e cura aliados próximos.",
			"kind": "unit", "cost": 3, "color": Color(0.95, 0.95, 0.95),
			"hp": 1700, "speed": 2.5, "range": 4.0, "damage": 100, "cd": 1.3,
			"attack": "single", "area": 0.0, "attack_move": 0.5,
			"proj_speed": 16.0, "aggro": 7.0, "radius": 0.45,
			"flying": false, "anti_air": false,
			"power": "cura", "power_cd": 8.0, "power_dur": 0.0, "power_value": 0.35,
			"power_radius": 2.5, "power_trigger": 0.5,
		},
		"hunter": {
			"name": "HUNTER", "power_name": "Rastreador",
			"power_desc": "Revela inimigos próximos temporariamente.",
			"kind": "unit", "cost": 4, "color": Color(0.45, 0.32, 0.15),
			"hp": 1900, "speed": 2.8, "range": 7.0, "damage": 240, "cd": 1.4,
			"attack": "single", "area": 0.0, "attack_move": 0.6,
			"proj_speed": 25.0, "aggro": 8.0, "radius": 0.45,
			"flying": false, "anti_air": true,
			"power": "rastreador", "power_cd": 8.0, "power_dur": 3.0, "power_value": 1.2,
			"power_radius": 6.0,
		},
		"fenix": {
			"name": "FÊNIX", "power_name": "Renascer",
			"power_desc": "Voa e renasce uma vez quando morre, com 35% da vida.",
			"kind": "unit", "cost": 5, "color": Color(1.0, 0.45, 0.1),
			"hp": 2000, "speed": 2.8, "range": 4.5, "damage": 220, "cd": 1.2,
			"attack": "explosion", "area": 1.5, "attack_move": 0.6,
			"proj_speed": 12.0, "aggro": 7.0, "radius": 0.6,
			"flying": true, "anti_air": false,
			"power": "renascer", "power_cd": 0.0, "power_dur": 0.0, "power_value": 0.35,
		},
		"jet": {
			"name": "JET", "power_name": "Disparada aérea",
			"power_desc": "Voa com propulsores e avança rapidamente em uma direção.",
			"kind": "unit", "cost": 4, "color": Color(0.3, 0.8, 1.0),
			"hp": 1600, "speed": 3.6, "range": 5.0, "damage": 170, "cd": 0.9,
			"attack": "single", "area": 0.0, "attack_move": 0.7,
			"proj_speed": 20.0, "aggro": 7.0, "radius": 0.5,
			"flying": true, "anti_air": false,
			"power": "disparada", "power_cd": 6.0, "power_dur": 0.4, "power_value": 2.5,
		},

		# ---------------------------------------------------------- Torres
		# Torres laterais: um arqueiro cada. Torre central: um canhão.
		"torre": {
			"name": "Torre", "kind": "tower", "color": Color(0.92, 0.92, 0.97),
			"hp": 5000, "speed": 0.0, "range": 9.0, "damage": 120, "cd": 1.3,
			"windup": 0.5, "attack": "arrow", "area": 0.0, "attack_move": 0.0,
			"proj_speed": 22.0, "aggro": 9.0, "radius": 0.9,
			"flying": false, "anti_air": true,
		},
		"rei": {
			"name": "Torre do Rei", "kind": "tower", "king": true, "color": Color(0.95, 0.8, 0.3),
			"hp": 7000, "speed": 0.0, "range": 11.0, "damage": 350, "cd": 2.5,
			"windup": 0.6, "attack": "cannon", "area": 2.0, "attack_move": 0.0,
			"proj_speed": 14.0, "aggro": 11.0, "radius": 1.2,
			"flying": false, "anti_air": true,
		},
	}
