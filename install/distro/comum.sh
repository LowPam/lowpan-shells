# LowPan Shells — camada de distro (PLANEJAMENTO §23.4 F1). Carregada pelo instalador (install/lib.sh) e pelos scripts
# de system/ que mexem com pacotes; não roda sozinha. Nenhum outro arquivo chama pacman/dnf/rpm direto: só as
# funções pkg_* daqui.
#
# Os nomes que entram são SEMPRE os do Arch (os de install/pacotes.txt — a lista-mestra); cada distro traduz para os
# dela (fedora.map). Nome que não está no mapa passa igual, então nomes já traduzidos (manifesto, rpm -q) também valem.
#
# Variáveis: DISTRO (arch|fedora|desconhecida), DISTRO_NOME (PRETTY_NAME), DISTRO_SUPORTADA (1|0).
# LOWPAN_DISTRO=arch|fedora força a distro (testes).
# shellcheck shell=bash

_LP_DISTRO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

lp_detectar_distro() {
    if [[ -n "${LOWPAN_DISTRO:-}" ]]; then echo "$LOWPAN_DISTRO"; return; fi
    local id="" like=""
    if [[ -r /etc/os-release ]]; then
        id="$(. /etc/os-release; echo "${ID:-}")"; like="$(. /etc/os-release; echo "${ID_LIKE:-}")"
    fi
    case " $id $like " in
        *" arch "*) echo arch ;;          # Arch, Manjaro, EndeavourOS, CachyOS (ID_LIKE=arch)
        *" fedora "*) echo fedora ;;
        *) echo desconhecida ;;
    esac
}
DISTRO="$(lp_detectar_distro)"
DISTRO_NOME="$(. /etc/os-release 2>/dev/null; echo "${PRETTY_NAME:-${NAME:-Linux}}")"

# Padrões para distro sem suporte: nada instalado, nada a fazer (o 00-checagem recusa a instalação).
pkg_gerenciador()   { echo "?"; }
pkg_tem()           { return 1; }                  # pkg_tem PACOTE          → 0 se instalado
pkg_versao()        { :; }                         # pkg_versao PACOTE       → versão sem release/época (vazio = não tem)
pkg_faltam()        { printf '%s ' "$@"; }         # pkg_faltam PACOTE…      → os que faltam (nomes da distro), em 1 linha
pkg_simular()       { printf '%s ' "$@"; }         # pkg_simular PACOTE…     → o que instalaria, com dependências (sem root)
pkg_cmd_instalar()  { echo false; }                # pkg_cmd_instalar P…     → comando (texto, para rodar_longo) que instala
pkg_cmd_banco()     { echo false; }                # comando que atualiza o banco/espelhos (2ª tentativa do download)
pkg_cmd_extra()     { :; }                         # pkg_cmd_extra [--rebuild] P… → comando dos pacotes de fora (AUR…) ou vazio
pkg_cmd_remover()   { echo false; }                # pkg_cmd_remover P…      → comando que remove com as dependências órfãs
pkg_cmd_reinstalar(){ echo false; }                # pkg_cmd_reinstalar P…   → comando (root) que reinstala
pkg_companheiros()  { :; }                         # pkg_companheiros P      → pacotes que vêm junto ao compilar (-debug…)
pkg_dono_de()       { :; }                         # pkg_dono_de ARQUIVO     → pacote dono do arquivo
pkg_arquivos()      { :; }                         # pkg_arquivos P          → arquivos do pacote, um por linha
pkg_quem_precisa()  { :; }                         # pkg_quem_precisa P      → quem depende dele (texto)
pkg_de_fora()       { :; }                         # pacotes instalados que não vêm dos repositórios oficiais
pkg_esperar()       { :; }                         # espera o gerenciador soltar o banco (atualização em curso)
pkg_compilar()      { return 1; }                  # pkg_compilar DIR [--reinstalar] → compila e instala a receita de extras/DIR
pkg_receita_de()    { :; }                         # pkg_receita_de PACOTE DIR_EXTRAS → pasta da receita desse pacote
pkg_plugins_qt()    { echo /usr/lib/qt6/plugins; } # pasta dos plugins do Qt 6
# esconder arquivos de um pacote para sempre (o gerenciador não os extrai mais): RAIZ_PKG prefixa os caminhos (testes)
pkg_excluir_tem()   { return 1; }                  # pkg_excluir_tem PADRAO
pkg_excluir_por()   { return 1; }                  # pkg_excluir_por PADRAO MARCA
pkg_excluir_tirar() { return 1; }                  # pkg_excluir_tirar PADRAO MARCA
pkg_excluir_onde()  { echo "?"; }                  # arquivo de configuração onde a regra fica
pkg_checagem()      { :; }                         # linhas extras do 00-checagem (usa st_ok/st_aviso do lib.sh)
pkg_depois_remover(){ :; }                         # fim do desinstalar: desfaz repositórios que o instalador ligou
pkg_fontes_do_projeto(){ return 1; }               # 0 = a distro não empacota fontes que vão em system/fonts-distro
pkg_comando_alt()   { return 1; }                  # pkg_comando_alt CMD → 0 se a distro tem o comando com outro nome
pkg_passos_extra()  { :; }                         # passos da distro no fim do 10-pacotes (usa a_cmd_sis do lib.sh)

DISTRO_SUPORTADA=0
if [[ -f "$_LP_DISTRO_DIR/$DISTRO.sh" ]]; then
    # shellcheck source=/dev/null
    source "$_LP_DISTRO_DIR/$DISTRO.sh"
    DISTRO_SUPORTADA=1
fi
