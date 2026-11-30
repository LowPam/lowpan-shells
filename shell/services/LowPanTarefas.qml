pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io

/**
 * LowPan Shells — tarefas com progresso (cópias do Dolphin/KIO, Ark, o nosso compactador) na ilha (2026-11-29).
 *
 * O system/lowpan-tarefas atende o protocolo de tarefas do KDE na sessão LowPan e grava o estado em
 * $XDG_RUNTIME_DIR/lowpan-tarefas.json; aqui esse arquivo vira atividades do LiveActivities (id "lp-<n>"), que a ilha
 * já mostra: bolha com anel ao lado da ilha, linha na página "Atividades ao vivo". Os campos a mais (pausado,
 * podePausar, podeCancelar, feito, total, tarefaId) servem à página para a barra e os botões; os cliques voltam pelo
 * `lowpan-tarefas pausar|continuar|cancelar|dispensar <id>`.
 */
Singleton {
    id: root

    readonly property string caminho: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/lowpan-tarefas.json"
    readonly property string comando: Quickshell.shellDir + "/../system/lowpan-tarefas"
    property int ativas: 0
    // id → texto das últimas atualizações aplicadas (só reescreve o que mudou) e as já encerradas
    property var _vistos: ({})
    property var _encerradas: ({})

    readonly property var glyphs: ({ compactar: "folder_zip", extrair: "unarchive", copiar: "file_copy",
        mover: "drive_file_move", apagar: "delete", baixar: "download", tarefa: "sync" })
    readonly property var tints: ({ compactar: "lavender", extrair: "teal", copiar: "blue", mover: "indigo",
        apagar: "red", baixar: "green", tarefa: "lavender" })

    function acao(verbo: string, tarefaId: string): void {
        if (!["pausar", "continuar", "cancelar", "dispensar"].includes(verbo) || String(tarefaId).length === 0) return
        Quickshell.execDetached([root.comando, verbo, String(tarefaId)])
    }

    function _aplicar(texto: string): void {
        let lista = []
        try { lista = JSON.parse(texto).tarefas ?? [] } catch (e) { return }
        const presentes = {}
        let ativas = 0
        for (const t of lista) {
            const id = "lp-" + t.id
            presentes[id] = true
            const campos = {
                title: String(t.titulo ?? ""), detail: String(t.detalhe ?? ""),
                progress: Number(t.progresso ?? -1), glyph: root.glyphs[t.tipo] ?? "sync",
                tint: root.tints[t.tipo] ?? "lavender", lowpan: true, tarefaId: String(t.id),
                pausado: Boolean(t.pausado), podePausar: Boolean(t.podePausar), podeCancelar: Boolean(t.podeCancelar),
                feito: Number(t.feito ?? 0), total: Number(t.total ?? 0), fim: String(t.fim ?? "")
            }
            const assinatura = JSON.stringify(campos)
            if (campos.fim.length > 0) {
                if (!root._encerradas[id]) {
                    root._encerradas[id] = true
                    LiveActivities.write(id, campos)
                    LiveActivities.end(id, campos.detail)
                }
                continue
            }
            ativas += 1
            if (root._vistos[id] === assinatura) continue
            root._vistos[id] = assinatura
            LiveActivities.write(id, campos)
        }
        // tarefas que saíram do arquivo (dispensadas, servidor reiniciado) saem da ilha
        for (const a of LiveActivities.list) {
            if (a.lowpan && !presentes[a.id] && !a.ended) LiveActivities.dismiss(a.id)
        }
        for (const id of Object.keys(root._vistos)) if (!presentes[id]) delete root._vistos[id]
        for (const id of Object.keys(root._encerradas)) if (!presentes[id]) delete root._encerradas[id]
        root.ativas = ativas
    }

    FileView {
        id: arquivo
        path: root.caminho
        watchChanges: true
        printErrors: false
        onFileChanged: arquivo.reload()
        onLoaded: root._aplicar(arquivo.text())
        onLoadFailed: root._aplicar('{"tarefas": []}')
    }
    // O servidor troca o arquivo inteiro (gravação atômica): a vigia pode se perder na troca. Releitura de reserva,
    // rápida só enquanto há tarefa andando.
    Timer {
        interval: root.ativas > 0 ? 500 : 2000
        running: true
        repeat: true
        onTriggered: arquivo.reload()
    }
}
