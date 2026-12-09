# Umbra

Mascote de desktop: uma saltadora crepuscular **original** (*Umbra minuta*) que vive sobre o monitor. Oito pernas com cinemática inversa individual, comportamento autónomo, teias, insetos e um ninho persistente.

Não é um clone de Desk Spider. A espécie, o modelo, as texturas, os sons, a interface e o código são originais. A referência pública serviu apenas para entender o tipo de experiência (aranha no desktop).

Renderer: **Godot 4.3+ 2D** (PNG ilustrados + IK limitado), Compatibility/OpenGL — pensado para Intel HD Graphics 4400, 6 GB de RAM e Linux Mint.

---

## O que realmente está implementado

- Janela sem bordas, transparente, always-on-top, clique-através (polígono em volta da aranha).
- Modo janela convencional se o overlay não estiver disponível ou se você desligar o overlay.
- Aranha **2D ilustrada em PNG** (Umbra): um corpo (cefalotórax + abdómen), oito pernas com fémur / tíbia / tarso, palpos. Não é malha 3D.
- Oito pernas independentes, IK de 2 ossos com limite de anca, sem esticar, marcha em tetrapé alternado, microajustes em idle, pernas moles ao arrastar.
- IA com estados: idle, exploração, observação do cursor, higiene, teia, caça, aproximação, salto, alimentação, fuga, susto, escalada, suspensão, muda, arrasto, sono.
- Teias progressivas (segurança, deslocamento, captura, canto, vertical) com deformação ao passar o cursor e rutura.
- Cinco insetos originais com voo próprio, captura com envoltório de seda (não desaparecem ao toque) e nutrição.
- Fome, energia, crescimento sem teto artificial, muda completa com exúvia colecionável.
- Ninho: calendário, personalidade derivada de estatísticas, enciclopédia, álbum, coleção de exúvias.
- Gravação local JSON com cópia de segurança. Sem conta, sem rede.
- Som discreto com mute e volume.
- FPS reduzido em idle / quando escondida. Qualidade baixa/média/alta.

## Controlos

| Ação | Como |
| --- | --- |
| Arrastar a aranha | Clique esquerdo sobre ela |
| Menu | Clique direito na aranha, ícone no canto, ou `Esc` |
| Ninho | `F9` ou menu |
| Mostrar / esconder | `F10` |
| Fotografar (só a aranha) | `F8` |
| Configurações | `F1` |
| Sair | menu → Fechar Umbra |

O cursor global é observado mesmo quando o foco está noutro programa. Movimento brusco perto dela provoca susto; movimento lento pode fazer com que observe ou persiga.

---

## Linux Mint

### 1. Instalar Godot 4.3 ou 4.4

Opção A — binário oficial:

1. https://godotengine.org/download/linux
2. Extraia `Godot_v4.3-stable_linux.x86_64`
3. Torne executável: `chmod +x Godot_v4.3-stable_linux.x86_64`

Opção B — Flatpak:

```bash
sudo apt install flatpak
flatpak install flathub org.godotengine.Godot
```

### 2. Abrir o projeto

Na pasta deste repositório:

```bash
chmod +x run.sh
./run.sh
```

Ou:

```bash
godot4 --path . --rendering-method gl_compatibility
```

Flatpak:

```bash
flatpak run org.godotengine.Godot --path "$(pwd)" --rendering-method gl_compatibility
```

### 3. Transparência no Cinnamon (X11)

O Linux Mint Cinnamon usa X11 por omissão. Precisa de um compositor (já vem ativo no Cinnamon).

- **X11 + Cinnamon:** melhor caminho. Transparência, always-on-top e clique-através costumam funcionar.
- **Wayland:** o Godot pode não obter overlay verdadeiro. Se aparecer uma caixa opaca, abra Configurações (`F1`) e **desligue** “Janela transparente sobre o desktop”.
- Teste real: a aranha deve flutuar sobre o fundo do desktop, sem retângulo preto. Cliques fora do corpo devem ir para as outras janelas.

