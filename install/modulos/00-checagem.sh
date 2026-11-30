# Pré-checagem (§22.5 passo 1): erro aqui impede o instalar; no plano só mostra.
titulo "$(t "Checks" "Checagem")"
CHECAGEM_ERRO=0
falhou() { st_erro "$1"; CHECAGEM_ERRO=1; }
[[ $EUID -ne 0 ]] && st_ok "$(t "not root" "não é root")" || falhou "$(t "do not run as root" "não rode como root")"
# distro pela camada install/distro (§23): Arch e derivados; Fedora (F2, 2026-11-27)
if [[ "$DISTRO_SUPORTADA" == 1 ]] && command -v "$(pkg_gerenciador)" >/dev/null; then st_ok "$DISTRO_NOME ($(pkg_gerenciador))"
else falhou "$DISTRO_NOME: $(t "distribution not supported (Arch and derivatives, Fedora)" "distribuição sem suporte (só Arch e derivados e Fedora)")"; fi
for c in kreadconfig6 kwriteconfig6 qdbus6 systemctl python3; do command -v $c >/dev/null || pkg_comando_alt $c || falhou "$(t "missing" "falta") $c"; done
# versão pelo banco de pacotes: rodar o kwin_wayland --version dentro de uma sessão foi morto (saída 137) na VM e, com
# pipefail + set -e, derrubava o instalador (2026-11-22).
kv="$(pkg_versao kwin)"
if [[ -z "$kv" ]]; then falhou "$(t "KWin (Plasma 6) not found" "KWin (Plasma 6) não encontrado")"
elif [[ "$(printf '%s\n6.8\n' "$kv" | sort -V | head -1)" == 6.8 ]]; then st_ok "KWin $kv"
else falhou "KWin $kv: $(t "needs 6.8 or newer" "precisa do 6.8 ou mais novo")"; fi
[[ "${XDG_SESSION_TYPE:-}" == wayland ]] && st_ok "$(t "Wayland session" "sessão Wayland")" \
    || st_aviso "$(t "not inside a Wayland Plasma session: keys and KWin steps need one" "fora de uma sessão Plasma Wayland: atalhos e passos do KWin precisam dela")"
[[ "$PROJETO" == *" "* ]] && st_aviso "$(t "project path has a space" "o caminho do projeto tem espaço") ($PROJETO): $(t "use a path without spaces on new machines" "nas máquinas novas use um caminho sem espaço") (§22.9)" \
    || st_ok "$(t "project at" "projeto em") $PROJETO"
pkg_checagem   # o que é só da distro (Arch: helper do AUR)
ls /sys/class/power_supply/BAT* >/dev/null 2>&1 && st_ok "$(t "laptop (battery found)" "notebook (bateria encontrada)")" || st_ok "$(t "desktop (no battery)" "desktop (sem bateria)")"
mon="$(kscreen-doctor -j 2>/dev/null | python3 -I -c 'import json,sys; print(" ".join(o["name"] for o in json.load(sys.stdin)["outputs"] if o.get("enabled")))' 2>/dev/null || true)"
if [[ -n "$mon" ]]; then st_ok "$(t "monitors" "monitores"): $mon"; fi   # if: última linha (ver 70-nautilus)
