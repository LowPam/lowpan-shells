# LowPan Shells — Fedora (dnf5/rpm; COPR; RPM Fusion; binários de install/distro/binarios.tsv). Carregado por
# comum.sh. PLANEJAMENTO §23 (F2, 2026-11-27).
#
# Os nomes que chegam são os do Arch (pacotes.txt) ou já os do Fedora (manifesto, consultas): _fed_resolver aceita os
# dois. Resultado de cada nome: "rpm NOME", "copr NOME DONO/REPO", "rpmfusion NOME", "binario NOME" ou "nada"
# (- e projeto: não é pacote; as fontes "projeto" vêm do 60-aparencia).
# Repositórios que o instalador ligou e a troca ffmpeg-free → ffmpeg ficam em $ESTADO/distro-fedora.txt; o
# desinstalar desfaz pelo arquivo (pkg_depois_remover).
# shellcheck shell=bash

_FED_MAPA="$_LP_DISTRO_DIR/fedora.map"
_FED_BINS="$_LP_DISTRO_DIR/binarios.tsv"
_FED_BIN_DIR=/usr/local/bin
_fed_estado() { echo "${ESTADO:-${XDG_STATE_HOME:-$HOME/.local/state}/lowpan-shells/install}/distro-fedora.txt"; }
_fed_anotar() {   # registra uma ação que o desinstalar desfaz (sem repetir)
    local f; f="$(_fed_estado)"; mkdir -p "$(dirname "$f")"
    grep -qxF "$*" "$f" 2>/dev/null || echo "$*" >> "$f"
}

# destino bruto do mapa: nome do Arch → coluna 2; nome já do Fedora (última parte de um destino) → esse destino
_fed_destino() {
    awk -v n="$1" '
        /^[[:space:]]*#/ || NF < 2 { next }
        $1 == n { print $2; achou = 1; exit }
        { k = split($2, p, ":"); if (k > 1 && p[k] == n && !alt) alt = $2
          if (p[1] == "binario" && p[2] == n && !alt) alt = $2 }
        END { if (!achou) print (alt != "" ? alt : n) }' "$_FED_MAPA"
}
# _fed_resolver NOME → uma linha por pacote: "tipo nome [repo]"
_fed_resolver() {
    local d; d="$(_fed_destino "$1")"
    case "$d" in
        -|projeto) echo "nada $1" ;;
        binario:*) echo "binario ${d#binario:}" ;;
        copr:*) local r="${d#copr:}"; echo "copr ${r##*:} ${r%:*}" ;;
        rpmfusion:*) echo "rpmfusion ${d#rpmfusion:}" ;;
        *) local x; IFS=, read -ra _fed_v <<< "$d"; for x in "${_fed_v[@]}"; do echo "rpm $x"; done ;;
    esac
}
_fed_rpm_tem() { rpm -q "$1" >/dev/null 2>&1 || rpm -q --whatprovides "$1" >/dev/null 2>&1; }
# do COPR: só vale o pacote que veio de um COPR (o quickshell do repositório oficial é a 0.2.1, velha demais)
_fed_copr_tem() { rpm -q --qf '%{VENDOR}\n' "$1" 2>/dev/null | grep -qi copr; }
_fed_bin_tem() { [[ -x "$_FED_BIN_DIR/$1" ]] || command -v "$1" >/dev/null 2>&1; }
_fed_um_tem() {   # tipo nome → 0 se já está
    case "$1" in
        nada) return 0 ;;
        rpm) _fed_rpm_tem "$2" ;;
        rpmfusion) rpm -q "$2" >/dev/null 2>&1 ;;   # nome exato: o ffmpeg-free não conta como ffmpeg
        copr) _fed_copr_tem "$2" ;;
        binario) _fed_bin_tem "$2" ;;
    esac
}

