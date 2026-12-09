# Card Arena

Protótipo de jogo de arena para Android, feito na Godot 4.3.

## O que tem no protótipo
- Arena 3D cartoon com câmera fixa
- 3 torres por lado (2 princesas e 1 torre do rei)
- Elixir por tempo (1 a cada 2,8 segundos, até 10)
- Deck de 6 cartas: Guerreiro, Arqueira, Gigante, Bola de Fogo, Canhão e Fábrica de Goblins
- Oponente controlado pela IA
- Partida de 3 minutos (no tempo limite, vence quem tiver mais vida nas torres)

## Como gerar o APK sem PC
1. Vá em **Actions** no GitHub.
2. Abra o workflow **Build Android APK** e clique em **Run workflow** (ou faça um push).
3. Quando terminar, baixe o artefato **CardArena-apk** e instale o `CardArena.apk` no celular Android.

Para instalar, é preciso permitir "instalar apps de fontes desconhecidas" no celular.

## Como abrir no PC (opcional)
Abra a pasta do projeto na Godot 4.3 e rode a cena principal (`scenes/main.tscn`).

## Estrutura
- `scripts/main.gd`: arena, IA, elixir, deck, interface e regras
- `scripts/unit.gd`: tropas, construções e torres
- `.github/workflows/android.yml`: build do APK na nuvem
