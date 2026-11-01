// App Exposé do Mac: mostra só as janelas do app da frente (efeito Window View do KWin).
// A ilha, o Dock e os menus contam como janelas para o KWin: ficam de fora (skipTaskbar).
const deApp = w => w.normalWindow && !w.skipTaskbar && !w.minimized;
let ativa = workspace.activeWindow;
if (!ativa || !deApp(ativa)) {
    const pilha = workspace.stackingOrder.filter(deApp);
    ativa = pilha.length ? pilha[pilha.length - 1] : null;
}
if (ativa) {
    const ids = workspace.windowList().filter(w => deApp(w) && w.resourceClass === ativa.resourceClass)
                                      .map(w => w.internalId.toString());
    callDBus("org.kde.KWin", "/org/kde/KWin/Effect/WindowView1", "org.kde.KWin.Effect.WindowView1", "activate", ids);
}