pkg_gerenciador() { echo dnf; }
pkg_tem() {
    local tipo nome resto
    while read -r tipo nome resto; do _fed_um_tem "$tipo" "$nome" || return 1; done < <(_fed_resolver "$1")
}
pkg_versao() {
    local tipo nome resto
    read -r tipo nome resto < <(_fed_resolver "$1")
    case "$tipo" in
        rpm|rpmfusion|copr) rpm -q --qf '%{VERSION}\n' "$nome" 2>/dev/null | head -1 || true ;;
    esac
    return 0
}
pkg_faltam() {
    local p tipo nome resto saida=""
    for p in "$@"; do
        while read -r tipo nome resto; do
            _fed_um_tem "$tipo" "$nome" || [[ " $saida " == *" $nome "* ]] || saida+="$nome "
        done < <(_fed_resolver "$p")
    done
    printf '%s' "$saida"
}
pkg_simular() { printf '%s' "$*"; }   # o dnf não resolve dependências sem root; mostra a lista
pkg_cmd_instalar() { echo "_fed_instalar $*"; }
pkg_cmd_banco() { echo "sudo dnf makecache --refresh -q >/dev/null"; }
pkg_cmd_extra() { :; }   # sem AUR no Fedora (COPR vem pelo mapa)
pkg_cmd_remover() { echo "_fed_remover $*"; }
pkg_cmd_reinstalar() {   # nomes traduzidos (kvantum → kvantum + kvantum-data, que traz os esquemas Kv*)
    local p tipo nome resto lista=""
    for p in "$@"; do while read -r tipo nome resto; do [[ "$tipo" == nada ]] || lista+=" $nome"; done < <(_fed_resolver "$p"); done
    echo "dnf reinstall -y$lista"
}
pkg_companheiros() { :; }
pkg_dono_de() { rpm -qf --qf '%{NAME}\n' "$1" 2>/dev/null | head -1 || true; }
pkg_arquivos() { local p; for p in "$@"; do rpm -ql "$p" 2>/dev/null | grep -v '^(contains no files)' || true; done; }
pkg_quem_precisa() { rpm -q --whatrequires "$1" --qf '%{NAME} ' 2>/dev/null | grep -v 'no package requires' || true; }
pkg_de_fora() {   # pacotes que não são do Fedora (COPR, RPM Fusion, compilados aqui)
    rpm -qa --qf '%{NAME}\t%{VENDOR}\n' 2>/dev/null | awk -F'\t' '$1 != "gpg-pubkey" && $2 != "Fedora Project" {print $1}' || true
}
pkg_esperar() {
    local n=0
    while pgrep -x 'dnf5|dnf|rpm' >/dev/null && [ $n -lt 600 ]; do sleep 2; n=$((n + 2)); done
    sleep 3
}
pkg_plugins_qt() { echo /usr/lib64/qt6/plugins; }
# pkg_compilar DIR [--reinstalar] — receita .spec do projeto (extras/…): clona o git que ela indica (#lowpan-git),
# calcula a versão (#lowpan-describe, igual ao pkgver() do PKGBUILD), instala o que a compilação pede (dnf builddep),
# roda o rpmbuild numa pasta temporária sem espaço e instala o RPM. Tudo o que a compilação trouxe fica anotado como
# "veio" (o desinstalar tira o que sobrar sem uso). --reinstalar (lowpan-efeitos-kwin): mesma versão → dnf reinstall.
pkg_compilar() {
    local dir="$1" spec url desc nome ver tmp rc=0 rpms antes
    spec="$(ls "$dir"/*.spec 2>/dev/null | head -1)"
    [[ -n "$spec" ]] || { echo "sem receita .spec em $dir"; return 1; }
    nome="$(sed -n 's/^Name:[[:space:]]*//p' "$spec" | head -1)"
    url="$(sed -n 's/^#lowpan-git:[[:space:]]*//p' "$spec")"
    desc="$(sed -n 's/^#lowpan-describe:[[:space:]]*//p' "$spec")"
    [[ -n "$nome" && -n "$url" && -n "$desc" ]] || { echo "receita incompleta: $spec"; return 1; }
    antes="$(rpm -qa --qf '%{NAME}\n' | sort -u)"
    tmp="$(mktemp -d)"; mkdir -p "$tmp"/{SOURCES,SPECS,BUILD,RPMS,SRPMS}
    (
        set -e
        command -v rpmbuild >/dev/null || sudo dnf install -y rpm-build
        git clone --quiet "$url" "$tmp/fonte/$nome"
        ver="$(cd "$tmp/fonte/$nome" && eval "$desc")"
        [ -n "$ver" ]
        echo "compilando $nome $ver"
        tar czf "$tmp/SOURCES/$nome.tar.gz" -C "$tmp/fonte" --exclude=.git "$nome"
        cp "$spec" "$tmp/SPECS/"
        find "$dir" -maxdepth 1 -name '*.patch' -exec cp {} "$tmp/SOURCES/" \;
        sudo dnf builddep -y --define "lowpan_versao $ver" "$tmp/SPECS/$(basename "$spec")"
        rpmbuild -bb --define "_topdir $tmp" --define "lowpan_versao $ver" "$tmp/SPECS/$(basename "$spec")"
    ) || rc=$?
    if (( rc == 0 )); then
        rpms="$(find "$tmp/RPMS" -name "$nome-[0-9]*.rpm" | head -1)"
        if [[ -z "$rpms" ]]; then rc=1
        elif [[ "${2:-}" == --reinstalar ]] && rpm -q "$nome" >/dev/null 2>&1 \
             && [[ "$(rpm -q --qf '%{VERSION}-%{RELEASE}' "$nome")" == "$(rpm -qp --qf '%{VERSION}-%{RELEASE}' "$rpms" 2>/dev/null)" ]]; then
            sudo dnf reinstall -y "$rpms" || rc=$?
        else
            sudo dnf install -y "$rpms" || rc=$?
        fi
    fi
    comm -13 <(echo "$antes") <(rpm -qa --qf '%{NAME}\n' | sort -u) | while read -r p; do
        [[ "$p" == "$nome" ]] || _fed_anotar "veio $p"
    done
    rm -rf "$tmp"; return $rc
}
pkg_receita_de() {
    local f; f="$(grep -l "^Name:[[:space:]]*$1\$" "$2"/*/*.spec 2>/dev/null | head -1 || true)"
    [[ -n "$f" ]] && dirname "$f"
    return 0
}
# esconder arquivos de um pacote para sempre: macro %_netsharedpath num arquivo próprio (o rpm não extrai esses
# caminhos). Ela só aceita caminhos exatos (sem curinga): o padrão é expandido nos arquivos que existem ao aplicar
# (antes de o lowpan-hide-kvantum-colors apagá-los). Desfazer = apagar o arquivo. RAIZ_PKG: testes.
_fed_macro() { echo "${RAIZ_PKG:-}/etc/rpm/macros.lowpan-shells"; }
pkg_excluir_onde() { _fed_macro; }
pkg_excluir_tem() { grep -qxF "# padrao: $1" "$(_fed_macro)" 2>/dev/null; }
pkg_excluir_por() {
    pkg_excluir_tem "$1" && return 0
    local f caminhos=""
    for f in ${RAIZ_PKG:-}/$1; do [[ -e "$f" ]] && caminhos+="${caminhos:+:}${f#"${RAIZ_PKG:-}"}"; done
    [[ -n "$caminhos" ]] || { echo "nenhum arquivo casa com /$1" >&2; return 1; }
    mkdir -p "$(dirname "$(_fed_macro)")"
    printf '%s\n# padrao: %s\n%%_netsharedpath %s\n' "$2" "$1" "$caminhos" > "$(_fed_macro)"
}
pkg_excluir_tirar() { rm -f "$(_fed_macro)"; }

