pragma ComponentBehavior: Bound
import qs
import qs.modules.common
import qs.modules.common.functions
import qs.modules.common.widgets
import qs.modules.iris.regionSelector as IrisRegion
import qs.modules.iris.style
import qs.modules.iris.components
import qs.services
import QtQuick
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

PanelWindow {
    id: root
    // LowPan Shells: no KWin a janela só aparece depois da captura (preparationDone). Visível desde o
    // início, o escurecido e a mira entravam na própria imagem (o ScreenShot2 pega o quadro atual).
    visible: !CompositorService.isKWin
    color: "transparent"
    WlrLayershell.namespace: "quickshell:regionSelector"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    exclusionMode: ExclusionMode.Ignore
    anchors {
        left: true
        right: true
        top: true
        bottom: true
    }

    enum SnipAction { Copy, Edit, Search, CharRecognition, Record, RecordWithSound } 
    enum SelectionMode { RectCorners, Circle }
    property var action: RegionSelection.SnipAction.Copy
    property var selectionMode: RegionSelection.SelectionMode.RectCorners
    signal dismiss()
    
    readonly property bool useNiri: CompositorService.isNiri

    property string screenshotDir: Directories.screenshotTemp
    readonly property string screenshotNameFormat: Config.options?.regionSelector?.screenshotNameFormat || "ss-%Y%m%d-%H%M%S"
    property string imageSearchEngineBaseUrl: Config.options?.search?.imageSearch?.imageSearchEngineBaseUrl ?? "https://www.bing.com/images/search?view=detailv2&iss=sbi&form=SBIVSP&sbisrc=UrlPaste&q=imgurl:"
    property string fileUploadApiEndpoint: Config.options?.search?.imageSearch?.fileUploadApiFallback ?? "https://litterbox.catbox.moe/resources/internals/api.php"
    property string fileUploadApiFallback: Config.options?.search?.imageSearch?.fileUploadApiFallback2 ?? "https://catbox.moe/user/api.php"
    property string fileUploadApiFallback2: Config.options?.search?.imageSearch?.fileUploadApiEndpoint ?? "https://0x0.st"
    readonly property string effectiveImageSearchEngineBaseUrl: {
        const configured = imageSearchEngineBaseUrl ?? ""
        // Google and Yandex endpoints no longer work well, fallback to Bing
        if (configured === ""
                || configured === "https://lens.google.com/uploadbyurl?url="
                || configured === "https://www.google.com/searchbyimage?image_url="
                || configured === "https://yandex.com/images/search?rpt=imageview&url=") {
            return "https://www.bing.com/images/search?view=detailv2&iss=sbi&form=SBIVSP&sbisrc=UrlPaste&q=imgurl:"
        }
        return configured
    }

    // The toolbar rests against a screen edge the shell may already own.
    readonly property var shellInsets: ShellLayoutController.desktopInsets(root.screen?.name ?? "")

    property color overlayColor: IrisStyle.veilStrong
    property color brightText: IrisStyle.onMedia
    property color brightSecondary: IrisStyle.onMediaSecondary
    property color brightTertiary: IrisStyle.accent
    property color selectionBorderColor: IrisStyle.onMedia
    property color selectionFillColor: IrisStyle.onMediaFill
    property color windowBorderColor: brightSecondary
    property color windowFillColor: ColorUtils.transparentize(windowBorderColor, 0.85)
    property color imageBorderColor: brightTertiary
    property color imageFillColor: ColorUtils.transparentize(imageBorderColor, 0.85)
    property color onBorderColor: IrisStyle.onMedia
    readonly property var windows: useNiri
        ? (NiriService.windows || [])
        : [...HyprlandData.windowList].sort((a, b) => {
            // Sort floating=true windows before others
            if (a.floating === b.floating) return 0;
            return a.floating ? -1 : 1;
        })
    readonly property var layers: useNiri ? ({}) : HyprlandData.layers
    readonly property real falsePositivePreventionRatio: 0.5

    readonly property var hyprlandMonitor: CompositorService.isHyprland ? null : null // Disabled for Niri
    // LowPan Shells: no KWin a imagem vem em resolução nativa (pixels físicos) = escala da tela.
    readonly property real monitorScale: CompositorService.isKWin ? (root.screen?.devicePixelRatio ?? 1) : root.useNiri
        ? ((NiriService.displayScales && NiriService.displayScales[screen.name] !== undefined)
            ? NiriService.displayScales[screen.name]
            : 1)
        : (hyprlandMonitor ? hyprlandMonitor.scale : 1)
    readonly property real monitorOffsetX: root.useNiri ? 0 : (hyprlandMonitor ? hyprlandMonitor.x : 0)
    readonly property real monitorOffsetY: root.useNiri ? 0 : (hyprlandMonitor ? hyprlandMonitor.y : 0)
    property int activeWorkspaceId: root.useNiri 
        ? (NiriService.focusedWorkspaceIndex ?? 0)
        : (hyprlandMonitor && hyprlandMonitor.activeWorkspace ? hyprlandMonitor.activeWorkspace.id : 0)
    property string screenshotPath: `${root.screenshotDir}/image-${screen.name}`
    property bool screenshotReady: false
    property real dragStartX: 0
    property real dragStartY: 0
    property real draggingX: 0
    property real draggingY: 0
    property real dragDiffX: 0
    property real dragDiffY: 0
    property bool draggedAway: (dragDiffX !== 0 || dragDiffY !== 0)
    property bool dragging: false
    property list<point> points: []
    property var mouseButton: null
    property var imageRegions: []
    readonly property list<var> windowRegions: {
        // LowPan Shells: no KWin a ponte manda a geometria global de cada janela; a de cima vem primeiro.
        if (CompositorService.isKWin) {
            return (NiriService.windows || [])
                .filter(w => w.kwin_visible && w.geometry && w.kwin_output === root.screen.name)
                .sort((a, b) => (b.kwin_stack ?? 0) - (a.kwin_stack ?? 0))
                .map(w => ({
                    at: [w.geometry.x - root.screen.x, w.geometry.y - root.screen.y],
                    size: [w.geometry.width, w.geometry.height],
                    class: w.app_id || "",
                    title: w.title || "",
                }))
        }
        if (root.useNiri) {
            const wins = NiriService.windows || []
            const regions = []
            for (let i = 0; i < wins.length; ++i) {
                const w = wins[i]
                const layout = w.layout
                if (!layout || !layout.tile_pos_in_workspace_view || !layout.tile_size)
                    continue

                const pos = layout.tile_pos_in_workspace_view
                const size = layout.tile_size

                regions.push({
                    at: [pos[0], pos[1]],
                    size: [size[0], size[1]],
                    class: w.app_id || w.appId || "",
                    title: w.title || "",
                })
            }
            return regions
        }

        return RegionFunctions.filterWindowRegionsByLayers(
            root.windows.filter(w => w.workspace.id === root.activeWorkspaceId),
            root.layerRegions
        ).map(window => {
            return {
                at: [window.at[0] - root.monitorOffsetX, window.at[1] - root.monitorOffsetY],
                size: [window.size[0], window.size[1]],
                class: window.class,
                title: window.title,
            }
        })
    }
    readonly property list<var> layerRegions: {
        if (root.useNiri)
            return [];

        const layersOfThisMonitor = root.layers[root.hyprlandMonitor.name]
        const topLayers = layersOfThisMonitor?.levels["2"]
        if (!topLayers) return [];
        const nonBarTopLayers = topLayers
            .filter(layer => !(layer.namespace.includes(":bar") || layer.namespace.includes(":verticalBar") || layer.namespace.includes(":dock")))
            .map(layer => {
            return {
                at: [layer.x, layer.y],
                size: [layer.w, layer.h],
                namespace: layer.namespace,
            }
        })
        const offsetAdjustedLayers = nonBarTopLayers.map(layer => {
            return {
                at: [layer.at[0] - root.monitorOffsetX, layer.at[1] - root.monitorOffsetY],
                size: layer.size,
                namespace: layer.namespace,
            }
        });
        return offsetAdjustedLayers;
    }

    property bool isCircleSelection: (root.selectionMode === RegionSelection.SelectionMode.Circle)
    property bool enableWindowRegions: (Config.options?.regionSelector?.targetRegions?.windows ?? true) && !isCircleSelection
    property bool enableLayerRegions: (Config.options?.regionSelector?.targetRegions?.layers ?? true) && !isCircleSelection
    property bool enableContentRegions: Config.options?.regionSelector?.targetRegions?.content ?? true
    property real targetRegionOpacity: Config.options?.regionSelector?.targetRegions?.opacity ?? 0.5
    property real contentRegionOpacity: Config.options?.regionSelector?.targetRegions?.contentRegionOpacity ?? 0.3

    property real targetedRegionX: -1
    property real targetedRegionY: -1
    property real targetedRegionWidth: 0
    property real targetedRegionHeight: 0
    function targetedRegionValid() {
        return (root.targetedRegionX >= 0 && root.targetedRegionY >= 0)
    }
    function setRegionToTargeted() {
        const padding = Config.options?.regionSelector?.targetRegions?.selectionPadding ?? 2; // Make borders not cut off n stuff
        root.regionX = root.targetedRegionX - padding;
        root.regionY = root.targetedRegionY - padding;
        root.regionWidth = root.targetedRegionWidth + padding * 2;
        root.regionHeight = root.targetedRegionHeight + padding * 2;
    }

    function updateTargetedRegion(x, y) {
        function regionContainsPoint(region) {
            if (!region || !region.at || !region.size)
                return false;
            if (region.at.length < 2 || region.size.length < 2)
                return false;

            const rx = region.at[0];
            const ry = region.at[1];
            const rw = region.size[0];
            const rh = region.size[1];
            return rx <= x && x <= rx + rw && ry <= y && y <= ry + rh;
        }

        // Image regions
        const clickedRegion = root.imageRegions.find(region => regionContainsPoint(region));
        if (clickedRegion) {
            root.targetedRegionX = clickedRegion.at[0];
            root.targetedRegionY = clickedRegion.at[1];
            root.targetedRegionWidth = clickedRegion.size[0];
            root.targetedRegionHeight = clickedRegion.size[1];
            return;
        }

        // Layer regions
        const clickedLayer = root.layerRegions.find(region => regionContainsPoint(region));
        if (clickedLayer) {
            root.targetedRegionX = clickedLayer.at[0];
            root.targetedRegionY = clickedLayer.at[1];
            root.targetedRegionWidth = clickedLayer.size[0];
            root.targetedRegionHeight = clickedLayer.size[1];
            return;
        }

        // Window regions
        const clickedWindow = root.windowRegions.find(region => regionContainsPoint(region));
        if (clickedWindow) {
            root.targetedRegionX = clickedWindow.at[0];
            root.targetedRegionY = clickedWindow.at[1];
            root.targetedRegionWidth = clickedWindow.size[0];
            root.targetedRegionHeight = clickedWindow.size[1];
            return;
        }

        root.targetedRegionX = -1;
        root.targetedRegionY = -1;
        root.targetedRegionWidth = 0;
        root.targetedRegionHeight = 0;
    }

    function regionMatchesTarget(region) {
        if (!region || !region.at || !region.size)
            return false;
        if (region.at.length < 2 || region.size.length < 2)
            return false;

        return root.targetedRegionX === region.at[0]
            && root.targetedRegionY === region.at[1]
            && root.targetedRegionWidth === region.size[0]
            && root.targetedRegionHeight === region.size[1];
    }

    property real regionWidth: Math.abs(draggingX - dragStartX)
    property real regionHeight: Math.abs(draggingY - dragStartY)
    property real regionX: Math.min(dragStartX, draggingX)
    property real regionY: Math.min(dragStartY, draggingY)

    // ── LowPan Shells: ajustar o recorte antes de capturar (2026-11-29) ─────────────────────────────────────────
    // Soltar o mouse (retângulo) não captura mais na hora: a região fica com alças para redimensionar, arrastar por
    // dentro move, setas ajustam (Shift = 10 px; Ctrl redimensiona); Enter, duplo clique ou o ✓ capturam; clicar
    // fora recomeça. Configurações › Capturas › "Ajustar antes de capturar" desliga (volta a soltar = capturar).
    readonly property bool adjustEnabled: Config.options?.regionSelector?.adjustBeforeCapture ?? true
    property bool adjusting: false
    property string adjustGrip: ""   // "", "move", "n", "s", "e", "w", "nw", "ne", "sw", "se"
    property var adjustStart: null
    readonly property real gripReach: 10

    function freezeRegion() {
        const x = root.regionX, y = root.regionY, w = root.regionWidth, h = root.regionHeight;
        root.regionX = x; root.regionY = y; root.regionWidth = w; root.regionHeight = h;
        root.adjusting = true;
    }
    function startNewSelection() {
        root.adjusting = false;
        root.adjustGrip = "";
        root.regionWidth = Qt.binding(() => Math.abs(root.draggingX - root.dragStartX));
        root.regionHeight = Qt.binding(() => Math.abs(root.draggingY - root.dragStartY));
        root.regionX = Qt.binding(() => Math.min(root.dragStartX, root.draggingX));
        root.regionY = Qt.binding(() => Math.min(root.dragStartY, root.draggingY));
    }
    function gripAt(x, y) {
        const m = root.gripReach;
        const l = root.regionX, t = root.regionY, r = l + root.regionWidth, b = t + root.regionHeight;
        if (x < l - m || x > r + m || y < t - m || y > b + m) return "";
        const v = Math.abs(y - t) <= m ? "n" : (Math.abs(y - b) <= m ? "s" : "");
        const h = Math.abs(x - l) <= m ? "w" : (Math.abs(x - r) <= m ? "e" : "");
        if (v || h) return v + h;
        return "move";
    }
    function cursorForGrip(g) {
        switch (g) {
            case "n": case "s": return Qt.SizeVerCursor;
            case "e": case "w": return Qt.SizeHorCursor;
            case "nw": case "se": return Qt.SizeFDiagCursor;
            case "ne": case "sw": return Qt.SizeBDiagCursor;
            case "move": return root.adjustGrip === "move" ? Qt.ClosedHandCursor : Qt.OpenHandCursor;
        }
        return Qt.CrossCursor;
    }
    function setRegion(l, t, r, b) {
        const minSize = 8;
        const sw = root.screen.width, sh = root.screen.height;
        l = Math.max(0, Math.min(l, sw - minSize)); t = Math.max(0, Math.min(t, sh - minSize));
        r = Math.max(l + minSize, Math.min(r, sw)); b = Math.max(t + minSize, Math.min(b, sh));
        root.regionX = l; root.regionY = t; root.regionWidth = r - l; root.regionHeight = b - t;
    }
    function dragGrip(mx, my) {
        const s = root.adjustStart;
        if (!s) return;
        const dx = mx - s.x, dy = my - s.y;
        let l = s.l, t = s.t, r = s.r, b = s.b;
        if (root.adjustGrip === "move") {
            const ddx = Math.max(-l, Math.min(dx, root.screen.width - r));
            const ddy = Math.max(-t, Math.min(dy, root.screen.height - b));
            l += ddx; r += ddx; t += ddy; b += ddy;
        } else {
            if (root.adjustGrip.includes("w")) l = Math.min(l + dx, r - 8);
            if (root.adjustGrip.includes("e")) r = Math.max(r + dx, l + 8);
            if (root.adjustGrip.includes("n")) t = Math.min(t + dy, b - 8);
            if (root.adjustGrip.includes("s")) b = Math.max(b + dy, t + 8);
        }
        root.setRegion(l, t, r, b);
    }
    function nudge(dx, dy, resize) {
        const l = root.regionX, t = root.regionY, r = l + root.regionWidth, b = t + root.regionHeight;
        if (resize) root.setRegion(l, t, r + dx, b + dy);
        else {
            const ddx = Math.max(-l, Math.min(dx, root.screen.width - r));
            const ddy = Math.max(-t, Math.min(dy, root.screen.height - b));
            root.setRegion(l + ddx, t + ddy, r + ddx, b + ddy);
        }
    }

    Component.onCompleted: {
        root.screenshotReady = false
        screenshotProc.running = true
    }

    Process {
        id: screenshotProc
        running: false
        // LowPan Shells: no KWin não há grim/screencopy; a imagem vem do org.kde.KWin.ScreenShot2.
        command: ["/usr/bin/bash", "-c", `/usr/bin/mkdir -p '${StringUtils.shellSingleQuoteEscape(root.screenshotDir)}' && `
            + (CompositorService.isKWin
                ? `'${StringUtils.shellSingleQuoteEscape(Quickshell.shellPath("scripts/lowpan-kwin-capture"))}' --screen '${StringUtils.shellSingleQuoteEscape(root.screen.name)}' '${StringUtils.shellSingleQuoteEscape(root.screenshotPath)}'`
                : `/usr/bin/grim -o '${StringUtils.shellSingleQuoteEscape(root.screen.name)}' '${StringUtils.shellSingleQuoteEscape(root.screenshotPath)}'`)]
        onExited: (exitCode, exitStatus) => {
            if (exitCode !== 0) {
                root.screenshotReady = false
                Quickshell.execDetached(["/usr/bin/notify-send", "Region search failed", CompositorService.isKWin ? "KWin did not return the screen image" : "grim failed to capture the screen" , "-a", "Region Selector", "-t", "4000"])
            } else {
                root.screenshotReady = true
            }
            if (root.enableContentRegions) imageDetectionProcess.running = true;
            root.preparationDone = !checkRecordingProc.running;
        }
    }
    property bool isRecording: root.action === RegionSelection.SnipAction.Record || root.action === RegionSelection.SnipAction.RecordWithSound
    property bool recordingShouldStop: false
    Process {
        id: checkRecordingProc
        running: isRecording
        command: ["/usr/bin/pidof", "wf-recorder", "gpu-screen-recorder"] // LowPan Shells: gravador do KWin
        onExited: (exitCode, exitStatus) => {
            root.preparationDone = !screenshotProc.running
            root.recordingShouldStop = (exitCode === 0);
        }
    }
    property bool preparationDone: false
    onPreparationDoneChanged: {
        if (!preparationDone) return;
        if (root.isRecording && root.recordingShouldStop) {
            Quickshell.execDetached([Directories.recordScriptPath, "--stop"]);
            root.dismiss();
            return;
        }
        Qt.callLater(() => { root.visible = true; });
    }

    Process {
        id: imageDetectionProcess
        command: ["/usr/bin/bash", "-c", `${Directories.scriptsPath}/images/find-regions-venv.sh ` 
            + `--image '${StringUtils.shellSingleQuoteEscape(root.screenshotPath)}' ` 
            + `--max-width ${Math.round(root.screen.width * root.falsePositivePreventionRatio)} ` 
            + `--max-height ${Math.round(root.screen.height * root.falsePositivePreventionRatio)} `]
        stdout: StdioCollector {
            id: imageDimensionCollector
            onStreamFinished: {
                try {
                    const text = imageDimensionCollector.text.trim()
                    if (text) {
                        imageRegions = RegionFunctions.filterImageRegions(
                            JSON.parse(text),
                            root.windowRegions
                        );
                    }
                } catch (e) {
                    imageRegions = []
                }
            }
        }
    }

    function snip() {
        if (root.regionWidth <= 0 || root.regionHeight <= 0) {
            root.dismiss();
            return;
        }

        root.regionX = Math.max(0, Math.min(root.regionX, root.screen.width - root.regionWidth));
        root.regionY = Math.max(0, Math.min(root.regionY, root.screen.height - root.regionHeight));
        root.regionWidth = Math.max(0, Math.min(root.regionWidth, root.screen.width - root.regionX));
        root.regionHeight = Math.max(0, Math.min(root.regionHeight, root.screen.height - root.regionY));

        // Honor the toolbar's explicit action. Right-click while in plain
        // screenshot (Copy) mode stays a shortcut to annotate instead.
        if (root.action === RegionSelection.SnipAction.Copy && root.mouseButton === Qt.RightButton) {
            root.action = RegionSelection.SnipAction.Edit;
        }

        const rx = Math.round(root.regionX * root.monitorScale);
        const ry = Math.round(root.regionY * root.monitorScale);
        const rw = Math.round(root.regionWidth * root.monitorScale);
        const rh = Math.round(root.regionHeight * root.monitorScale);
        const cropBase = `magick '${StringUtils.shellSingleQuoteEscape(root.screenshotPath)}' `
            + `-crop ${rw}x${rh}+${rx}+${ry}`
        const cropToStdout = `${cropBase} -`
        const cropInPlace = `${cropBase} '${StringUtils.shellSingleQuoteEscape(root.screenshotPath)}'`
        const cleanup = `/usr/bin/rm '${StringUtils.shellSingleQuoteEscape(root.screenshotPath)}'`
        // LowPan Shells: no KWin a região vai para o gpu-screen-recorder em coordenadas globais (pixels físicos).
        const slurpRegion = CompositorService.isKWin
            ? `${Math.round(root.screen.x * root.monitorScale) + rx},${Math.round(root.screen.y * root.monitorScale) + ry} ${rw}x${rh}`
            : `${rx},${ry} ${rw}x${rh}`
        const screenshotSaveDir = StringUtils.shellSingleQuoteEscape(Directories.screenshotsPath)
        const uploadAndGetUrl = (filePath) => {
            const escaped = StringUtils.shellSingleQuoteEscape(filePath)
            const primary = `/usr/bin/curl -s --max-time 15 -F reqtype=fileupload -F time=1h -F fileToUpload=@'${escaped}' '${root.fileUploadApiEndpoint}'`
            const fallback1 = `/usr/bin/curl -s --max-time 15 -F reqtype=fileupload -F fileToUpload=@'${escaped}' '${root.fileUploadApiFallback}'`
            const fallback2 = `/usr/bin/curl -sf --max-time 10 -F file=@'${escaped}' '${root.fileUploadApiFallback2}'`
            // Try primary, then fallback1, then fallback2 if all fail or return empty/non-URL response
            return `url=$(${primary} 2>/dev/null); if [[ -z "$url" || "$url" != http* ]]; then url=$(${fallback1}); fi; if [[ -z "$url" || "$url" != http* ]]; then url=$(${fallback2}); fi; echo "$url"`
        }
        const annotationCommand = `${(Config.options?.regionSelector?.annotation?.useSatty ?? false) ? "satty" : "swappy"} -f -`;
        const clipboardCopy = StringUtils.shellSingleQuoteEscape(Quickshell.shellPath("scripts/clipboard-copy.sh"));
        switch (root.action) {
            case RegionSelection.SnipAction.Copy: {
                // LowPan Shells: com a prévia ligada, o fim imprime o caminho e a prévia (GlobalStates) aparece
                const fim = GlobalStates.capturePreviewEnabled
                    ? `printf '%s\\n' "$_ss"`
                    : `/usr/bin/notify-send "Screenshot copied" "${rw}x${rh} saved to $_ss" -a "Screenshot" -i camera-photo -t 3000`;
                const comando = `_dir='${StringUtils.shellSingleQuoteEscape(GlobalStates.captureSaveDir())}' && mkdir -p "$_dir" && _ss="$_dir/$(date +'${StringUtils.shellSingleQuoteEscape(root.screenshotNameFormat)}').png" && ${cropToStdout} | tee "$_ss" | '${clipboardCopy}' && printf '%s' "$_ss" | '${clipboardCopy}' --primary && ${cleanup} && ${fim}`;
                GlobalStates.runCapture(comando, root.screen.name);
                root.dismiss();
                return;
            }
            case RegionSelection.SnipAction.Edit:
                if (Config.options?.regionSelector?.annotation?.useNativeEditor ?? true) {
                    editCropProc.editFile = `${root.screenshotDir}/edit-${root.screen.name}.png`;
                    editCropProc.editScreenName = root.screen.name;
                    editCropProc.command = ["/usr/bin/bash", "-c", `${cropBase} '${StringUtils.shellSingleQuoteEscape(editCropProc.editFile)}' && ${cleanup}`];
                    editCropProc.running = true;
                    return; // editCropProc.onExited opens the native editor and dismisses
                }
                snipProc.command = ["/usr/bin/bash", "-c", `${cropToStdout} | ${annotationCommand} && ${cleanup}`]
                break;
            case RegionSelection.SnipAction.Search:
                snipProc.command = ["/usr/bin/bash", "-c", `${cropInPlace} && uploaded_url="$(${uploadAndGetUrl(root.screenshotPath)})"; if [[ -n "$uploaded_url" && "$uploaded_url" == http* ]]; then /usr/bin/xdg-open "${root.effectiveImageSearchEngineBaseUrl}$uploaded_url"; else /usr/bin/notify-send "Image search failed" "Could not upload the image for reverse search" -a "Image Search" -i image; fi; ${cleanup}`]
                break;
            case RegionSelection.SnipAction.CharRecognition: {
                const ocrLanguage = String(Config.options?.regionSelector?.ocrLanguage ?? "auto");
                const ocrRunner = StringUtils.shellSingleQuoteEscape(Quickshell.shellPath("scripts/ocr-runner.sh"));
                const japaneseLookup = Config.options?.regionSelector?.japaneseLookup?.enabled ?? true;
                if (japaneseLookup && (ocrLanguage === "jpn" || ocrLanguage === "jpn_vert" || ocrLanguage.startsWith("jpn+"))) {
                    japaneseOcrProc.lookupX = root.regionX;
                    japaneseOcrProc.lookupY = root.regionY;
                    japaneseOcrProc.lookupWidth = root.regionWidth;
                    japaneseOcrProc.lookupHeight = root.regionHeight;
                    japaneseOcrProc.command = ["/usr/bin/bash", "-c", `${cropInPlace} && '${ocrRunner}' '${StringUtils.shellSingleQuoteEscape(root.screenshotPath)}' '${StringUtils.shellSingleQuoteEscape(ocrLanguage)}'; _ocr_status=$?; ${cleanup}; exit $_ocr_status`];
                    root.visible = false;
                    japaneseOcrProc.running = true;
                    return;
                }
                snipProc.command = ["/usr/bin/bash", "-c", `${cropInPlace} && { '${ocrRunner}' '${StringUtils.shellSingleQuoteEscape(root.screenshotPath)}' '${StringUtils.shellSingleQuoteEscape(ocrLanguage)}' | tee >('${clipboardCopy}' --primary) | '${clipboardCopy}'; _ocr_status=\${PIPESTATUS[0]}; ${cleanup}; if (( _ocr_status == 0 )); then /usr/bin/notify-send "Text recognized" "OCR text copied to clipboard" -a "OCR" -i edit-find -t 3000; else /usr/bin/notify-send "OCR failed" "The selected OCR language is unavailable or recognition failed" -a "OCR" -i dialog-error -t 4000; exit \$_ocr_status; fi; }`];
                break;
            }
            case RegionSelection.SnipAction.Record:
                snipProc.command = ["/usr/bin/bash", "-c", `${Directories.recordScriptPath} --region '${slurpRegion}'`]
                break;
            case RegionSelection.SnipAction.RecordWithSound:
                snipProc.command = ["/usr/bin/bash", "-c", `${Directories.recordScriptPath} --region '${slurpRegion}' --sound`]
                break;
            default:
                root.dismiss();
                return;
        }

        // Image post-processing
        snipProc.startDetached();
        if (root.action === RegionSelection.SnipAction.Record
                || root.action === RegionSelection.SnipAction.RecordWithSound)
            RecorderStatus.scheduleQuickCheck();
        root.dismiss();
    }

    // Capture the whole screen with the current action (no region drawing).
    function snipFullscreen() {
        root.dragStartX = 0;
        root.dragStartY = 0;
        root.draggingX = root.screen.width;
        root.draggingY = root.screen.height;
        root.snip();
    }

    Process {
        id: snipProc
    }

    Process {
        id: japaneseOcrProc
        property real lookupX: 0
        property real lookupY: 0
        property real lookupWidth: 0
        property real lookupHeight: 0
        property string recognizedText: ""
        stdout: StdioCollector {
            id: japaneseOcrOut
            onStreamFinished: {
                const recognized = (japaneseOcrOut.text ?? "").trim();
                japaneseOcrProc.recognizedText = recognized;
                if (recognized.length > 0) {
                    const clipboardCopy = Quickshell.shellPath("scripts/clipboard-copy.sh");
                    Quickshell.execDetached([clipboardCopy, recognized]);
                    Quickshell.execDetached([clipboardCopy, "--primary", recognized]);
                    JapaneseDictionary.lookupText(recognized, root.screen.name, japaneseOcrProc.lookupX, japaneseOcrProc.lookupY, japaneseOcrProc.lookupWidth, japaneseOcrProc.lookupHeight);
                }
            }
        }
        stderr: StdioCollector { id: japaneseOcrErr }
        onExited: (exitCode) => {
            if (exitCode === 0 && japaneseOcrProc.recognizedText.length > 0) {
                Quickshell.execDetached(["notify-send", "Japanese OCR", "Text recognized; opening dictionary", "-a", "iNiR", "-t", "1800"]);
            } else if (exitCode === 0) {
                Quickshell.execDetached(["notify-send", "OCR", "No text was recognized in the selected region", "-a", "iNiR", "-t", "3500"]);
            } else {
                const detail = (japaneseOcrErr.text ?? "").trim();
                const message = detail.length > 0 ? detail : Translation.tr("Japanese text recognition failed");
                Quickshell.execDetached(["notify-send", "OCR failed", message, "-a", "iNiR", "-t", "5000"]);
            }
            root.dismiss();
        }
    }

    // Crops the selected region to a temp file for the native annotation editor,
    // then opens it. Lives until exit (we dismiss only after it fires).
    Process {
        id: editCropProc
        property string editFile: ""
        property string editScreenName: ""
        onExited: (exitCode, exitStatus) => {
            if (exitCode === 0) {
                GlobalStates.annotationEditorPath = editCropProc.editFile;
                GlobalStates.annotationEditorScreenName = editCropProc.editScreenName;
                GlobalStates.annotationEditorOpen = true;
            } else {
                Quickshell.execDetached(["/usr/bin/notify-send", "Edit failed", "Could not prepare the region for editing", "-a", "Screenshot", "-t", "3000"]);
            }
            root.dismiss();
        }
    }

    Rectangle {
        anchors.fill: parent
        color: "transparent"

        Image {
            anchors.fill: parent
            source: root.visible && root.screenshotReady ? `file://${root.screenshotPath}` : ""
            fillMode: Image.PreserveAspectFit
            cache: false
        }

        focus: root.visible
        Keys.onPressed: (event) => { // Esc to close
            if (event.key === Qt.Key_Escape) {
                root.dismiss();
            } else if (root.adjusting && (event.key === Qt.Key_Return || event.key === Qt.Key_Enter)) {
                root.snip();
                event.accepted = true;
            } else if (root.adjusting && [Qt.Key_Left, Qt.Key_Right, Qt.Key_Up, Qt.Key_Down].includes(event.key)) {
                const passo = (event.modifiers & Qt.ShiftModifier) ? 10 : 1;
                const dx = event.key === Qt.Key_Left ? -passo : (event.key === Qt.Key_Right ? passo : 0);
                const dy = event.key === Qt.Key_Up ? -passo : (event.key === Qt.Key_Down ? passo : 0);
                root.nudge(dx, dy, (event.modifiers & Qt.ControlModifier) !== 0);
                event.accepted = true;
            }
        }

        MouseArea {
            id: mouseArea
            anchors.fill: parent
            cursorShape: root.adjusting ? root.cursorForGrip(root.adjustGrip || root.gripAt(mouseX, mouseY)) : Qt.CrossCursor
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            hoverEnabled: true

            onDoubleClicked: (mouse) => {
                if (root.adjusting && root.gripAt(mouse.x, mouse.y) === "move") root.snip();
            }

            // Controls
            onPressed: (mouse) => {
                if (root.adjusting) {
                    const g = root.gripAt(mouse.x, mouse.y);
                    if (g && mouse.button === Qt.LeftButton) {
                        root.adjustGrip = g;
                        root.adjustStart = { x: mouse.x, y: mouse.y, l: root.regionX, t: root.regionY,
                                             r: root.regionX + root.regionWidth, b: root.regionY + root.regionHeight };
                        return;
                    }
                    root.startNewSelection(); // clicou fora: novo recorte
                }
                root.dragStartX = mouse.x;
                root.dragStartY = mouse.y;
                root.draggingX = mouse.x;
                root.draggingY = mouse.y;
                root.dragging = true;
                root.mouseButton = mouse.button;
            }
            onReleased: (mouse) => {
                if (root.adjustGrip !== "") {
                    root.adjustGrip = "";
                    root.adjustStart = null;
                    return;
                }
                root.dragging = false;
                // Detect if it was a click -> Try to select targeted region
                if (root.draggingX === root.dragStartX && root.draggingY === root.dragStartY) {
                    if (root.targetedRegionValid()) {
                        root.setRegionToTargeted();
                    }
                }
                // Circle dragging?
                else if (root.selectionMode === RegionSelection.SelectionMode.Circle) {
                    const padding = (Config.options?.regionSelector?.circle?.padding ?? 10) + (Config.options?.regionSelector?.circle?.strokeWidth ?? 2) / 2;
                    const dragPoints = (root.points.length > 0) ? root.points : [{ x: mouseArea.mouseX, y: mouseArea.mouseY }];
                    const maxX = Math.max(...dragPoints.map(p => p.x));
                    const minX = Math.min(...dragPoints.map(p => p.x));
                    const maxY = Math.max(...dragPoints.map(p => p.y));
                    const minY = Math.min(...dragPoints.map(p => p.y));
                    root.regionX = minX - padding;
                    root.regionY = minY - padding;
                    root.regionWidth = maxX - minX + padding * 2;
                    root.regionHeight = maxY - minY + padding * 2;
                }
                if (root.adjustEnabled && root.selectionMode === RegionSelection.SelectionMode.RectCorners
                        && root.regionWidth > 2 && root.regionHeight > 2) {
                    // botão direito no modo Captura = Editar (como no capturar direto)
                    if (root.action === RegionSelection.SnipAction.Copy && root.mouseButton === Qt.RightButton)
                        root.action = RegionSelection.SnipAction.Edit;
                    root.freezeRegion();
                    return;
                }
                root.snip();
            }
            onPositionChanged: (mouse) => {
                if (root.adjustGrip !== "") {
                    root.dragGrip(mouse.x, mouse.y);
                    return;
                }
                if (root.adjusting) return;
                root.updateTargetedRegion(mouse.x, mouse.y);
                if (!root.dragging) return;
                root.draggingX = mouse.x;
                root.draggingY = mouse.y;
                root.dragDiffX = mouse.x - root.dragStartX;
                root.dragDiffY = mouse.y - root.dragStartY;
                root.points.push({ x: mouse.x, y: mouse.y });
            }
            
            Loader {
                z: 2
                anchors.fill: parent
                active: root.selectionMode === RegionSelection.SelectionMode.RectCorners
                sourceComponent: RectCornersSelectionDetails {
                    adjusting: root.adjusting
                    regionX: root.regionX
                    regionY: root.regionY
                    regionWidth: root.regionWidth
                    regionHeight: root.regionHeight
                    mouseX: mouseArea.mouseX
                    mouseY: mouseArea.mouseY
                    color: root.selectionBorderColor
                    overlayColor: root.overlayColor
                }
            }

            Loader {
                z: 2
                anchors.fill: parent
                active: root.selectionMode === RegionSelection.SelectionMode.Circle
                sourceComponent: CircleSelectionDetails {
                    color: root.selectionBorderColor
                    overlayColor: root.overlayColor
                    points: root.points
                }
            }

            // LowPan Shells: confirmar/cancelar o recorte em ajuste (abaixo dele; sem espaço, acima; senão por dentro)
            IrisSurface {
                id: adjustPill
                z: 9000
                visible: root.adjusting && root.adjustGrip === ""
                raised: true
                radius: height / 2
                readonly property real d: IrisStyle.density
                readonly property real gap: 12
                readonly property real reservedBottom: regionSelectionControls.height + regionSelectionControls.restBottomMargin + 8
                implicitWidth: pillRow.implicitWidth + Math.round(12 * d)
                implicitHeight: Math.round(40 * d)
                x: Math.max(8, Math.min(root.regionX + root.regionWidth / 2 - width / 2, root.screen.width - width - 8))
                y: {
                    const below = root.regionY + root.regionHeight + gap;
                    if (below + height <= root.screen.height - reservedBottom) return below;
                    const above = root.regionY - gap - height;
                    if (above >= 8) return above;
                    return root.regionY + root.regionHeight - height - gap;
                }

                component PillButton: MouseArea {
                    id: pb
                    property string icon
                    property string label: ""
                    property bool primary: false
                    width: pbRow.implicitWidth + Math.round((label ? 22 : 14) * adjustPill.d)
                    height: adjustPill.height - 8
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    Accessible.role: Accessible.Button
                    Accessible.name: pb.label || pb.icon
                    Rectangle {
                        anchors.fill: parent
                        radius: height / 2
                        color: pb.primary ? (pb.containsMouse ? IrisStyle.fillActive : IrisStyle.fillQuiet)
                                          : (pb.containsMouse ? IrisStyle.fillQuiet : "transparent")
                    }
                    Row {
                        id: pbRow
                        anchors.centerIn: parent
                        spacing: Math.round(6 * adjustPill.d)
                        MaterialSymbol {
                            anchors.verticalCenter: parent.verticalCenter
                            text: pb.icon
                            iconSize: Math.round(18 * adjustPill.d)
                            color: pb.primary ? IrisStyle.text : IrisStyle.subtext
                        }
                        IrisText {
                            visible: pb.label.length > 0
                            anchors.verticalCenter: parent.verticalCenter
                            text: pb.label
                            font.pixelSize: IrisStyle.typeLabel
                            font.weight: Font.DemiBold
                            color: IrisStyle.text
                        }
                    }
                }

                Row {
                    id: pillRow
                    anchors.centerIn: parent
                    spacing: Math.round(4 * adjustPill.d)
                    PillButton {
                        icon: "check"
                        label: root.isRecording ? Translation.tr("Record") : Translation.tr("Capture")
                        primary: true
                        onClicked: root.snip()
                    }
                    PillButton {
                        icon: "close"
                        onClicked: root.dismiss()
                    }
                }
            }

            // Window regions
            Repeater {
                model: ScriptModel {
                    values: root.enableWindowRegions ? root.windowRegions : []
                }
                delegate: TargetRegion {
                    z: 2
                    required property var modelData
                    clientDimensions: modelData
                    showIcon: true
                    targeted: !root.draggedAway && !root.adjusting && root.regionMatchesTarget(modelData)

                    opacity: (root.draggedAway || root.adjusting) ? 0 : root.targetRegionOpacity
                    borderColor: root.windowBorderColor
                    fillColor: targeted ? root.windowFillColor : "transparent"
                    text: `${modelData.class}`
                    radius: Appearance.rounding.windowRounding
                }
            }

            // Layer regions
            Repeater {
                model: ScriptModel {
                    values: root.enableLayerRegions ? root.layerRegions : []
                }
                delegate: TargetRegion {
                    z: 3
                    required property var modelData
                    clientDimensions: modelData
                    targeted: !root.draggedAway && root.regionMatchesTarget(modelData)

                    opacity: root.draggedAway ? 0 : root.targetRegionOpacity
                    borderColor: root.windowBorderColor
                    fillColor: targeted ? root.windowFillColor : "transparent"
                    text: `${modelData.namespace}`
                    radius: Appearance.rounding.windowRounding
                }
            }

            // Content regions
            Repeater {
                model: ScriptModel {
                    values: root.enableContentRegions ? root.imageRegions : []
                }
                delegate: TargetRegion {
                    z: 4
                    required property var modelData
                    clientDimensions: modelData
                    targeted: !root.draggedAway && !root.adjusting && root.regionMatchesTarget(modelData)

                    opacity: (root.draggedAway || root.adjusting) ? 0 : root.contentRegionOpacity
                    borderColor: root.imageBorderColor
                    fillColor: targeted ? root.imageFillColor : "transparent"
                    text: Translation.tr("Content region")
                }
            }

            // Controls
            Item {
                id: regionSelectionControls
                z: 9999
                implicitWidth: controlsLoader.implicitWidth
                implicitHeight: controlsLoader.implicitHeight
                opacity: 0
                
                // Position: material and iRiS = bottom center
                readonly property real restBottomMargin: 8 + (root.shellInsets.bottom ?? 0)

                anchors {
                    horizontalCenter: parent.horizontalCenter
                    top: undefined
                    bottom: parent.bottom
                    topMargin: 0
                    bottomMargin: -height
                }

                Connections {
                    target: root
                    function onVisibleChanged() {
                        if (!visible) return;
                        regionSelectionControls.anchors.bottomMargin = regionSelectionControls.restBottomMargin;
                        regionSelectionControls.opacity = 1;
                    }
                }
                onRestBottomMarginChanged: {
                    if (root.visible)
                        regionSelectionControls.anchors.bottomMargin = regionSelectionControls.restBottomMargin;
                }
                Behavior on opacity {
                    animation: NumberAnimation { duration: Appearance.animation.elementMoveFast.duration; easing.type: Appearance.animation.elementMoveFast.type; easing.bezierCurve: Appearance.animation.elementMoveFast.bezierCurve }
                }
                Behavior on anchors.topMargin {
                    animation: NumberAnimation { duration: Appearance.animation.elementMove.duration; easing.type: Appearance.animation.elementMove.type; easing.bezierCurve: Appearance.animation.elementMove.bezierCurve }
                }
                Behavior on anchors.bottomMargin {
                    animation: NumberAnimation { duration: Appearance.animation.elementMove.duration; easing.type: Appearance.animation.elementMove.type; easing.bezierCurve: Appearance.animation.elementMove.bezierCurve }
                }

                Loader {
                    id: controlsLoader
                    sourceComponent: irisControls
                }

                Component {
                    id: irisControls
                    IrisRegion.IrisOptionsToolbar {
                        action: root.action
                        selectionMode: root.selectionMode
                        onActionChanged: root.action = action
                        onSelectionModeChanged: root.selectionMode = selectionMode
                        onDismiss: root.dismiss()
                        onFullscreenRequested: root.snipFullscreen()
                        onColorPickerRequested: {
                            root.dismiss();
                            ShellExec.execDetachedArgs(["/usr/bin/bash", "-c", "sleep 0.3; /usr/bin/hyprpicker -a"], "Pick color");
                        }
                    }
                }
            }

        }
    }
}
