/*
    LowPan Shells (2026-11-29): cópia do efeito "dialogparent" do KWin 6.8 (Diálogo de origem) com uma correção,
    instalada em ~/.local/share/kwin/effects/dialogparent (mesmo Id: substitui o do sistema).
    Problema: o escurecimento da janela-mãe só era desfeito pela lista mainWindows() do diálogo NA HORA de fechar.
    O seletor de arquivos do Nautilus (portal, mãe de outro app via xdg-foreign) solta o vínculo antes de fechar →
    lista vazia → o Firefox ficava escuro para sempre. Agora o diálogo guarda as mães que escureceu, e depois de
    qualquer janela fechar (ou perder a modalidade) toda mãe escurecida sem diálogo modal (findModal() nulo) clareia.
    Marcas "LowPan" no código. Original: /usr/share/kwin/effects/dialogparent/contents/code/main.js.
*/
/*
    KWin - the KDE window manager
    This file is part of the KDE project.

    SPDX-FileCopyrightText: 2013 Martin Gräßlin <mgraesslin@kde.org>
    SPDX-FileCopyrightText: 2018 Vlad Zahorodnii <vlad.zahorodnii@kde.org>

    SPDX-License-Identifier: GPL-2.0-or-later
*/
/*global effect, effects, animate, cancel, set, animationTime, Effect, QEasingCurve */
/*jslint continue: true */
var dialogParentEffect = {
    duration: animationTime(300),
    windowAdded: function (window) {
        "use strict";
        window.minimizedChanged.connect(() => {
            if (window.minimized) {
                dialogParentEffect.cancelAnimationInstant(window);
            } else {
                dialogParentEffect.restartAnimation(window);
            }
        });
        window.windowModalityChanged.connect(dialogParentEffect.windowModalityChanged);
        window.windowDesktopsChanged.connect(dialogParentEffect.cancelAnimationInstant);
        window.windowDesktopsChanged.connect(dialogParentEffect.restartAnimation);

        if (window.modal) {
            dialogParentEffect.dialogGotModality(window);
        }
    },
    dialogGotModality: function (window) {
        "use strict";
        var mainWindows = window.mainWindows();
        // LowPan: lembra quem foi escurecido, para clarear mesmo se o vínculo sumir antes do fechar
        window.lpMaes = mainWindows;
        for (var i = 0; i < mainWindows.length; ++i) {
            dialogParentEffect.startAnimation(mainWindows[i]);
        }
    },
    startAnimation: function (window) {
        "use strict";
        if (window.visible === false) {
            return;
        }
        if (window.dialogParentAnimation) {
            if (redirect(window.dialogParentAnimation, Effect.Forward)) {
                return;
            }
            cancel(window.dialogParentAnimation);
        }
        window.lpEscura = true; // LowPan
        window.dialogParentAnimation = set({
            window: window,
            duration: dialogParentEffect.duration,
            keepAlive: false,
            animations: [{
                type: Effect.Saturation,
                to: 0.4
            }, {
                type: Effect.Brightness,
                to: 0.6
            }]
        });
    },
    windowClosed: function (window) {
        "use strict";
        if (window.modal || window.lpMaes) {
            dialogParentEffect.dialogLostModality(window);
        }
        dialogParentEffect.lpClarearOrfas();
    },
    // LowPan: mães escurecidas que não têm mais diálogo modal (o vínculo se desfez antes do fechar)
    lpClarearOrfas: function () {
        "use strict";
        const windows = effects.stackingOrder;
        for (const w of windows) {
            try {
                if (w.lpEscura && w.findModal() === null) {
                    dialogParentEffect.cancelAnimationSmooth(w);
                }
            } catch (e) {
            }
        }
    },
    dialogLostModality: function (window) {
        "use strict";
        var mainWindows = window.mainWindows();
        // LowPan: + as mães guardadas no escurecer (mainWindows() pode chegar vazia)
        var maes = window.lpMaes || [];
        delete window.lpMaes;
        for (var j = 0; j < maes.length; ++j) {
            if (mainWindows.indexOf(maes[j]) < 0) {
                mainWindows.push(maes[j]);
            }
        }
        for (var i = 0; i < mainWindows.length; ++i) {
            try {
                dialogParentEffect.cancelAnimationSmooth(mainWindows[i]);
            } catch (e) {
            }
        }
    },
    cancelAnimationInstant: function (window) {
        "use strict";
        window.lpEscura = false; // LowPan
        if (window.dialogParentAnimation) {
            cancel(window.dialogParentAnimation);
            delete window.dialogParentAnimation;
        }
    },
    cancelAnimationSmooth: function (window) {
        "use strict";
        window.lpEscura = false; // LowPan
        if (!window.dialogParentAnimation) {
            return;
        }
        if (redirect(window.dialogParentAnimation, Effect.Backward)) {
            return;
        }
        cancel(window.dialogParentAnimation);
        delete window.dialogParentAnimation; // LowPan: o original apagava "dialogParentEffect" (nome errado)
    },
    desktopChanged: function (oldDesktop, newDesktop, withWindow, screen) {
        "use strict";
        // If there is an active full screen effect, then try smoothly dim/brighten
        // the main windows. Keep in mind that in order for this to work properly, this
        // effect has to come after the full screen effect in the effect chain,
        // otherwise this slot will be invoked before the full screen effect can mark
        // itself as a full screen effect.
        if (dialogParentEffect.globallyInhibited()) {
            return;
        }

        const windows = effects.stackingOrder;
        for (const window of windows) {
            if (window.screen !== screen) {
                continue;
            }
            dialogParentEffect.cancelAnimationInstant(window);
            dialogParentEffect.restartAnimation(window);
        }
    },
    windowModalityChanged: function (window) {
        "use strict";
        dialogParentEffect.refreshWindowEffect(window);
    },
    restartAnimation: function (window) {
        "use strict";
        if (window === null || window.findModal() === null) {
            return;
        }
        dialogParentEffect.startAnimation(window);
        if (window.dialogParentAnimation) {
            complete(window.dialogParentAnimation);
        }
    },
    activeFullScreenOrColorPickerChanged: function () {
        "use strict";
        const windows = effects.stackingOrder;
        for (const window of windows) {
            dialogParentEffect.refreshWindowEffect(window);
        }
    },
    globallyInhibited: function () {
        return effects.hasActiveFullScreenEffect || effects.colorPickerActive;
    },
    refreshWindowEffect: function (window) {
        if (dialogParentEffect.globallyInhibited() || !window.modal) {
            dialogParentEffect.dialogLostModality(window);
            dialogParentEffect.lpClarearOrfas(); // LowPan
        } else {
            dialogParentEffect.dialogGotModality(window);
        }
    },
    init: function () {
        "use strict";
        var i, windows;
        effects.windowAdded.connect(dialogParentEffect.windowAdded);
        effects.windowClosed.connect(dialogParentEffect.windowClosed);
        effects.desktopChanged.connect(dialogParentEffect.desktopChanged);
        effects.activeFullScreenEffectChanged.connect(
            dialogParentEffect.activeFullScreenOrColorPickerChanged);
        effects.colorPickerActiveChanged.connect(
            dialogParentEffect.activeFullScreenOrColorPickerChanged);

        windows = effects.stackingOrder;
        for (i = 0; i < windows.length; i += 1) {
            dialogParentEffect.windowAdded(windows[i]);
        }
    }
};
dialogParentEffect.init();
