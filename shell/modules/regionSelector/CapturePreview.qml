pragma ComponentBehavior: Bound
// LowPan Shells — prévia flutuante depois da captura (2026-11-29; estilo macOS, decisões do dono).
// Miniatura no canto SUPERIOR direito da tela da captura; some em 6 s (parada enquanto o mouse está em cima).
// Clicar abre o editor (grava por cima da captura); arrastar leva o arquivo para um app/pasta; só com o mouse em
// cima aparecem Editar · Abrir pasta · Excluir · Fechar. Aberta por GlobalStates.showCapturePreview.
import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import qs
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.iris.style
import qs.modules.iris.components
import qs.services
import Quickshell.Io

PanelWindow {
    id: root

    required property string path
    required property int serial
    signal terminou()

    readonly property real d: IrisStyle.density
    readonly property var insets: ShellLayoutController.desktopInsets(root.screen?.name ?? "")
    readonly property real maxW: Math.round(320 * d)
    readonly property real maxH: Math.round(200 * d)
    readonly property real pad: Math.round(6 * d)
    property bool revealed: false
    property bool gone: false

    color: "transparent"
    WlrLayershell.namespace: "quickshell:capturePreview"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true; right: true }
    margins {
        top: Math.round(16 * d) + (root.insets.top ?? 0)
        right: Math.round(16 * d) + (root.insets.right ?? 0)
    }
    // Tamanho FIXO (o máximo da miniatura + margem): com o tamanho seguindo a imagem, a janela nascia antes de ela
    // carregar (0×0) e o KWin a deixava pequena, cortando o cartão. A máscara deixa o resto passar o clique.
    implicitWidth: root.maxW + root.pad * 2 + Math.round(24 * d)
    implicitHeight: root.maxH + root.pad * 2 + Math.round(24 * d)
    mask: Region { item: card }

    // Ainda no temporário (só na área de transferência) ou já salva de verdade (Salvar / Salvar como)
    readonly property bool salvo: root.path.length > 0 && !root.path.startsWith(GlobalStates.captureTempDir + "/")
    property bool ocupado: false      // diálogo do Salvar como aberto: não some
    property bool paraEditar: false   // fechando para o editor: o temporário fica (o editor grava nele)
    property string pathAnterior: ""

    // captura nova por cima de outra que não foi salva: descarta o temporário antigo
    onPathChanged: {
        if (root.path !== "" && root.pathAnterior && root.pathAnterior !== root.path
                && root.pathAnterior.startsWith(GlobalStates.captureTempDir + "/")
                && !root.path.startsWith(root.pathAnterior))
            Quickshell.execDetached(["/usr/bin/rm", "-f", "--", root.pathAnterior])
        root.pathAnterior = root.path
    }

    function fechar(): void {
        if (root.gone) return
        root.gone = true
        root.revealed = false
        // fechou sem salvar: o temporário sai (a imagem continua na área de transferência)
        if (!root.salvo && !root.paraEditar)
            Quickshell.execDetached(["/usr/bin/rm", "-f", "--", root.path])
        fimTimer.restart()
    }
    function editar(): void {
        GlobalStates.annotationEditorPath = root.path
        GlobalStates.annotationEditorTarget = root.path
        GlobalStates.annotationEditorScreenName = root.screen?.name ?? ""
        GlobalStates.annotationEditorOpen = true
        root.paraEditar = true
        root.fechar()
    }
    function abrirPasta(): void {
        // o gerenciador de arquivos abre a pasta com o arquivo selecionado (org.freedesktop.FileManager1)
        Quickshell.execDetached(["/usr/bin/dbus-send", "--session", "--type=method_call",
            "--dest=org.freedesktop.FileManager1", "/org/freedesktop/FileManager1",
            "org.freedesktop.FileManager1.ShowItems", "array:string:" + "file://" + encodeURI(root.path), "string:"])
        root.fechar()
    }
    function excluir(): void {
        Quickshell.execDetached(["/usr/bin/rm", "-f", "--", root.path])
        root.fechar()
    }
    // Salvar: move o temporário para a pasta de capturas (mesmo nome: ss-AAAAMMDD-HHMMSS.png)
    function salvar(): void {
        const destino = Directories.screenshotsPath + "/" + root.path.split("/").pop()
        moverProc.destino = destino
        moverProc.command = ["/usr/bin/bash", "-c", 'mkdir -p "$(dirname "$2")" && mv -n -- "$1" "$2" && [ -f "$2" ]',
            "mover", root.path, destino]
        moverProc.running = true
    }
    // Salvar como: diálogo do sistema (portal); escolhido o caminho, move o temporário para lá
    function salvarComo(): void {
        root.ocupado = true
        salvarComoProc.command = [Quickshell.shellPath("scripts/lowpan-salvar-como"),
            root.path.split("/").pop(), Directories.screenshotsPath, Translation.tr("Save screenshot")]
        salvarComoProc.running = true
    }

    Process {
        id: moverProc
        property string destino: ""
        onExited: (code) => {
            root.ocupado = false
            if (code === 0) {
                GlobalStates.capturePreviewPath = moverProc.destino   // a prévia passa a mostrar o arquivo salvo
                root.revealed = true
                vidaTimer.restart()
            } else {
                Quickshell.execDetached(["/usr/bin/notify-send", Translation.tr("Could not save the screenshot"),
                    moverProc.destino, "-a", "Screenshot", "-i", "dialog-error", "-t", "4000"])
            }
        }
    }
    Process {
        id: salvarComoProc
        stdout: StdioCollector { id: salvarComoOut }
        onExited: (code) => {
            const escolhido = (salvarComoOut.text ?? "").trim()
            if (code === 0 && escolhido.startsWith("/")) {
                moverProc.destino = escolhido
                // o diálogo já perguntou se substitui: aqui pode sobrescrever
                moverProc.command = ["/usr/bin/bash", "-c", 'mkdir -p "$(dirname "$2")" && mv -f -- "$1" "$2"',
                    "mover", root.path, escolhido]
                moverProc.running = true
            } else {
                root.ocupado = false
                vidaTimer.restart()
            }
        }
    }

    Component.onCompleted: Qt.callLater(() => { root.revealed = true; vidaTimer.restart() })
    onSerialChanged: { root.gone = false; root.revealed = true; vidaTimer.restart() }

    Timer {
        id: vidaTimer
        interval: 6000
        onTriggered: if (!hover.hovered && !arrasto.active && !root.ocupado) root.fechar()
    }
    Timer {
        id: fimTimer
        interval: 260
        onTriggered: root.terminou()
    }

    // Cartão: só a imagem; as ações aparecem por cima dela com o mouse em cima
    IrisSurface {
        id: card
        raised: true
        radius: Math.round(14 * root.d)
        width: Math.max(quadro.width, Math.round(120 * root.d)) + root.pad * 2
        height: Math.max(quadro.height, Math.round(80 * root.d)) + root.pad * 2
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.rightMargin: Math.round(12 * root.d) + (root.revealed ? 0 : -(width + Math.round(40 * root.d)))
        anchors.topMargin: Math.round(12 * root.d)
        opacity: root.revealed ? 1 : 0
        Behavior on anchors.rightMargin { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
        Behavior on opacity { NumberAnimation { duration: 200 } }

        HoverHandler {
            id: hover
            onHoveredChanged: if (!hovered && !root.gone && !root.ocupado) vidaTimer.restart()
        }

        // Imagem com cantos arredondados (máscara por layer, como o IrisArtwork; ClippingRectangle trava em preto no
        // KWin). O quadro tem o tamanho exato da imagem na proporção dela; raio = o do cartão menos a borda.
        Item {
            id: quadro
            anchors.centerIn: parent
            readonly property real iw: imagem.implicitWidth
            readonly property real ih: imagem.implicitHeight
            readonly property real esc: (iw > 0 && ih > 0) ? Math.min(root.maxW / iw, root.maxH / ih) : 0
            width: Math.round(iw * esc)
            height: Math.round(ih * esc)

            Image {
                id: imagem
                anchors.fill: parent
                visible: false
                source: root.path ? "file://" + root.path : ""
                sourceSize: Qt.size(root.maxW * 2, root.maxH * 2)
                asynchronous: true
                cache: false
                smooth: true
                mipmap: false
                onStatusChanged: if (status === Image.Error) root.fechar()
            }
            Item {
                id: mascara
                anchors.fill: parent
                visible: false
                layer.enabled: true
                Rectangle {
                    anchors.fill: parent
                    radius: Math.max(0, card.radius - root.pad)
                }
            }
            MultiEffect {
                anchors.fill: parent
                source: imagem
                autoPaddingEnabled: false
                maskEnabled: true
                maskSource: mascara
                maskThresholdMin: 0.5
                maskSpreadAtMin: 1
                visible: imagem.status === Image.Ready
            }

            // arrastar a imagem = soltar o arquivo num app ou pasta
            Drag.active: arrasto.active
            Drag.dragType: Drag.Automatic
            Drag.supportedActions: Qt.CopyAction
            Drag.mimeData: ({ "text/uri-list": "file://" + encodeURI(root.path) })
            Drag.imageSource: root.path ? "file://" + root.path : ""
            DragHandler { id: arrasto; target: null }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                onClicked: (mouse) => {
                    if (mouse.button === Qt.MiddleButton) root.fechar()
                    else root.editar()
                }
            }
        }

        // ações (só com o mouse em cima)
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: root.pad + Math.round(8 * root.d)
            width: botoes.implicitWidth + Math.round(8 * root.d)
            height: Math.round(36 * root.d)
            radius: height / 2
            color: IrisStyle.veilStrong
            opacity: hover.hovered && !arrasto.active ? 1 : 0
            visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: 140 } }

            component Botao: MouseArea {
                id: b
                property string icone
                property string rotulo
                width: Math.round(32 * root.d)
                height: Math.round(32 * root.d)
                anchors.verticalCenter: parent.verticalCenter
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                Accessible.role: Accessible.Button
                Accessible.name: b.rotulo
                Rectangle {
                    anchors.fill: parent
                    radius: width / 2
                    color: b.containsMouse ? IrisStyle.onMediaFill : "transparent"
                }
                MaterialSymbol {
                    anchors.centerIn: parent
                    text: b.icone
                    iconSize: Math.round(18 * root.d)
                    color: IrisStyle.onMedia
                }
            }

            Row {
                id: botoes
                anchors.centerIn: parent
                spacing: Math.round(2 * root.d)
                // não salva: Salvar · Salvar como · Editar · Fechar; salva: Abrir pasta · Editar · Excluir · Fechar
                Botao { visible: !root.salvo; icone: "save"; rotulo: Translation.tr("Save"); onClicked: root.salvar() }
                Botao { visible: !root.salvo; icone: "save_as"; rotulo: Translation.tr("Save as…"); onClicked: root.salvarComo() }
                Botao { visible: root.salvo; icone: "folder_open"; rotulo: Translation.tr("Open folder"); onClicked: root.abrirPasta() }
                Botao { icone: "draw"; rotulo: Translation.tr("Edit"); onClicked: root.editar() }
                Botao { visible: root.salvo; icone: "delete"; rotulo: Translation.tr("Delete"); onClicked: root.excluir() }
                Botao { icone: "close"; rotulo: Translation.tr("Close"); onClicked: root.fechar() }
            }
        }
    }
}
