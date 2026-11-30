# Fontes que a distro não empacota

Só para distros sem pacote destas fontes (Fedora: as Nerd Fonts e a Material Symbols não estão nos repositórios). O
instalador liga esta pasta em `~/.local/share/fonts/lowpan-shells-distro` quando o mapa da distro diz `projeto`
(`install/distro/fedora.map`); no Arch elas vêm dos pacotes (`ttf-material-symbols-variable`, `ttf-jetbrains-mono-nerd`,
`ttf-meslo-nerd`) e esta pasta não é usada. PLANEJAMENTO §23 (F2, 2026-11-27).

Só os estilos que o LowPan usa (os pacotes do Arch têm 233 MB e 203 MB):

| Pasta | Fonte | Uso | Licença | Origem |
|---|---|---|---|---|
| `MaterialSymbolsRounded` | Material Symbols Rounded (variável) | ícones do shell | Apache 2.0 (`LICENSE`) | ttf-material-symbols-variable 2.874 |
| `JetBrainsMonoNerd` | JetBrainsMono Nerd Font: Regular, Italic, Medium, SemiBold, Bold, BoldItalic | textos mono do shell | SIL OFL 1.1 (`OFL.txt`) | ttf-jetbrains-mono-nerd 3.5.1 |
| `MesloLGSNerd` | MesloLGS Nerd Font: Regular, Italic, Bold, BoldItalic | kitty (`kitty.conf` do perfil) | Apache 2.0 (`LICENSE.txt`) | ttf-meslo-nerd 3.5.1 |

A `MaterialSymbolsRounded` também vai na tela de login (`greeter/fonts-icones` é um link para ela): o usuário do
greetd não enxerga as fontes da conta da pessoa. Arquivo renomeado sem os colchetes do nome original
(`MaterialSymbolsRounded[FILL,GRAD,opsz,wght].ttf`).