pkg_fontes_do_projeto() { grep -qE '[[:space:]]projeto$' "$_FED_MAPA"; }
# qdbus6 (nome do Arch, usado no projeto todo) = qdbus-qt6 no Fedora (qt6-qttools): um link em /usr/local/bin
pkg_comando_alt() { [[ "$1" == qdbus6 ]] && command -v qdbus-qt6 >/dev/null; }
pkg_passos_extra() {
    command -v qdbus-qt6 >/dev/null || return 0
    a_cmd_sis "$(t "qdbus6 command (link to qdbus-qt6)" "comando qdbus6 (link para o qdbus-qt6)")" \
        "command -v qdbus6 >/dev/null" \
        "sudo ln -sfn \"\$(command -v qdbus-qt6)\" $_FED_BIN_DIR/qdbus6" \
        "sudo rm -f $_FED_BIN_DIR/qdbus6"
}

pkg_checagem() {
    st_ok "dnf $(dnf --version 2>/dev/null | head -1 | grep -oE '[0-9][0-9.]+' | head -1)"
    local se; se="$(getenforce 2>/dev/null || true)"
    [[ -n "$se" ]] && st_ok "SELinux: $se"
    if rpm -q rpmfusion-free-release >/dev/null 2>&1; then st_ok "RPM Fusion ($(t "on" "ligado"))"
    else st_ok "RPM Fusion: $(t "will be turned on for the full ffmpeg (codecs)" "será ligado para o ffmpeg completo (codecs)")"; fi
}