Se o clique-através falhar, o modo janela continua jogável (janela normal com fundo escuro).

### 4. Dependências opcionais

- `xprop` — deteção de janela em tela cheia (esconder automaticamente). Pacote `x11-utils`.
- `imagemagick` (`import`) — só se ativar “Detecção local de mudanças visuais”. Amostra **8×8 pixels** junto da aranha, calcula luminância e **apaga o ficheiro de imediato**. Desligada por omissão.

---

## Windows

1. Instale [Godot 4.3](https://godotengine.org/download/windows).
2. Abra `project.godot` no editor, ou no PowerShell:

```powershell
godot --path . --rendering-method gl_compatibility
```

A transparência usa DWM. Always-on-top e clique-através via `DisplayServer` costumam funcionar no Windows 10/11. Se o compositor estiver desligado, use o modo janela.

Exportar: Projeto → Export → **Windows** (`export/Umbra.exe`). Precisa dos *export templates* da mesma versão do Godot.

---

## macOS

Não foi testado neste ambiente. Abra o projeto no Godot 4.3 e, se a transparência falhar, use o modo janela. Always-on-top em macOS é limitado.

---

## Exportar executável / AppImage

Não há AppImage pré-gerado aqui (o Godot e os templates de exportação não estavam neste ambiente).

No editor Godot:

1. Editor → Manage Export Templates → descarregue os templates da mesma versão.
2. Projeto → Export → **Linux** → Export Project → `export/Umbra.x86_64`.
3. Para AppImage, use [linuxdeploy](https://github.com/linuxdeploy/linuxdeploy) ou [Godot CI](https://github.com/godotengine/godot-build-scripts) sobre o binário exportado. O preset Linux já incorpora o `.pck` no executável (`embed_pck`).

---

## Dados gravados

Tudo local, pasta de utilizador do Godot:

| Sistema | Pasta |
| --- | --- |
| Linux | `~/.local/share/godot/app_userdata/Umbra/` |
| Windows | `%APPDATA%\Godot\app_userdata\Umbra\` |
| macOS | `~/Library/Application Support/Godot/app_userdata/Umbra/` |

Ficheiros: `save.json`, `save.bak.json`, `settings.json`, `photos/`.

Se `save.json` estiver corrompido, o jogo carrega `save.bak.json`.

---

## Desempenho (Intel HD 4400)

- Renderer Compatibility (sem Forward+, sem SDFGI, sem SSAO).
- Sombras 3D desligadas; sombra da aranha é um blob.
- FPS alvo 30 em movimento, ~12 parada, ~6 escondida.
- `OS.low_processor_usage_mode` ativo em idle.
- Qualidade **Baixo** reduz pelos e o teto de FPS.

Se o desktop engasgar, `F1` → qualidade Baixo, desligar sons, aumentar o intervalo dos insetos.

---

## Arquitetura

```
project.godot
scenes/desktop/desktop_window.tscn   cena principal (overlay)
scripts/core/        janela, save, áudio, desempenho, sentido de ecrã
scripts/spider/      malha, IK, marcha, IA, personalidade, muda
scripts/web/         fios de seda
scripts/insects/     visitantes
scripts/interface/   ninho, definições, menu
assets/              texturas, sons e shaders originais
data/                espécies e predefinições
```

Autoloads (ordem): `SaveManager` → `DesktopManager` → `AudioManager` → `PerformanceManager` → `GameManager`.

Documentação extra:

- `docs/LIMITATIONS.md` — o que o SO realmente permite
- `docs/TEST_REPORT.md` — testes feitos e não feitos

---

## Espécie

**Umbra minuta**, saltadora crepuscular fictícia. Corpo compacto, olhos anteriores grandes, anéis claros nas pernas, faixa bronze no dorso. Constrói um recuo de seda num canto (hábito misto, não é uma teia orbe de aranha-de-jardim). Não reproduz o visual de nenhum jogo comercial.
