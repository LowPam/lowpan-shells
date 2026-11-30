# Nautilus do LowPan (§19.2 linhas 32–36, 38–41, 46; decisão de 2026-11-20: vai junto)
titulo "Nautilus"
a_cmd "$(t "LowPanNautilus theme, launchers, D-Bus and gtk.css" "tema LowPanNautilus, lançadores, D-Bus e gtk.css")" \
    "'$PROJETO/system/lowpan-nautilus-tema' status" \
    "'$PROJETO/system/lowpan-nautilus-tema' instalar && '$PROJETO/system/lowpan-nautilus-tema' css-usuario" \
    "'$PROJETO/system/lowpan-nautilus-tema' desfazer --tudo" "$CFG/gtk-4.0/gtk.css"
# menu de contexto: "Abrir terminal aqui" e "Copiar localização" (extensão do nautilus-python, 2026-11-28)
a_link "$PROJETO/system/nautilus/extensoes/lowpan-menu.py" "$HOME/.local/share/nautilus-python/extensions/lowpan-menu.py"
# Propriedades destacadas ("Destacar janela"): o Nautilus abre a janela solta do tamanho da principal e sem título (o KWin
# mostra "org.gnome.Nautilus"; a principal tem o nome da pasta). Regra do KWin: tamanho inicial menor, centralizada
# (2026-11-29).
regra_nautilus_propriedades() {
    local id=lowpan-nautilus-propriedades f=kwinrulesrc
    kwriteconfig6 --file $f --group $id --key Description "LowPan: Propriedades destacadas do Nautilus"
    kwriteconfig6 --file $f --group $id --key wmclass org.gnome.Nautilus
    kwriteconfig6 --file $f --group $id --key wmclassmatch 1
    kwriteconfig6 --file $f --group $id --key title org.gnome.Nautilus
    kwriteconfig6 --file $f --group $id --key titlematch 1
    kwriteconfig6 --file $f --group $id --key size 520,680
    kwriteconfig6 --file $f --group $id --key sizerule 3
    kwriteconfig6 --file $f --group $id --key placement 5
    kwriteconfig6 --file $f --group $id --key placementrule 2
    regra_na_ordem $id
    qdbus6 org.kde.KWin /KWin reconfigure >/dev/null 2>&1 || true
}
a_cmd "$(t "rule: detached Nautilus Properties window size" "regra: tamanho das Propriedades destacadas do Nautilus")" \
    "grep -q '^Description=LowPan: Propriedades destacadas do Nautilus' '$CFG/kwinrulesrc'" \
    "regra_nautilus_propriedades" "" "$CFG/kwinrulesrc"
# seletor de arquivos do Nautilus no portal (Firefox, VS Code, Flatpaks, "Salvar como" do capturador) só na sessão LowPan;
# no Plasma continua o do KDE. Drop-in no xdg-desktop-portal: pasta de portais própria montada a cada início pelo
# system/lowpan-portal-seletor (2026-11-29; vale no próximo login)
a_link "$PROJETO/system/xdg-desktop-portal-lowpan.conf" "$UNITS/xdg-desktop-portal.service.d/lowpan.conf"
# efeito "Diálogo de origem" corrigido (mesmo Id, substitui o do sistema): o seletor do Nautilus solta o vínculo com a
# janela-mãe (xdg-foreign) antes de fechar e o original deixava a mãe escura (Firefox). Vale nas duas sessões.
a_link "$PROJETO/system/kwin-efeitos/dialogparent" "$DATA/kwin/effects/dialogparent"
a_unit localsearch-3.service mask
a_unit localsearch-control-3.service mask
a_klista kwinrc Script-lowpan-tiling floatingClass org.gnome.Nautilus
# if (não "&&"): como última linha do módulo, o "falso" sem o Rounded Corners virava o status do source e o set -e
# encerrava o instalador sem mensagem (VM limpa, 2026-11-21)
if pkg_tem lowpan-kwin-rounded-corners; then
    a_klista kwinrc LowPan-Round-Corners Exclusions org.gnome.Nautilus
fi
