# Relatório de testes

Ambiente de desenvolvimento deste repositório: Linux em contentor, **sem binário Godot**, **sem `DISPLAY`**. Por isso os testes de transparência, always-on-top, clique-através e multi-monitor **não foram executados de verdade** aqui. Afirmar o contrário seria fingir compatibilidade.

O que foi feito: implementação completa dos sistemas, revisão estática dos scripts, geração dos assets, e uma lista honesta do que você deve validar ao abrir o projeto no Godot 4.3 no Linux Mint.

## Checklist pedido no enunciado

| # | Requisito | Estado neste código | Teste de runtime neste ambiente |
| --- | --- | --- | --- |
| 1 | Janela transparente | Flags Godot + `transparent_bg`; fallback para janela opaca | **Não executado** |
| 2 | Aranha sobre outras janelas | `WINDOW_FLAG_ALWAYS_ON_TOP` | **Não executado** |
| 3 | Cursor global | `DisplayServer.mouse_get_position` + unproject | **Não executado** |
| 4 | Caminhada autónoma | IA `EXPLORE`/`WALK` + steering | Revisão de código |
| 5 | Oito pernas independentes | 8× IK 2 ossos, marcha tetrapé | Revisão de código |
| 6 | Construir teia | `WebManager.build_step` em estado `BUILD_WEB` | Revisão de código |
| 7 | Insetos aparecem | Primeiro spawn ~12–25 s; depois 10–20 min | Revisão de código |
| 8 | Caçar e comer | Stalk → pounce → wrap → eat → nutrição | Revisão de código |
| 9 | Troca de exoesqueleto | Máquina de fases + exúvia + coleção | Revisão de código |
| 10 | Progresso após fechar | JSON + backup + load no arranque | Revisão de código |
| 11 | Menu funciona | Popup, F9/F1/F10, ninho, definições | Revisão de código |
| 12 | Sem recursos excessivos | FPS idle, low processor mode, Compatibility | **Não medido** |
| 13 | Modo janela alternativo | `DesktopManager.set_overlay(false)` | Revisão de código |

## Como testar no Linux Mint (obrigatório no seu PC)

1. Cinnamon em sessão **X11** (não Wayland).
2. `./run.sh`.
3. Confirme: sem barra de título, sem retângulo preto, aranha visível sobre o fundo.
4. Clique no desktop ao lado dela — o clique deve chegar ao Cinnamon, não à Umbra.
5. Clique na aranha e arraste. Pernas devem perder o apoio.
6. Espere ~20 s pelo primeiro inseto (depois o intervalo passa a 10–20 min, configurável).
7. `F9` abre o ninho. Feche o jogo, abra de novo, confirme nome/nível/posição.
8. `F1` → desligar overlay → deve aparecer uma janela normal com fundo escuro.
9. Abra um vídeo em tela cheia (X11). Se `xprop` existir e a opção estiver ligada, a aranha esconde-se.

## Funcionalidades com limitações conscientes

- **Bandeja do sistema nativa:** não. Widget no canto da overlay.
- **Reação a janelas alheias:** só X11 fullscreen via `xprop`, mais o cursor. Sem screenshot contínuo.
- **Wayland overlay:** não garantido.
- **AppImage:** não gerado neste ambiente (faltou Godot + templates).
- **macOS:** código presente, sem corrida de teste.
- **Fotorealismo:** malha procedural + texturas PBR geradas + shader de quitina. Não é um scan 3D de uma aranha real; é o máximo original possível sem modelos de terceiros.
- **IK:** 2 ossos por perna (fémur + tíbia/tarso), joelho para fora do corpo, anca limitada, sem esticar. Marcha tetrapé, não mocap.

## Revisão estática feita

- Autoloads ordenados para o save existir antes do jogo.
- Sinal `built` da malha já não é `await`ed depois de emitido (isso penduraria o arranque).
- `mouse_world` duplicado removido.
- Datas ISO do save corrigidas.
- Comprimentos de IK acompanham a escala da muda.
- Pontos de teia clampados por valor de retorno (Vector3 em GDScript não é referência).
