// Janelas com os atalhos do macOS (⌘ = tecla Pesquisa/Meta):
//   ⌘W fecha a janela · ⌘Q encerra o app (todas as janelas dele) · ⌘M minimiza
//   ⌘H oculta o app · ⌥⌘H oculta os outros apps
// e diálogos modais como as folhas do Mac: presos ao topo da janela-mãe, centralizados nela.
const deApp = w => w && w.normalWindow && !w.skipTaskbar;
const doMesmoApp = w => workspace.windowList().filter(o => deApp(o) && o.resourceClass === w.resourceClass);

registerShortcut("Redrix: fechar janela", "Fechar janela (⌘W)", "Meta+W", () => {
    const w = workspace.activeWindow;
    if (w && w.closeable) w.closeWindow();
});
registerShortcut("Redrix: encerrar app", "Encerrar app (⌘Q)", "Meta+Q", () => {
    const w = workspace.activeWindow;
    if (deApp(w)) doMesmoApp(w).forEach(o => o.closeWindow());
});
registerShortcut("Redrix: minimizar", "Minimizar (⌘M)", "Meta+M", () => {
    const w = workspace.activeWindow;
    if (w && w.minimizable) w.minimized = true;
});
registerShortcut("Redrix: ocultar app", "Ocultar app (⌘H)", "Meta+H", () => {
    const w = workspace.activeWindow;
    if (deApp(w)) doMesmoApp(w).forEach(o => { if (o.minimizable) o.minimized = true; });
});
registerShortcut("Redrix: ocultar outros", "Ocultar os outros (⌥⌘H)", "Meta+Alt+H", () => {
    const w = workspace.activeWindow;
    if (!deApp(w)) return;
    workspace.windowList().forEach(o => { if (deApp(o) && o.resourceClass !== w.resourceClass && o.minimizable) o.minimized = true; });
});

// folhas: um diálogo modal de uma janela aparece encostado no topo dela (abaixo da barra de título)
function folha(w) {
    if (!w || !w.modal || !w.transient || !w.transientFor || w.specialWindow) return;
    const mae = w.transientFor;
    if (!deApp(mae) || mae.fullScreen) return;
    const titulo = mae.clientGeometry.y - mae.frameGeometry.y;     // altura da barra de título
    const g = w.frameGeometry;
    const x = Math.round(mae.frameGeometry.x + (mae.frameGeometry.width - g.width) / 2);
    const y = Math.round(mae.frameGeometry.y + titulo);
    w.frameGeometry = Qt.rect(x, y, g.width, g.height);
}
// o KWin posiciona o diálogo depois de criá-lo: a folha é aplicada quando ele é ativado (uma vez)
const postas = new Set();
workspace.windowActivated.connect(w => {
    if (!w || postas.has(w.internalId.toString())) return;
    if (w.modal && w.transient) { postas.add(w.internalId.toString()); folha(w); }
});
workspace.windowRemoved.connect(w => postas.delete(w.internalId.toString()));
