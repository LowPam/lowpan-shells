#!/usr/bin/env bash
# F0 do porte (PLANEJAMENTO §23.4): roda DENTRO do Fedora, não instala nada. Para cada linha do fedora.map diz se o
# pacote existe nos repositórios ligados, a versão e se já está instalado; no fim, as versões do sistema.
#   bash install/distro/levantar.sh [saida.txt]
set -uo pipefail
DIR="$(cd "$(dirname "$(readlink -f "$0")")" && pwd)"
MAPA="$DIR/fedora.map"
SAIDA="${1:-/dev/stdout}"
{
echo "# levantamento $(date -Is) — $(. /etc/os-release; echo "$PRETTY_NAME")"
echo "## sistema"
for p in kwin plasma-workspace qt6-qtbase mesa-dri-drivers selinux-policy sddm plasma-login-manager greetd; do
    v="$(rpm -q --qf '%{VERSION}-%{RELEASE}' "$p" 2>/dev/null)" || v='(não instalado)'; printf '%-26s %s\n' "$p" "$v"
done
echo "display-manager            $(readlink /etc/systemd/system/display-manager.service 2>/dev/null || echo '?')"
echo "SELinux                    $(getenforce 2>/dev/null || echo '?')"
echo "shell do usuário           $(getent passwd "$USER" | cut -d: -f7)"
echo "RPM Fusion ligado          $(dnf repolist --enabled 2>/dev/null | grep -qi rpmfusion && echo sim || echo não)"
echo "## pacotes (arch → fedora: estado)"
while read -r arch destino; do
    [[ -z "$arch" || "$arch" == \#* ]] && continue
    case "$destino" in
        -|projeto|binario:*) printf '%-30s %-40s %s\n' "$arch" "$destino" "(não é do dnf)"; continue ;;
        copr:*|rpmfusion:*) nome="${destino##*:}"; extra="${destino%:*}" ;;
        *) nome="$destino"; extra="" ;;
    esac
    IFS=, read -ra nomes <<< "$nome"
    for n in "${nomes[@]}"; do
        if [[ "$n" == @* ]]; then
            dnf group info "${n#@}" >/dev/null 2>&1 && est="grupo existe" || est="GRUPO NÃO EXISTE"
        elif rpm -q "$n" >/dev/null 2>&1; then est="instalado $(rpm -q --qf '%{VERSION}' "$n")"
        else
            v="$(dnf repoquery -q --latest-limit 1 --qf '%{version}' "$n" 2>/dev/null | head -1)"
            if [[ -n "$v" ]]; then est="disponível $v"
            elif [[ -n "$extra" ]]; then est="não está nos repos ligados (precisa $extra)"
            else est="NÃO ENCONTRADO"; fi
        fi
        printf '%-30s %-40s %s\n' "$arch" "$n${extra:+ [$extra]}" "$est"
    done
done < "$MAPA"
} > "$SAIDA"
