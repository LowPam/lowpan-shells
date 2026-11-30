# LowPan Shells — itens do menu de contexto do Nautilus (extensão do nautilus-python, 2026-11-28):
#   "Abrir terminal aqui"  — no fundo da janela (pasta atual) e numa pasta selecionada; abre o terminal das
#                            Configurações do LowPan (apps.terminal no config.json; sem ele, kitty) já dentro da pasta.
#   "Copiar localização"   — no fundo (pasta atual) e na seleção (um caminho por linha, vários itens).
#   "Abrir em nova aba"    — em pasta(s) selecionada(s): a ação do próprio Nautilus (view.open-item-new-tab, a do
#                            submenu "Abrir ›"), trazida para o primeiro nível (2026-11-29).
#   "Nova aba"             — no fundo: nova aba na pasta atual (win.new-tab, a do menu principal).
#   "Compactar ›"          — na seleção (2026-11-29): para "X.zip" / "X.tar.gz" pelo system/lowpan-compactar (processo à
#                            parte, progresso na ilha pelo lowpan-tarefas) e "Compactar para…" (diálogo do Ark).
#   "Extrair ›"            — em .zip/.tar.*: "Extrair aqui" e "Extrair para…" pelo mesmo lowpan-compactar.
#   Os nativos do Nautilus que ficariam repetidos ("Extrair", "Extrair para…", "Comprimir…") são escondidos no menu
#   aberto: achados pelo texto traduzido (o botão não tem o nome da ação no GTK 4); escondidos logo depois de o Nautilus
#   montar o menu e antes de desenhar. Só quando o nosso cobre: extrair nos formatos que o lowpan-compactar lê,
#   comprimir só com o Ark instalado (é ele o "Compactar para…").
#   Shift no menu (2026-11-30): com o menu aberto, segurar Shift troca "Mover para a lixeira" por "Excluir
#                            permanentemente" (como no Dolphin); o clique/Enter nele chama só a ação do Shift+Delete do
#                            próprio Nautilus (view.delete-permanently-shortcut, pede confirmação). Soltar desfaz.
# Instalado por link em ~/.local/share/nautilus-python/extensions/ (install/modulos/70-nautilus.sh). O Nautilus só lê
# extensões ao iniciar: depois de instalar/mudar, `nautilus -q`.
import gettext
import json
import os
import shlex
import shutil
import subprocess

import gi

try:
    gi.require_version("Nautilus", "4.1")
except ValueError:
    gi.require_version("Nautilus", "4.0")
gi.require_version("Gdk", "4.0")
gi.require_version("Gtk", "4.0")
from gi.repository import Gdk, Gio, GLib, GObject, Gtk, Nautilus  # noqa: E402

_lang = os.environ.get("LC_ALL") or os.environ.get("LC_MESSAGES") or os.environ.get("LANG") or ""
_PT = _lang.startswith("pt")


def _t(en, pt):
    return pt if _PT else en


def _terminal():
    cfg = os.path.join(os.environ.get("XDG_CONFIG_HOME") or os.path.expanduser("~/.config"),
                       "illogical-impulse", "config.json")
    try:
        with open(cfg, encoding="utf-8") as f:
            term = (json.load(f).get("apps") or {}).get("terminal") or ""
    except Exception:
        term = ""
    return shlex.split(term) or ["kitty"]


def _caminho(info):
    """Caminho local (pastas do gvfs têm um em /run/user/…/gvfs); None quando não há."""
    loc = info.get_location()
    return loc.get_path() if loc is not None else None


def _texto(info):
    loc = info.get_location()
    if loc is None:
        return info.get_uri()
    return loc.get_path() or loc.get_parse_name()


