// App Exposé do Mac: mostra só as janelas do app ativo (efeito Window View do KWin)
const ativa = workspace.activeWindow;
if (ativa) {
    const ids = workspace.windowList().filter(w => w.normalWindow && w.resourceClass === ativa.resourceClass)
                                      .map(w => w.internalId.toString());
    callDBus("org.kde.KWin", "/org/kde/KWin/Effect/WindowView1", "org.kde.KWin.Effect.WindowView1", "activate", ids);
}