# ---------------------------------------------------------------- instalar/remover (rodam dentro do rodar_longo)
_fed_copr_ligado() { dnf repolist --enabled 2>/dev/null | grep -q "copr:copr.fedorainfracloud.org:${1/\//:}"; }
_fed_bin_instalar() {   # nome → baixa, confere o sha256 e põe em /usr/local/bin
    local nome="$1" linha ver url sha dentro tmp
    linha="$(awk -F'\t' -v n="$nome" '$1 == n' "$_FED_BINS")"
    [[ -n "$linha" ]] || { echo "sem receita de binário para $nome (binarios.tsv)"; return 1; }
    IFS=$'\t' read -r _ ver url sha dentro <<< "$linha"
    tmp="$(mktemp -d)"
    echo "baixando $nome $ver: $url"
    curl -fsSL --retry 3 -o "$tmp/arq" "$url" || { rm -rf "$tmp"; return 1; }
    echo "$sha  $tmp/arq" | sha256sum -c --quiet || { echo "sha256 não confere: $nome"; rm -rf "$tmp"; return 1; }
    mkdir -p "$tmp/x"
    case "$url" in
        *.zip) python3 -I -c 'import sys, zipfile; zipfile.ZipFile(sys.argv[1]).extract(sys.argv[2], sys.argv[3])' "$tmp/arq" "$dentro" "$tmp/x" ;;
        *) tar xzf "$tmp/arq" -C "$tmp/x" "$dentro" ;;
    esac || { rm -rf "$tmp"; return 1; }
    sudo install -m 755 "$tmp/x/$dentro" "$_FED_BIN_DIR/$nome" || { rm -rf "$tmp"; return 1; }
    rm -rf "$tmp"
}
_fed_instalar() {
    # o que esta instalação trouxe (com dependências e as fracas, ex.: vmaf-models na troca do ffmpeg) fica anotado
    # como "veio": o desinstalar tira os que ficaram sem uso (2026-11-27: sobras do RPM Fusion na VM)
    local antes; antes="$(rpm -qa --qf '%{NAME}\n' | sort -u)"
    _fed_instalar_ "$@"; local rc=$?
    comm -13 <(echo "$antes") <(rpm -qa --qf '%{NAME}\n' | sort -u) | while read -r p; do _fed_anotar "veio $p"; done
    return $rc
}
_fed_instalar_() {
    local p tipo nome repo rpms=() subir=() bins=() coprs=() fusion=0 ffmpeg=0
    for p in "$@"; do
        while read -r tipo nome repo; do
            case "$tipo" in
                rpm) rpms+=("$nome") ;;
                rpmfusion) fusion=1; if [[ "$nome" == ffmpeg ]]; then ffmpeg=1; else rpms+=("$nome"); fi ;;
                copr) [[ " ${coprs[*]} " == *" $repo "* ]] || coprs+=("$repo")
                      # já instalado do repositório oficial (ex.: quickshell 0.2.1): o install não troca, o upgrade sim
                      if rpm -q "$nome" >/dev/null 2>&1; then subir+=("$nome"); else rpms+=("$nome"); fi ;;
                binario) bins+=("$nome") ;;
            esac
        done < <(_fed_resolver "$p")
    done
    for repo in "${coprs[@]}"; do
        _fed_copr_ligado "$repo" && continue
        echo "ligando o COPR $repo"
        sudo dnf copr enable -y "$repo" || return 1
        _fed_anotar "copr $repo"
    done
    if (( fusion )) && ! rpm -q rpmfusion-free-release >/dev/null 2>&1; then
        echo "ligando o RPM Fusion (free)"
        sudo dnf install -y "https://mirrors.rpmfusion.org/free/fedora/rpmfusion-free-release-$(rpm -E %fedora).noarch.rpm" || return 1
        _fed_anotar "rpmfusion"
    fi
    if (( ffmpeg )) && ! rpm -q ffmpeg >/dev/null 2>&1; then
        if rpm -q ffmpeg-free >/dev/null 2>&1; then
            echo "trocando ffmpeg-free → ffmpeg (RPM Fusion)"
            sudo dnf swap -y ffmpeg-free ffmpeg --allowerasing || return 1
            _fed_anotar "swap ffmpeg"
        else
            rpms+=(ffmpeg)
        fi
    fi
    if (( ${#rpms[@]} )); then sudo dnf install -y "${rpms[@]}" || return 1; fi
    if (( ${#subir[@]} )); then sudo dnf upgrade -y "${subir[@]}" || return 1; fi
    for nome in "${bins[@]}"; do _fed_bin_instalar "$nome" || return 1; done
    return 0
}
_fed_remover() {
    local p tipo nome repo rpms=() rc=0
    for p in "$@"; do
        while read -r tipo nome repo; do
            case "$tipo" in
                binario) [[ -e "$_FED_BIN_DIR/$nome" ]] && { sudo rm -f "$_FED_BIN_DIR/$nome" || rc=1; } ;;
                rpmfusion) if [[ "$nome" == ffmpeg ]] && grep -qxF "swap ffmpeg" "$(_fed_estado)" 2>/dev/null; then
                               # volta o ffmpeg-free (sem ele saem junto os programas que usam as bibliotecas)
                               sudo dnf swap -y ffmpeg ffmpeg-free --allowerasing || rc=1
                           else rpms+=("$nome"); fi ;;
                rpm|copr) rpms+=("$nome") ;;
            esac
        done < <(_fed_resolver "$p")
    done
    # --no-autoremove: as dependências saem depois, pela lista do que veio (pkg_depois_remover); o autoremove do dnf
    # levaria junto pacotes sem uso que já estavam na máquina
    if (( ${#rpms[@]} )); then sudo dnf remove -y --no-autoremove "${rpms[@]}" || rc=1; fi
    return $rc
}
# _fed_tirar_veio ARQUIVO — remove o que a instalação trouxe ("veio": dependências, ferramentas de compilação, as da
# troca do ffmpeg) e que nenhum pacote de fora exige. Quem decide é o rpm (rpm -e --test no conjunto: "X is needed by
# (installed) Y" → o dono de X fica), não o "sem uso" do dnf: o builddep marca como pedido do usuário (nunca fica sem
# uso), uma recomendação de pacote antigo segurava (systemd-rpm-macros) e o autoremove levava junto pacote que já
# estava na máquina (graphviz-libs, 2026-11-27). Por isso --no-autoremove: sai só a lista.
_fed_tirar_veio() {
    local f="$1" r=() saida cap dono fica n
    mapfile -t r < <(awk '$1 == "veio" && $2 != "rpmfusion-free-release" {print $2}' "$f" | sort -u | while read -r n; do rpm -q "$n" >/dev/null 2>&1 && echo "$n"; done)
    for n in 1 2 3 4 5 6 7 8; do
        (( ${#r[@]} )) || return 0
        saida="$(LC_ALL=C rpm -e --test "${r[@]}" 2>&1)" && break
        fica=""
        while read -r cap; do
            dono="$(rpm -q --whatprovides --qf '%{NAME}\n' "$cap" 2>/dev/null | head -1)"
            [[ -n "$dono" ]] && fica+=" $dono "
        done < <(sed -n 's/^[[:space:]]*\(.*\) is needed by (installed) .*$/\1/p' <<< "$saida" | sort -u)
        [[ -n "$fica" ]] || return 1   # falha que não é de dependência: não arrisca
        mapfile -t r < <(for n in "${r[@]}"; do [[ "$fica" == *" $n "* ]] || echo "$n"; done)
    done
    (( ${#r[@]} )) || return 0
    sudo dnf remove -y --no-autoremove "${r[@]}" >> "${REGISTRO:-/dev/null}" 2>&1 || return 1
    st_feito "$(t "dependencies the installation brought removed" "dependências que vieram com a instalação removidas") (${#r[@]})"
}
# chave GPG que o dnf importou com o repositório (F8, 2026-11-29: as do RPM Fusion e dos 3 COPR ficavam no rpm -qa
# depois de desinstalar). $1 = trecho do Summary da chave: "<dono#projeto@copr.fedorahosted.org>" ou "RPM Fusion free"
_fed_tirar_chave() {
    local k
    while read -r k; do
        rpm -qi "$k" 2>/dev/null | grep -q "^Summary *:.*$1" || continue
        sudo rpm -e "$k" >> "${REGISTRO:-/dev/null}" 2>&1 || true
    done < <(rpm -q gpg-pubkey 2>/dev/null | grep '^gpg-pubkey-')
}
# depois de remover os pacotes: tira as dependências que vieram com a instalação e desliga os COPR e o RPM Fusion
# que o instalador ligou
pkg_depois_remover() {
    local f a b; f="$(_fed_estado)"
    [[ -f "$f" ]] || return 0
    _fed_tirar_veio "$f" || st_aviso "$(t "some dependencies the installation brought were kept (see the log)" "algumas dependências que vieram com a instalação ficaram (ver o registro)")"
    while read -r a b; do
        case "$a" in
            copr) sudo dnf copr remove -y "$b" >> "${REGISTRO:-/dev/null}" 2>&1 && st_feito "COPR $b $(t "removed" "removido")"
                  _fed_tirar_chave "<${b/\//#}@copr.fedorahosted.org>" ;;
            rpmfusion) sudo dnf remove -y rpmfusion-free-release >> "${REGISTRO:-/dev/null}" 2>&1 && st_feito "RPM Fusion $(t "removed" "removido")"
                       _fed_tirar_chave "RPM Fusion free repository" ;;
        esac
    done < "$f"
    rm -f "$f"
}
