class_name Balance
extends RefCounted
## Atributos das torres e as regras de movimento.
## Os personagens foram removidos: os próximos serão cadastrados aqui, no mesmo formato.
## Ajuste os valores aqui, sem precisar mexer no resto do código.
##
## Unidades: distâncias em metros, velocidades em m/s, tempos em segundos.
##
## Campos principais de personagem:
##   name, power_name, power_desc  nomes exibidos na carta
##   kind                          "unit" (personagem) ou "tower" (torre)
##   cost                          custo de elixir
##   color                         cor do time (tingida de vermelho para o time 2)
##   hp            vida total
##   speed         velocidade de movimento (m/s)
##   range         distância de ataque (m)
##   damage        dano por ataque (ou por flecha / disparo)
##   tower_mult    multiplicador do dano contra torres (padrão 1.0 = mesmo dano)
##   cd            intervalo entre ataques (s)
##   windup        preparação antes do golpe (s)
##   attack        tipo de ataque: "single", "circle", "arc", "explosion",
##                 "arrow" (flecha física, torre lateral), "cannon" (canhão, torre central)
##   area          raio da área (para "circle", "explosion" e "cannon")
##   arc_deg       abertura do arco frontal (para "arc")
##   attack_move   fração da velocidade mantida enquanto ataca (0.5 = metade)
##   proj_speed    velocidade do projétil (0 = dano instantâneo)
##   aggro         distância em que o personagem percebe inimigos (torres: alcance)
##   radius        raio do corpo (colisão)
##   flying        voador (ignora obstáculos no chão)
##   anti_air      pode atingir voadores
##   power, power_cd, power_dur, power_value, power_radius, power_trigger  poder automático
##   spawn_count   quantos são invocados de uma vez (padrão 1)
##   spawn_spacing distância entre os invocados, lado a lado (m)
##   rarity        false: não sobe de raridade com o dano (padrão true)
##   model         arquivo 3D do personagem (FBX, OBJ ou GLB); sem ele, usa o marcador provisório
##   model_scale   escala do modelo
##   model_yaw     rotação do modelo em graus; use 180 se ele voar de costas
##   mouth         saída dos projéteis em metros: y acima da base e z à frente do personagem
##   hover         altura de voo do modelo (m)
##   flap_amp      amplitude do bater de asas em unidades do modelo (0 = sem animação)
##   flap_speed    velocidade do bater de asas (rad/s)
##   textures      texturas PBR do modelo (albedo, normal, roughness, metallic, ao); usa material PBR
##   proj_arc      altura do arco do projétil (0 = reto)
##   proj_style    aparência do projétil: "orb", "arrow", "cannonball" ou "fireball"
##   portrait_dist distância da câmera na foto da carta
##
## Campos de torre: king (torre central), e os mesmos de combate acima.

static func motion() -> Dictionary:
	return {
		"accel": 2.2,        # aceleração em m/s² (suave, sem disparar)
		"decel": 3.2,        # desaceleração e mudança de direção em m/s²
		"tower_lock": true,  # true: quem escolheu uma torre não troca de alvo até ela cair
		"knock_force": 3.2,      # força do empurrão de um impacto (m/s); diminui com a distância
		"knock_friction": 14.0,  # atrito que freia o empurrão (m/s²)
		"gravity": 18.0,         # gravidade de voadores que caem ao morrer (m/s²)
		"bounce": 0.35,          # parte da velocidade que volta no quique ao cair (0 a 1)
	}


static func defs() -> Dictionary:
	return {
		# ---------------------------------------------------------- Personagens
		# Esqueleto: ao jogar, invoca 10 lado a lado. Ataca torres e personagens terrestres.
		# Velocidade, alcance e percepção não estavam na especificação: ajuste à vontade.
		"esqueleto": {
			"name": "ESQUELETO", "power_name": "Horda",
			"power_desc": "Invoca 10 esqueletos lado a lado.",
			"kind": "unit", "cost": 2.5, "color": Color(0.9, 0.87, 0.78),
			"hp": 50, "speed": 1.6, "range": 0.9, "damage": 70, "cd": 0.6,
			"windup": 0.1, "attack": "single", "area": 0.0, "attack_move": 1.0,
			"proj_speed": 0.0, "aggro": 5.0, "radius": 0.35,
			"flying": false, "anti_air": false,
			"spawn_count": 10, "spawn_spacing": 0.8, "rarity": false,
		},

		# Canhão: fica parado, não persegue e não ataca unidades aéreas.
		# Vida, dano, alcance e velocidade de ataque não estavam na especificação (provisórios).
		"canhao": {
			"name": "CANHÃO", "power_name": "", "power_desc": "Fica parado e atira até o alvo morrer ou sair do alcance.",
			"kind": "unit", "cost": 3, "color": Color(0.4, 0.42, 0.45),
			"hp": 800, "speed": 0.0, "range": 7.0, "damage": 110, "tower_mult": 1.0,
			"cd": 1.2, "windup": 0.2, "attack": "single", "proj_speed": 14.0,
			"proj_style": "cannonball", "proj_arc": 0.6,
			"aggro": 7.0, "radius": 0.6, "flying": false, "anti_air": false, "rarity": false,
			"model": "res://assets/cannon/cannon.obj", "model_scale": 0.018, "model_yaw": 0.0,
			"mouth": Vector3(0.0, 0.65, 0.8),
			"textures": {
				"albedo": "res://assets/cannon/textures/Cannon_Albedo.png",
				"normal": "res://assets/cannon/textures/Cannon_Normal.png",
				"roughness": "res://assets/cannon/textures/Cannon_Roughness.png",
				"metallic": "res://assets/cannon/textures/Cannon_Metallic.png",
				"ao": "res://assets/cannon/textures/Cannon_AO.png",
			},
			"portrait_dist": 4.5,
		},

		# Dragão: voa, lança bolas de fogo a cada 0,6 s. Dano 80 em personagens e
		# 90 em torres (tower_mult 1.125). Custo e velocidade não estavam na especificação.
		"dragao": {
			"name": "DRAGÃO", "power_name": "Sopro de fogo",
			"power_desc": "Voa e lança bolas de fogo que explodem.",
			"kind": "unit", "cost": 5, "color": Color(0.35, 0.6, 0.3),
			"hp": 560, "speed": 2.2, "range": 6.0, "damage": 80, "tower_mult": 1.125,
			"cd": 0.6, "windup": 0.2, "attack": "explosion", "area": 1.0, "attack_move": 0.8,
			"proj_speed": 12.0, "proj_style": "fireball", "aggro": 8.0, "radius": 0.9,
			"flying": true, "anti_air": false, "rarity": false,
			"model": "res://assets/dragon/dragon.obj", "model_scale": 0.9, "model_yaw": 0.0,
			"mouth": Vector3(0.0, 1.5, 1.5), "hover": 2.2, "flap_amp": 0.35, "flap_speed": 9.0,
			"portrait_dist": 9.0,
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
