# Limitações reais de integração com o desktop

Umbra **não finge** compatibilidade. O que o Godot 4 consegue no `DisplayServer` varia com o SO e o compositor. O ninho mostra o relatório da sessão (`display_server`, transparência, always-on-top, Wayland).

## Overlay transparente

| Plataforma | Esperado | Notas |
| --- | --- | --- |
| Linux Mint Cinnamon / X11 | Funciona na maior parte das instalações com compositor | Sem compositor, o fundo pode ficar preto |
| Linux Wayland | Incerto | Muitos compositors recusam transparência + always-on-top + click-through ao mesmo tempo. Use modo janela |
| Windows 10/11 + DWM | Costuma funcionar | |
| macOS | Não testado | Preferir modo janela se o overlay falhar |

Se a aranha aparecer dentro de um retângulo opaco, isso **não é overlay**. Abra `F1` e desligue “Janela transparente sobre o desktop”.

## Clique-através

Implementado com `DisplayServer.window_set_mouse_passthrough(polygon)` em volta da aranha (e fios próximos do cursor). Fora do polígono, o clique deve ir para a janela de baixo.

Limitações:

- Wayland pode ignorar o polígono.
- Alguns WMs no X11 ignoram passthrough em janelas always-on-top.
- Não há bandeja nativa do sistema no Godot 4.3. O “ícone” é um quadrado no canto da overlay, não um status notifier (`libappindicator`). Godot 4.4+ tem `StatusIndicator`; este projeto visa 4.3.

## Cursor global

`DisplayServer.mouse_get_position()` é usado em todos os frames. Funciona no X11 e no Windows. No Wayland a posição global pode ficar limitada à janela.

## Outras janelas / tela cheia

O Godot **não** lista janelas de outros processos. Não há API portátil de “uma janela apareceu ao lado”.

O que existe:

- Cursor (distância e velocidade).
- No **X11**, se `xprop` estiver instalado: lê `_NET_ACTIVE_WINDOW` e `_NET_WM_STATE_FULLSCREEN` e pode esconder a aranha. Sem capturar pixels.
- Amostra visual **opcional**, 8×8, via ImageMagick `import`, desligada por omissão, apagada de imediato. Não envia nada pela rede. Não grava o ecrã inteiro.

O que **não** existe:

- Reação fiável a “uma janela surgiu perto” no Windows/macOS/Wayland.
- Deteção de jogos em tela cheia exclusiva (DirectX/Vulkan) no Windows.
- Multi-GPU / sandboxes que bloqueiam `import`.

## Vários monitores

A janela overlay tenta cobrir o retângulo virtual de todos os ecrãs (`screen_get_position` + `screen_get_size`). Arranjos com origens negativas (monitor à esquerda) são suportados no cálculo do rect. Painéis com escalas diferentes (125% + 100%) podem desalinhá-la — limite do Godot, não de um bug escondido.

## Física do “vidro”

A superfície de marcha é o plano do monitor (coordenadas da janela). A aranha não caminha sobre o chrome de outras aplicações porque isso exigiria acessibilidade / hit-testing de janelas alheias, o que não é feito.

## Fotografias

Recorte do *viewport do jogo* (aranha, teias, insetos) com fundo transparente. **Não** é uma captura do desktop. Não contém o que você tem aberto noutros programas.

## Rede

Nenhuma. Sem telemetria, sem conta, sem CDN em runtime.
