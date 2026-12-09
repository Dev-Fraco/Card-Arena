# Card Arena

Protótipo de jogo de arena para Android, feito na Godot 4.3.

## O que tem no protótipo
- Arena 3D cartoon com câmera fixa e um rio no meio
- 3 torres por lado (2 princesas e 1 torre do rei)
- Elixir por tempo (1 a cada 2,8 segundos, até 10)
- Tela inicial: escolha 6 de 8 personagens
- Personagens: removidos. Os novos serão cadastrados em `scripts/balance.gd`
- Poderes automáticos, cada um com tempo de recarga
- Raridade (Comum, Raro, Épico, Lendário) sobe conforme o dano por segundo na partida
- Oponente controlado pela IA
- Partida de 3 minutos; no tempo limite, vence quem tiver mais vida nas torres

## Regras principais
- **Voadores:** personagens com `flying` voam. Só podem ser atingidos por quem ataca o ar (torres, personagens com `anti_air` e outros voadores).
- **Raridade:** começa em Comum e só sobe, nunca cai. Ao subir, o dano aumenta.

## Como gerar o APK sem PC
1. Vá em **Actions** no GitHub.
2. Abra o workflow **Build Android APK** e clique em **Run workflow** (ou faça um push).
3. Quando terminar, baixe o artefato **CardArena-apk** e instale o `CardArena.apk` no celular Android.

Para instalar, é preciso permitir "instalar apps de fontes desconhecidas" no celular.

## Como abrir no PC (opcional)
Abra a pasta do projeto na Godot 4.3 e rode a cena principal (`scenes/main.tscn`).

## Estrutura
- `scripts/main.gd`: arena, pool de personagens, IA, elixir, interface e regras
- `scripts/unit.gd`: personagens, poderes, raridade e torres
- `.github/workflows/android.yml`: build do APK na nuvem
