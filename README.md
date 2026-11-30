# LowPan Shells

<p align="center"><img src="shell/assets/images/lowpan/mascote.png" alt="Panny, a mascote do LowPan" width="240"></p>
<p align="center"><sub>Panny, a mascote do LowPan</sub></p>

*[English](README.en.md)*

Um ambiente de trabalho completo, o **LowPan**, que roda **sobre o KDE Plasma 6** (KWin, Wayland). O Plasma continua
instalado e intacto como segundo ambiente: você escolhe qual usar na tela de login, ou troca entre os dois sem sair
da sessão.

**Based on iNiR by snowarch (https://github.com/snowarch/inir)** — o LowPan Shells é uma versão modificada do iNiR;
não é o iNiR nem o iRiS.

> **Prévia.** O LowPan Shells foi validado no **Arch Linux** (Plasma 6.8, KWin 6.8.3, Wayland), numa máquina virtual
> limpa e em dois computadores reais, e no **Fedora 45 KDE Plasma Desktop** (experimental: validado numa máquina
> virtual limpa, do instalar ao desinstalar). Outras distribuições não são suportadas ainda: o instalador para logo na
> checagem.

## Capturas

<p align="center"><img src="docs/capturas/00-abas.webp" alt="Apps em abas: várias janelas numa coluna só, com a barra de abas do LowPan"><br><sub>Apps em abas: várias janelas numa coluna só, com a barra de abas do LowPan</sub></p>

<p align="center"><img src="docs/capturas/aderir-aba-pilha.webp" alt="Aderir à pilha e aderir à aba: arraste uma janela sobre a outra e escolha empilhar na coluna ou juntar em abas"><br><sub>Aderir à pilha e aderir à aba: arraste uma janela sobre a outra e escolha empilhar na coluna ou juntar em abas · <a href="docs/capturas/aderir-aba-pilha.mp4">ver o vídeo em qualidade cheia (MP4)</a></sub></p>

<table>
<tr><td align="center" width="50%"><img src="docs/capturas/01-area-de-trabalho.webp" alt="Área de trabalho com a ilha e a dock"><br><sub>Área de trabalho com a ilha e a dock</sub></td><td align="center" width="50%"><img src="docs/capturas/02-tiling.webp" alt="LowPan Tiling: janelas em colunas"><br><sub>LowPan Tiling: janelas em colunas</sub></td></tr>
<tr><td align="center" width="50%"><img src="docs/capturas/03-lancador.webp" alt="Lançador"><br><sub>Lançador</sub></td><td align="center" width="50%"><img src="docs/capturas/04-central-de-controle.webp" alt="Central de controle"><br><sub>Central de controle</sub></td></tr>
<tr><td align="center" width="50%"><img src="docs/capturas/05-configuracoes.webp" alt="Configurações"><br><sub>Configurações</sub></td><td align="center" width="50%"><img src="docs/capturas/06-sobre.webp" alt="Sobre"><br><sub>Sobre</sub></td></tr>
<tr><td align="center" width="50%"><img src="docs/capturas/07-bloqueio.webp" alt="Tela de bloqueio"><br><sub>Tela de bloqueio</sub></td><td align="center" width="50%"><img src="docs/capturas/08-papeis-animados.webp" alt="Papéis de parede animados"><br><sub>Papéis de parede animados</sub></td></tr>
</table>

## O que vem

- **O shell** (Quickshell): barra superior em ilha, dock, central de controle, notificações, lançador,
  papéis de parede com cores automáticas, Configurações próprias. Derivado do [iNiR](https://github.com/snowarch/inir).
- **LowPan Tiling**: janelas em colunas no estilo do [Niri](https://github.com/YaLTeR/niri), dentro do KWin — fork do
  Krohnkite. Liga e desliga por ambiente.
- **Apps em abas e pilhas**: arraste uma janela sobre outra e escolha **Aderir à aba** (alterna por uma barra de abas,
  como num navegador) ou **Aderir à pilha** (as duas dividem a coluna, uma em cima da outra).
- **Dois ambientes isolados**: o LowPan e o Plasma guardam cada um o seu tema, o seu tiling e os seus cantos de janela.
  O que você muda num não vaza para o outro.
- **Tela de login do LowPan** (greetd), opcional. O gerenciador de login atual volta se você desinstalar.
- **Tela de bloqueio** no mesmo visual da tela de login, nos dois ambientes.
- **Efeitos de janela**: TV ao abrir/fechar, Achatar2 ao minimizar (indo até o ícone na dock), cantos arredondados.
  A Lâmpada Mágica é opcional.
- **Nautilus com tema próprio** no LowPan (o Dolphin continua no Plasma) e captura de tela do LowPan (recorte, ler texto,
  gravar), ou o Spectacle, à sua escolha.

## Requisitos

- **Arch Linux** (ou derivado com `pacman`), com `base-devel`, ou **Fedora KDE Plasma Desktop** na versão estável atual
  (Fedora 45; experimental, veja [No Fedora](#no-fedora))
- KDE Plasma 6 com **KWin 6.8 ou mais novo**, numa **sessão Wayland**
- `sudo` e `git` (o efeito de cantos arredondados é compilado na instalação)
- O projeto numa pasta **sem espaço** no caminho

Não precisa de helper do AUR.

## Instalar

```sh
git clone https://github.com/LowPam/lowpan-shells.git ~/Aplications/lowpan-shells
cd ~/Aplications/lowpan-shells
./install.sh plano       # mostra o que vai fazer, sem mexer em nada
./install.sh instalar    # faz as perguntas, mostra o plano, pede OK e aplica
```

Rode **de dentro de uma sessão Plasma Wayland**. O instalador pergunta:

- ferramenta de captura: a do LowPan ou o Spectacle;
- se liga o LowPan Tiling;
- tela de login: a do LowPan (greetd) ou manter a atual (só entram as sessões LowPan e Plasma no menu dela);
- se compila a Lâmpada Mágica (opcional);
- ligar o LowPan só nesta sessão (recomendado na primeira vez) ou em todo login.

No fim ele pede para sair da sessão ou reiniciar. Na tela de login, escolha a sessão **LowPan**.

Tudo o que o instalador muda fica num manifesto, com backup do que existia antes. Os seus ajustes do Plasma não são
sobrescritos: o tema do Plasma é guardado como um perfil separado antes de o LowPan mexer em qualquer coisa.

## Comandos

| Comando | O que faz |
|---|---|
| `./install.sh plano` | mostra o que seria feito; não muda nada |
| `./install.sh instalar` | instala (ou completa o que falta) |
| `./install.sh verificar` | confere a instalação e a saúde (shell, efeitos, fontes); só lê |
| `./install.sh atualizar` | `git pull` e instala só o que mudou |
| `./install.sh desinstalar` | desfaz tudo pelo manifesto e remove os pacotes que o instalador trouxe |
| `lowpan-shells-switch try` / `on` / `off` | usar o LowPan agora / em todo login / voltar ao Plasma |

**Desinstalar** precisa ser feito numa sessão **Plasma** (dentro do LowPan ele se recusa, porque tiraria o shell que
está desenhando a tela). No fim ele pede para reiniciar.

## Se algo der errado

- **Meta+Ctrl+Alt+P** volta ao Plasma na hora (o mesmo que `lowpan-shells-switch off`).
- Na tela de login, escolha a sessão **Plasma**: ela é o Plasma de sempre.
- `./install.sh desinstalar` (na sessão Plasma) deixa a máquina como estava.

## No Fedora

O mesmo instalador e os mesmos comandos. O que muda é de onde vêm os pacotes. Tudo entra no manifesto e sai no
`./install.sh desinstalar`:

- **COPR:** o Quickshell (`errornointernet/quickshell`; o do repositório oficial é velho demais), o gpu-screen-recorder
  (`brycensranch/gpu-screen-recorder-git`) e o starship (`atim/starship`). O instalador liga só os que faltam.
- **RPM Fusion (free)**, para os codecs: o `ffmpeg-free` do Fedora é trocado pelo `ffmpeg` completo
  (`dnf swap … --allowerasing`). Sem isso, papel de parede em vídeo, mpv e yt-dlp falham em H.264/HEVC. Se o RPM Fusion
  já estiver ligado, ele só usa.
- **Binários** que o Fedora não empacota (matugen, deno) vão para `/usr/local/bin`, baixados das releases oficiais com
  o sha256 conferido. As fontes que faltam (Nerd Fonts, Material Symbols) vêm no próprio projeto.
- **Efeitos de janela** com patch do LowPan (cantos arredondados, Lâmpada Mágica) viram RPMs locais, compilados na
  instalação com `rpmbuild`; um serviço do instalador os recompila quando o `dnf upgrade` atualiza o KWin.
- **Tela de login:** a do LowPan (greetd) substitui o Plasma Login Manager, com a política do SELinux para o greetd.
  Se você mantiver a atual, o Plasma Login Manager continua.
- **Desinstalar** troca de volta para o `ffmpeg-free`, tira os COPR e o RPM Fusion que o instalador ligou e remove os
  binários.

Fora do escopo: Fedora Kinoite e as outras edições atômicas (rpm-ostree), e Fedora com GNOME com o Plasma por cima.
Se o `git` não estiver instalado: `sudo dnf install git`.

## Se você usa o Krohnkite

O LowPan Tiling é um fork do Krohnkite, e os dois não podem rodar na mesma sessão. O instalador guarda os seus
ajustes e atalhos do Krohnkite e, **no Plasma**, o LowPan Tiling passa a funcionar com eles (os mesmos layouts e as
mesmas teclas). O Krohnkite fica instalado, porém desligado, e volta ligado quando você desinstala o LowPan Shells.

## Créditos

Based on iNiR by snowarch (https://github.com/snowarch/inir). O shell é uma versão modificada do
[iNiR](https://github.com/snowarch/inir), que por sua vez veio do illogical-impulse (end-4); os termos do iNiR estão
em `shell/NOTICE` (os nomes "iNiR" e "iRiS", os logos e o mascote não são licenciados para derivados — por isso o
ambiente aqui se chama LowPan). O tiling é um fork do
[Krohnkite](https://github.com/anametologin/krohnkite). A lista completa, com as licenças, está em
[CREDITS.md](CREDITS.md).

## Licença

[GPL-3.0](LICENSE).
