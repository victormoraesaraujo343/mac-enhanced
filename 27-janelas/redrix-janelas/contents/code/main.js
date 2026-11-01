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

// folhas: um diálogo modal fica encostado no topo da janela-mãe (abaixo da barra de título),
// centralizado nela, e acompanha a mãe quando ela anda — como as folhas do Mac, que não se soltam.
function posicao(w) {
    const mae = w.transientFor;
    const titulo = mae.clientGeometry.y - mae.frameGeometry.y;
    const g = w.frameGeometry;
    return { x: Math.round(mae.frameGeometry.x + (mae.frameGeometry.width - g.width) / 2),
             y: Math.round(mae.frameGeometry.y + titulo) };
}
function encaixar(w) {
    if (!w.transientFor) return;
    const p = posicao(w), g = w.frameGeometry;
    if (Math.abs(g.x - p.x) > 1 || Math.abs(g.y - p.y) > 1) w.frameGeometry = { x: p.x, y: p.y, width: g.width, height: g.height };
}
function folha(w) {
    if (!w || !w.modal || !w.transient || !w.transientFor || w.specialWindow) return;
    const mae = w.transientFor;
    if (!deApp(mae) || mae.fullScreen) return;
    const ajustar = () => encaixar(w);
    w.frameGeometryChanged.connect(ajustar);
    mae.frameGeometryChanged.connect(ajustar);
    w.closed.connect(() => { try { mae.frameGeometryChanged.disconnect(ajustar); } catch (e) {} });
    ajustar();
}
workspace.windowAdded.connect(folha);