def _abrir_terminal(_item, pasta):
    try:
        subprocess.Popen(_terminal(), cwd=pasta, start_new_session=True,
                         stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    except Exception as e:  # terminal configurado que não existe: não derruba o Nautilus
        print(f"lowpan-menu: terminal: {e}")


def _copiar(_item, texto):
    display = Gdk.Display.get_default()
    if display is not None:
        display.get_clipboard().set(texto)


def _acao(_item, nome):
    """Aciona uma ação do próprio Nautilus na janela ativa (a extensão roda no processo dele). As "view.*" ficam no
    widget da lista de arquivos: parte do foco (a lista onde o menu foi aberto, na aba ativa) e sobe pelos pais."""
    def rodar():
        app = Gtk.Application.get_default()
        win = app.get_active_window() if app else None
        if win is None:
            return False
        alvo = win.get_focus() or win
        if not alvo.activate_action(nome, None) and alvo is not win:
            win.activate_action(nome, None)
        return False

    GLib.idle_add(rodar)  # depois de o menu fechar (o foco volta para a lista)


# o projeto: a extensão é um link em ~/.local/share/nautilus-python/extensions → <projeto>/system/nautilus/extensoes
_SISTEMA = os.path.dirname(os.path.dirname(os.path.dirname(os.path.realpath(__file__))))
_COMPACTAR = os.path.join(_SISTEMA, "lowpan-compactar")
_EXT_LIDAS = (".zip", ".tar", ".tar.gz", ".tgz", ".tar.xz", ".txz", ".tar.bz2", ".tbz2", ".tar.zst", ".tzst")
_EXT_TODAS = _EXT_LIDAS + (".7z", ".rar")


def _rodar(args):
    try:
        subprocess.Popen(args, start_new_session=True, stdin=subprocess.DEVNULL,
                         stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    except Exception as e:
        print(f"lowpan-menu: {args[0]}: {e}")


def _compactar(_item, formato, caminhos):
    _rodar([_COMPACTAR, "compactar", "--formato", formato, *caminhos])


def _compactar_ark(_item, caminhos):
    # --dialog: o diálogo de criação do Ark (nome, formato, senha, nível); sem ele o --add com vários itens vira lote e
    # exige nome/--autofilename (erro visto pelo dono, 2026-11-29)
    # como serviço temporário do systemd: aberto direto (ou num --scope, que roda no próprio processo), o Ark era filho
    # do Nautilus e o shell minimizava o Nautilus atrás do diálogo (regra "app aberto pelo Nautilus",
    # services/KWinFilesMinimize.qml: cgroup ou cadeia de pais; VM e Arch, 2026-11-29). Filho do systemd, sem parentesco.
    ark = ["ark", "--changetofirstpath", "--add", "--dialog", *caminhos]
    _rodar(["systemd-run", "--user", "--quiet", "--collect", "--", *ark] if shutil.which("systemd-run") else ark)


def _extrair(_item, caminhos):
    _rodar([_COMPACTAR, "extrair", *caminhos])


def _extrair_para(_item, caminhos):
    def escolhido(dialogo, resultado):
        try:
            pasta = dialogo.select_folder_finish(resultado)
        except GLib.Error:
            return            # cancelou
        if pasta is not None and pasta.get_path():
            _rodar([_COMPACTAR, "extrair", "--destino", pasta.get_path(), *caminhos])

    dialogo = Gtk.FileDialog(title=_t("Extract to", "Extrair para"), modal=True)
    dialogo.set_initial_folder(Gio.File.new_for_path(os.path.dirname(caminhos[0])))
    app = Gtk.Application.get_default()
    dialogo.select_folder(app.get_active_window() if app else None, None, escolhido)


def _nome_do_arquivo(caminhos):
    """O mesmo nome que o lowpan-compactar dá: 1 pasta → o nome dela; 1 arquivo → sem a extensão; vários → a pasta."""
    if len(caminhos) == 1:
        c = caminhos[0]
        base = os.path.basename(c.rstrip("/"))
        if os.path.isdir(c):
            return base
        baixo = base.lower()
        for ext in _EXT_TODAS:
            if baixo.endswith(ext) and len(base) > len(ext):
                return base[: -len(ext)]
        return os.path.splitext(base)[0] or base
    return os.path.basename(os.path.dirname(caminhos[0].rstrip("/"))) or "Arquivo"


# Os botões do menu do GTK 4 (GtkModelButton) não têm o nome da ação (get_action_name() = None, GTK 4.24): o clique vai
# direto para o item do menu interno (GtkMenuTrackerItem), que o Python não alcança. Os nativos são achados pelo texto,
# na tradução do próprio Nautilus (rótulos do menu do Nautilus 51), sem os botões que abrem submenu (o nosso "Extrair ›"
# tem o mesmo texto do "Extrair" nativo). Até 30/11 a procura era por nome de ação e não escondia nada (print do dono).
_NAUT = gettext.translation("nautilus", fallback=True)


def _rotulo(msgid):
    return _NAUT.gettext(msgid).replace("_", "")


_NATIVOS = {"view.extract-here": _rotulo("_Extract"), "view.extract-to": _rotulo("E_xtract to…"),
            "view.compress": _rotulo("C_ompress…")}


def _andar(w):
    while w is not None:
        yield w
        yield from _andar(w.get_first_child())
        w = w.get_next_sibling()


def _itens_nativos(raiz, textos):
    """Botões de item comum (sem submenu) do menu com um destes textos."""
    for w in _andar(raiz.get_first_child()):
        if type(w).__name__ != "GtkModelButton" or w.get_property("text") not in textos:
            continue
        if w.get_property("popover") is not None or w.get_property("menu-name"):
            continue
        yield w


def _esconder_nativos(acoes):
    """Esconde, no menu que o Nautilus acabou de abrir, os botões das ações nativas que o nosso substitui."""
    esconder = {_NATIVOS[a] for a in acoes}

    def rodar():
        app = Gtk.Application.get_default()
        win = app.get_active_window() if app else None
        if win is None:
            return False
        for w in _itens_nativos(win, set(_NATIVOS.values())):
            if w.get_property("text") in esconder:
                w.set_visible(False)
            elif w.get_sensitive():
                # botão reaproveitado de um menu anterior (ex.: .zip antes, .7z agora): o nativo volta
                w.set_visible(True)
        return False

    # prioridade alta: depois de o Nautilus montar o menu (no mesmo giro) e antes do desenho (GDK_PRIORITY_REDRAW)
    GLib.idle_add(rodar, priority=GLib.PRIORITY_HIGH_IDLE)


# Shift no menu: o "Mover para a lixeira" vira "Excluir permanentemente". O clique (mouse, Enter, atalho) chega pelo sinal
# "clicked" do botão; o tratador que o GtkMenuSectionBox liga nele (gtk_popover_item_activate → ação do item, a lixeira)
# é o primeiro do sinal: fica bloqueado enquanto o Shift está apertado e o nosso chama a ação do Shift+Delete nativo.
# O Shift é lido por tecla (no popover) e por consulta a cada 100 ms enquanto o menu está aberto: só por tecla falhava
# às vezes (dono, 30/11).
_TXT_LIXEIRA = _rotulo("Mo_ve to Trash")
_TXT_APAGAR = _rotulo("_Delete Permanently")
_APAGAR = "view.delete-permanently-shortcut"  # a do Shift+Delete nativo (ativa sempre que dá para apagar; pede confirmação)


def _shift_apaga():
    def botoes(raiz):
        return [w for w in _andar(raiz.get_first_child())
                if getattr(w, "_lp_hid", None) is not None
                or (type(w).__name__ == "GtkModelButton" and w.get_property("text") == _TXT_LIXEIRA
                    and w.get_property("popover") is None and not w.get_property("menu-name"))]

    def shift_agora(w):
        seat = w.get_display().get_default_seat()
        teclado = seat.get_keyboard() if seat else None
        return bool(teclado and teclado.get_modifier_state() & Gdk.ModifierType.SHIFT_MASK)

    def trocar(pop, apagar):
        if getattr(pop, "_lp_apagar", False) == apagar and not apagar:
            return
        pop._lp_apagar = apagar
        for b in botoes(pop):  # procura na hora: o Nautilus pode recriar os botões entre uma abertura e outra
            preparar(pop, b)
            b.set_property("text", _TXT_APAGAR if apagar else _TXT_LIXEIRA)
            b.set_property("accel", "<Shift>Delete" if apagar else b._lp_accel)  # o atalho mostrado à direita
            if apagar != b._lp_bloq:
                (GObject.signal_handler_block if apagar else GObject.signal_handler_unblock)(b, b._lp_hid)
                b._lp_bloq = apagar

    def clicou(botao, pop):
        if botao._lp_bloq:  # o tratador da lixeira não rodou: o nosso é o único
            GLib.idle_add(lambda: pop.activate_action(_APAGAR, None) and False)  # o popover é filho da lista

    def preparar(pop, botao):
        if getattr(botao, "_lp_hid", None) is not None:
            return
        sid = GObject.signal_lookup("clicked", type(botao))
        hid = GObject.signal_handler_find(botao, GObject.SignalMatchType.ID, sid, 0, None, None, None)
        if not hid:
            return
        botao._lp_hid = hid  # antes de ligar o nosso: o primeiro tratador é o do menu
        botao._lp_bloq = False
        botao._lp_accel = botao.get_property("accel")
        botao.connect("clicked", clicou, pop)

    def vigiar(pop):
        if not pop.get_visible():
            pop._lp_timer = 0
            trocar(pop, False)  # fechou (também sem o "closed")
            return False
        agora = shift_agora(pop)
        if agora != getattr(pop, "_lp_consulta", None):  # só na mudança: não desfaz o que veio pela tecla
            pop._lp_consulta = agora
            trocar(pop, agora)
        return True

    def preparar_pop(pop):
        if not getattr(pop, "_lp_shift", False):  # uma vez por popover (o Nautilus reaproveita o menu)
            pop._lp_shift = True
            tecla = Gtk.EventControllerKey()
            tecla.set_propagation_phase(Gtk.PropagationPhase.CAPTURE)
            shifts = (Gdk.KEY_Shift_L, Gdk.KEY_Shift_R)

            def desceu(_c, kv, _k, _e):
                if kv in shifts:
                    trocar(pop, True)
                return False

            def subiu(_c, kv, _k, _e):
                if kv in shifts:
                    trocar(pop, False)

            tecla.connect("key-pressed", desceu)
            tecla.connect("key-released", subiu)
            pop.add_controller(tecla)
            # depois do clique: o "closed" sai no meio do "clicked" (o botão fecha o menu antes dos tratadores) e
            # desbloquear ali deixaria a lixeira rodar no mesmo clique
            pop.connect("closed", lambda p: GLib.idle_add(lambda: trocar(p, False) and False))
        if not getattr(pop, "_lp_timer", 0):
            pop._lp_consulta = None
            pop._lp_timer = GLib.timeout_add(100, vigiar, pop)

    def rodar():
        app = Gtk.Application.get_default()
        win = app.get_active_window() if app else None
        if win is None:
            return False
        for botao in botoes(win):
            pop = botao.get_ancestor(Gtk.Popover)
            if pop is None:
                continue
            preparar(pop, botao)
            preparar_pop(pop)
            trocar(pop, shift_agora(botao))  # aberto já com o Shift apertado (clique direito com Shift)
        return False

    GLib.idle_add(rodar, priority=GLib.PRIORITY_HIGH_IDLE)


def _submenu(nome, rotulo, filhos):
    pai = Nautilus.MenuItem(name=f"LowPanMenu::{nome}", label=rotulo)
    menu = Nautilus.Menu()
    for f in filhos:
        menu.append_item(f)
    pai.set_submenu(menu)
    return pai


def _item(nome, rotulo, cb, *dados):
    it = Nautilus.MenuItem(name=f"LowPanMenu::{nome}", label=rotulo)
    it.connect("activate", cb, *dados)
    return it


class LowPanMenu(GObject.GObject, Nautilus.MenuProvider):
    def _itens(self, nome, pasta, texto):
        itens = []
        if pasta and os.path.isdir(pasta):
            it = Nautilus.MenuItem(name=f"LowPanMenu::Terminal{nome}", label=_t("Open Terminal Here", "Abrir terminal aqui"))
            it.connect("activate", _abrir_terminal, pasta)
            itens.append(it)
        if texto:
            it = Nautilus.MenuItem(name=f"LowPanMenu::Copiar{nome}", label=_t("Copy Location", "Copiar localização"))
            it.connect("activate", _copiar, texto)
            itens.append(it)
        return itens

    def get_file_items(self, *args):
        files = args[-1]  # nautilus-python 4: (files); 3: (window, files)
        if not files:
            return []
        _shift_apaga()
        pasta = None
        if len(files) == 1 and files[0].is_directory():
            pasta = _caminho(files[0])
        texto = "\n".join(t for t in (_texto(f) for f in files) if t)
        itens = []
        if all(f.is_directory() for f in files):
            itens.append(_item("AbaSel", _t("Open in New Tab", "Abrir em nova aba"), _acao, "view.open-item-new-tab"))
        itens += self._compactacao(files)
        return itens + self._itens("Sel", pasta, texto)

    def _compactacao(self, files):
        caminhos = [_caminho(f) for f in files]
        if not caminhos or any(c is None for c in caminhos) or not os.access(_COMPACTAR, os.X_OK):
            return []           # fora do disco local (gvfs sem caminho, lixeira…): fica o nativo
        esconder = []
        itens = []
        if all(not f.is_directory() and c.lower().endswith(_EXT_LIDAS) for f, c in zip(files, caminhos)):
            itens.append(_submenu("Extrair", _t("Extract", "Extrair"), [
                _item("ExtrairAqui", _t("Extract Here", "Extrair aqui"), _extrair, caminhos),
                _item("ExtrairPara", _t("Extract to…", "Extrair para…"), _extrair_para, caminhos),
            ]))
            esconder += ["view.extract-here", "view.extract-to"]
        nome = _nome_do_arquivo(caminhos)
        filhos = [
            _item("CompactarZip", _t(f'Compress to "{nome}.zip"', f'Compactar para "{nome}.zip"'), _compactar, "zip", caminhos),
            _item("CompactarTgz", _t(f'Compress to "{nome}.tar.gz"', f'Compactar para "{nome}.tar.gz"'), _compactar, "tar.gz", caminhos),
        ]
        if shutil.which("ark"):
            filhos.append(_item("CompactarPara", _t("Compress to…", "Compactar para…"), _compactar_ark, caminhos))
            esconder.append("view.compress")
        itens.append(_submenu("Compactar", _t("Compress", "Compactar"), filhos))
        _esconder_nativos(set(esconder))
        return itens

    def get_background_items(self, *args):
        folder = args[-1]
        if folder is None:
            return []
        aba = _item("AbaFundo", _t("New Tab", "Nova aba"), _acao, "win.new-tab")
        return [aba] + self._itens("Fundo", _caminho(folder), _texto(folder))
