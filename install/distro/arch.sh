# LowPan Shells — Arch e derivados (pacman; AUR por yay/paru; receitas em PKGBUILD). Carregado por comum.sh.
# Código que estava espalhado no install/lib.sh, nos módulos e em system/ até 2026-11-27 (F1 do §23), sem mudança de
# comportamento.
# shellcheck shell=bash

pkg_gerenciador() { echo pacman; }
pkg_tem() { pacman -Q "$1" >/dev/null 2>&1; }
pkg_versao() {
    local v; v="$(pacman -Q "$1" 2>/dev/null | awk '{print $2}' || true)"
    v="${v%%-*}"; printf '%s\n' "${v#*:}"
}
pkg_faltam() { pacman -T "$@" 2>/dev/null | tr '\n' ' ' || true; }
pkg_simular() { pacman -S --needed --print --print-format '%n' "$@" 2>&1 | tr '\n' ' '; }
pkg_cmd_instalar() { echo "sudo pacman -S --needed --noconfirm $*"; }
pkg_cmd_banco() { echo "sudo pacman -Syy --noconfirm >/dev/null"; }
# AUR: sem perguntas (a saída vai para o registro); o yay também não mostra diffs nem pergunta da limpeza.
# pkg_cmd_extra --rebuild P… = recompilar o que já está instalado (lowpan-efeitos-kwin): sem --needed, que pularia.
pkg_cmd_extra() {
    local cmd; cmd="$(command -v yay || command -v paru || true)"
    [[ -n "$cmd" ]] || return 0
    if [[ "${1:-}" == --rebuild ]]; then shift; echo "'$cmd' -S --rebuild --noconfirm $*"; return; fi
    local extra="--noconfirm"; [[ "$cmd" == */yay ]] && extra+=" --answerdiff None --answerclean None --answeredit None"
    echo "'$cmd' -S --needed $extra $*"
}
pkg_cmd_remover() { echo "sudo pacman -Rns --noconfirm $*"; }
pkg_cmd_reinstalar() { echo "pacman -S --noconfirm $*"; }
# makepkg -si instala junto o pacote de depuração dos compilados (kwin-effect-rounded-corners-git-debug)
pkg_companheiros() { echo "$1-debug"; }
pkg_dono_de() { pacman -Qqo "$1" 2>/dev/null || true; }
pkg_arquivos() { pacman -Qlq "$@" 2>/dev/null || true; }
pkg_quem_precisa() { LC_ALL=C pacman -Qi "$1" 2>/dev/null | sed -n 's/^Required By *: *//p' | head -1; }
pkg_de_fora() { pacman -Qmq 2>/dev/null || true; }
pkg_esperar() {   # o .path do lowpan-efeitos-kwin dispara no meio da atualização
    local n=0
    while [ -e /var/lib/pacman/db.lck ] && [ $n -lt 600 ]; do sleep 2; n=$((n + 2)); done
    sleep 3
}
pkg_plugins_qt() { echo /usr/lib/qt6/plugins; }

# pkg_compilar DIR [--reinstalar] — makepkg -si de um PKGBUILD do projeto (extras/…), numa pasta temporária fora do caminho com
# espaço (o -ffile-prefix-map quebra com espaço no caminho do projeto). O makepkg pede a senha com "sudo -k" (ignora a
# autorização já dada: na VM o pedido ficou escondido sob a linha que gira e expirou, 2026-11-22); com
# PACMAN_AUTH=(sudo) numa configuração temporária ele usa a autorização do começo do instalar (sudo_preparar).
# --reinstalar (lowpan-efeitos-kwin recompilar): sem --needed — a versão é a mesma que está instalada e o pacman pularia.
pkg_compilar() {
    local dir="$1" tmp rc=0 needed=--needed; tmp="$(mktemp -d)"
    [[ "${2:-}" == --reinstalar ]] && needed=""
    cp "$dir"/PKGBUILD "$tmp"/; cp "$dir"/*.patch "$dir"/*.install "$tmp"/ 2>/dev/null || true
    printf 'source /etc/makepkg.conf\nPACMAN_AUTH=(sudo)\n' > "$tmp/makepkg.conf"
    ( cd "$tmp" && BUILDDIR="$tmp/build" SRCDEST="$tmp/src" PKGDEST="$tmp" \
        makepkg --config "$tmp/makepkg.conf" -si --noconfirm $needed ) || rc=$?
    rm -rf "$tmp"; return $rc
}
pkg_receita_de() {   # pacote → pasta de extras/ com o PKGBUILD dele (vazio = não é do projeto)
    local f; f="$(grep -l "^pkgname=$1\$" "$2"/*/PKGBUILD 2>/dev/null | head -1 || true)"
    [[ -n "$f" ]] && dirname "$f"
    return 0
}

# NoExtract no pacman.conf (as atualizações não trazem os arquivos de volta), logo depois do [options]
_pkg_conf() { echo "${RAIZ_PKG:-}/etc/pacman.conf"; }
pkg_excluir_onde() { _pkg_conf; }
pkg_excluir_tem() { grep -qxF "NoExtract = $1" "$(_pkg_conf)"; }
pkg_excluir_por() {
    local conf; conf="$(_pkg_conf)"
    pkg_excluir_tem "$1" && return 0
    cp -a "$conf" "$conf.lowpan-bak"
    awk -v m="$2" -v l="NoExtract = $1" '{print} !done && $0=="[options]" {print m; print l; done=1}' \
        "$conf.lowpan-bak" > "$conf.lowpan-tmp"
    cat "$conf.lowpan-tmp" > "$conf" && rm -f "$conf.lowpan-tmp"
}
pkg_excluir_tirar() {
    local esc_m esc_l
    esc_m="$(printf '%s' "$2" | sed 's/[.*[]/\\&/g')"; esc_l="$(printf '%s' "NoExtract = $1" | sed 's/[.*[]/\\&/g')"
    sed -i "\|^$esc_m\$|d; \|^$esc_l\$|d" "$(_pkg_conf)"
}

pkg_checagem() {
    if ! grep -qv '^\s*\(#\|$\)' "$PROJETO/install/pacotes-aur.txt"; then :   # nada do AUR na lista: não precisa de helper
    elif command -v yay >/dev/null || command -v paru >/dev/null; then st_ok "$(t "AUR helper" "helper do AUR"): $(command -v yay || command -v paru)"
    else st_aviso "$(t "no AUR helper (yay/paru): AUR packages will be listed, not installed" "sem helper do AUR (yay/paru): os pacotes do AUR serão listados, não instalados")"; fi
}
