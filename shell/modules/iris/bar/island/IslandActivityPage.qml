pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Dialogs
import QtQuick.Layouts
import QtQuick.Shapes
import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import Quickshell.Services.SystemTray
import qs
import qs.services
import qs.modules.common
import qs.modules.common.functions
import qs.modules.common.widgets
import qs.modules.mediaControls.components
import qs.modules.iris.style
import qs.modules.iris.components
import qs.modules.iris.frame
import qs.modules.iris.pieces

ColumnLayout {
    id: page
    required property Item island
    spacing: 12 * IrisStyle.density

    RowLayout {
        Layout.fillWidth: true
        visible: page.island.recording
        spacing: 12 * IrisStyle.density
        Item {
            Layout.preferredWidth: 40 * IrisStyle.density
            Layout.preferredHeight: 40 * IrisStyle.density
            Rectangle {
                anchors.fill: parent
                radius: width / 2
                color: IrisStyle.tintFill(IrisStyle.danger)
            }
            RecordDot { anchors.centerIn: parent; width: 14 * IrisStyle.density; height: width }
        }
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 1
            IrisText {
                Layout.fillWidth: true
                elide: Text.ElideRight
                text: Translation.tr("Screen recording")
                font.pixelSize: IrisStyle.typeBody
                font.weight: IrisStyle.weight(Font.DemiBold)
            }
            IrisText {
                Layout.fillWidth: true
                elide: Text.ElideRight
                text: RecorderStatus.effectiveAudioMode === "none" ? Translation.tr("No audio")
                    : RecorderStatus.effectiveAudioMode === "microphone" ? Translation.tr("Microphone")
                    : RecorderStatus.effectiveAudioMode === "both" ? Translation.tr("System and microphone")
                    : Translation.tr("System audio")
                role: IrisText.Meta
            }
        }
        IrisNumber {
            text: page.island.clockText(RecorderStatus.elapsedSeconds)
            color: IrisStyle.danger
            pixelSize: 28 * IrisStyle.typeScale
            weight: Font.Bold
            letterSpacing: -1
        }
        GlyphButton {
            glyph: "stop"
            emphasized: true
            danger: true
            Accessible.name: Translation.tr("Stop recording")
            onClicked: {
                Quickshell.execDetached([Directories.recordScriptPath, "--stop"])
                RecorderStatus.scheduleQuickCheck()
            }
        }
    }

    Rectangle {
        Layout.fillWidth: true
        visible: page.island.recording && page.island.timerKind.length > 0
        implicitHeight: 1
        color: IrisStyle.fill
    }

    RowLayout {
        Layout.fillWidth: true
        visible: page.island.timerKind.length > 0
        spacing: 12 * IrisStyle.density
        Item {
            Layout.preferredWidth: 40 * IrisStyle.density
            Layout.preferredHeight: 40 * IrisStyle.density
            ProgressRing {
                anchors.fill: parent
                visible: page.island.timerKind !== "stopwatch"
                tint: IrisStyle.secondaryAccent
                stroke: 3 * IrisStyle.density
                progress: page.island.timerProgress
            }
            Glyph {
                anchors.centerIn: parent
                text: page.island.timerGlyph
                iconSize: 18 * IrisStyle.density
                color: IrisStyle.secondaryAccent
            }
        }
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 1
            IrisText {
                Layout.fillWidth: true
                elide: Text.ElideRight
                text: page.island.timerLabel
                font.pixelSize: IrisStyle.typeBody
                font.weight: IrisStyle.weight(Font.DemiBold)
            }
            IrisText {
                Layout.fillWidth: true
                elide: Text.ElideRight
                text: page.island.timerPaused ? Translation.tr("Paused")
                    : page.island.timerKind === "pomodoro"
                        ? Translation.tr("Cycle %1 of %2").arg(TimerService.pomodoroCycle + 1).arg(TimerService.cyclesBeforeLongBreak)
                    : Translation.tr("Running")
                role: IrisText.Meta
            }
        }
        IrisNumber {
            text: page.island.clockText(page.island.timerSeconds)
            countDown: page.island.timerKind !== "stopwatch"
            color: page.island.timerPaused ? IrisStyle.subtext : IrisStyle.secondaryAccent
            pixelSize: 28 * IrisStyle.typeScale
            weight: Font.Bold
            letterSpacing: -1
        }
        GlyphButton {
            glyph: page.island.timerPaused ? "play_arrow" : "pause"
            colBackground: IrisStyle.tintFill(IrisStyle.secondaryAccent)
            colBackgroundHover: IrisStyle.tintFillHover(IrisStyle.secondaryAccent)
            glyphColor: IrisStyle.secondaryAccent
            Accessible.name: page.island.timerPaused ? Translation.tr("Resume") : Translation.tr("Pause")
            onClicked: {
                if (page.island.timerKind === "pomodoro") TimerService.togglePomodoro()
                else if (page.island.timerKind === "countdown") TimerService.toggleCountdown()
                else TimerService.toggleStopwatch()
            }
        }
        GlyphButton {
            glyph: "close"
            colBackground: IrisStyle.fill
            colBackgroundHover: IrisStyle.fillHover
            glyphSize: 18 * IrisStyle.density
            Accessible.name: Translation.tr("Stop timer")
            onClicked: {
                if (page.island.timerKind === "pomodoro") TimerService.stopPomodoro()
                else if (page.island.timerKind === "countdown") TimerService.stopCountdown()
                else TimerService.stopStopwatch()
            }
        }
    }

    // Modelo = quantidade, não a lista: o LiveActivities troca a lista inteira a cada atualização (4×/s nas tarefas
    // do LowPan) e, com a lista como modelo, o Repeater refazia as linhas — a barra renascia do zero e "pulsava" e os
    // botões piscavam (2026-11-29). Assim as linhas ficam e só os valores mudam.
    Repeater {
        model: LiveActivities.active.length
        ColumnLayout {
            id: taskEntry
            required property int index
            readonly property var modelData: LiveActivities.active[taskEntry.index] ?? ({})
            readonly property color tint: IrisStyle.identityColor(String(taskEntry.modelData.tint ?? "lavender"))
            readonly property real progress: Number(taskEntry.modelData.progress ?? -1)
            readonly property bool lowpan: taskEntry.modelData.lowpan === true
            Layout.fillWidth: true
            spacing: 12 * IrisStyle.density
            Rectangle {
                Layout.fillWidth: true
                visible: taskEntry.index > 0 || page.island.recording || page.island.timerKind.length > 0
                implicitHeight: 1
                color: IrisStyle.fill
            }
            RowLayout {
                Layout.fillWidth: true
                spacing: 12 * IrisStyle.density
                Item {
                    Layout.preferredWidth: 40 * IrisStyle.density
                    Layout.preferredHeight: 40 * IrisStyle.density
                    Rectangle {
                        anchors.fill: parent
                        radius: width / 2
                        color: IrisStyle.tintFill(taskEntry.tint)
                        visible: taskEntry.progress < 0
                    }
                    ProgressRing {
                        anchors.fill: parent
                        visible: taskEntry.progress >= 0
                        tint: taskEntry.tint
                        stroke: 3 * IrisStyle.density
                        progress: Math.max(0, taskEntry.progress)
                    }
                    Glyph {
                        anchors.centerIn: parent
                        text: String(taskEntry.modelData.glyph ?? "bolt")
                        iconSize: 18 * IrisStyle.density
                        color: taskEntry.tint
                    }
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 1
                    IrisText {
                        Layout.fillWidth: true
                        text: String(taskEntry.modelData.title ?? "")
                        font.pixelSize: IrisStyle.typeBody
                        font.weight: IrisStyle.weight(Font.DemiBold)
                        elide: Text.ElideRight
                    }
                    IrisText {
                        Layout.fillWidth: true
                        // LowPan: a porcentagem vai no começo do detalhe (o número grande cortava o título)
                        text: (taskEntry.lowpan && taskEntry.progress >= 0 && !taskEntry.modelData.ended
                                ? Math.round(taskEntry.progress * 100) + "% · " : "")
                            + (String(taskEntry.modelData.detail ?? "").length > 0 ? String(taskEntry.modelData.detail)
                            : taskEntry.progress < 0 ? Translation.tr("Working") : Translation.tr("In progress"))
                        role: IrisText.Meta
                        elide: Text.ElideRight
                    }
                }
                IrisNumber {
                    visible: taskEntry.progress >= 0 && !taskEntry.lowpan
                    text: Math.round(taskEntry.progress * 100) + "%"
                    color: taskEntry.tint
                    pixelSize: 28 * IrisStyle.typeScale
                    weight: Font.Bold
                    letterSpacing: -1
                }
                // LowPan (2026-11-29): tarefas do lowpan-tarefas (cópias, compactação) com pausar/continuar e cancelar
                GlyphButton {
                    visible: taskEntry.lowpan && taskEntry.modelData.podePausar === true
                    glyph: taskEntry.modelData.pausado ? "play_arrow" : "pause"
                    colBackground: IrisStyle.tintFill(taskEntry.tint)
                    colBackgroundHover: IrisStyle.fillHover
                    glyphColor: taskEntry.tint
                    glyphSize: 18 * IrisStyle.density
                    Accessible.name: taskEntry.modelData.pausado ? Translation.tr("Resume") : Translation.tr("Pause")
                    onClicked: LowPanTarefas.acao(taskEntry.modelData.pausado ? "continuar" : "pausar",
                        String(taskEntry.modelData.tarefaId))
                }
                GlyphButton {
                    visible: taskEntry.lowpan && taskEntry.modelData.podeCancelar === true
                    glyph: "stop"
                    danger: true
                    colBackground: IrisStyle.fill
                    colBackgroundHover: IrisStyle.fillHover
                    glyphSize: 18 * IrisStyle.density
                    Accessible.name: Translation.tr("Cancel")
                    onClicked: LowPanTarefas.acao("cancelar", String(taskEntry.modelData.tarefaId))
                }
                GlyphButton {
                    visible: !taskEntry.lowpan || !(taskEntry.modelData.podeCancelar === true)
                    glyph: "close"
                    colBackground: IrisStyle.fill
                    colBackgroundHover: IrisStyle.fillHover
                    glyphSize: 18 * IrisStyle.density
                    Accessible.name: Translation.tr("Dismiss")
                    onClicked: {
                        if (taskEntry.lowpan) LowPanTarefas.acao("dispensar", String(taskEntry.modelData.tarefaId))
                        LiveActivities.dismiss(String(taskEntry.modelData.id))
                    }
                }
            }
            // barra horizontal (LowPan): o andamento inteiro de relance, além do anel
            Rectangle {
                Layout.fillWidth: true
                visible: taskEntry.lowpan && taskEntry.progress >= 0
                implicitHeight: 6 * IrisStyle.density
                radius: height / 2
                color: IrisStyle.tintFill(taskEntry.tint)
                Rectangle {
                    anchors.left: parent.left
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    width: parent.width * Math.max(0, Math.min(1, taskEntry.progress))
                    radius: parent.radius
                    color: taskEntry.tint
                    opacity: taskEntry.modelData.pausado ? 0.45 : 1
                    Behavior on width { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
                }
            }
        }
    }
}
