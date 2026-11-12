// Janelas com os atalhos do macOS (⌘ = tecla Pesquisa/Meta):
//   ⌘W fecha a janela · ⌘Q encerra o app (todas as janelas dele) · ⌘M minimiza
//   ⌘H oculta o app · ⌥⌘H oculta os outros apps
// e diálogos modais como as folhas do Mac: presos ao topo da janela-mãe, centralizados nela.
const deApp = w => w && w.normalWindow && !w.skipTaskbar;
const doMesmoApp = w => workspace.windowList().filter(o => deApp(o) && o.resourceClass === w.resourceClass);

// #35: o Dock fica na tela em foco (a da janela ativa; sem janela, a tela ativa do KWin). Avisa a
// cada ativação e quando a janela ativa muda de tela; o Dock ignora quando já está nela.
function avisarTelaDock() {
    const w = workspace.activeWindow;
    const o = deApp(w) ? w.output : workspace.activeScreen;
    if (o) callDBus("org.redrix.Dock", "/Hud", "org.redrix.Hud", "mostrar", "tela", 0, o.name);
}
let janelaVigiada = null;
workspace.windowActivated.connect(w => {
    if (janelaVigiada && !janelaVigiada.deleted) janelaVigiada.outputChanged.disconnect(avisarTelaDock);
    janelaVigiada = w;
    if (w) w.outputChanged.connect(avisarTelaDock);
    avisarTelaDock();
});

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

registerShortcut("Redrix: centralizar", "Centralizar janela", "", () => {
    const w = workspace.activeWindow;
    if (!deApp(w)) return;
    if (w.maximizable) w.setMaximize(false, false);
    const a = workspace.clientArea(KWin.PlacementArea, w), g = w.frameGeometry;
    const largura = Math.min(g.width, a.width * 0.75), altura = Math.min(g.height, a.height * 0.85);
    w.frameGeometry = { x: Math.round(a.x + (a.width - largura) / 2), y: Math.round(a.y + (a.height - altura) / 2), width: largura, height: altura };
});

// botão verde: avisa o menu (menu-verde.qml) quando o cursor entra/sai dele na janela ativa.
// MacTahoe com os botões à direita (minimizar, maximizar, fechar; 23-ajustes/instalar-tema.sh):
// o verde a 50 pt da borda direita e 18 pt do topo do quadro.
const VERDE_DIREITA = 50, VERDE_Y = 18, RAIO = 9;
let sobreVerde = false, janelaVerde = null;
function janelaSob(c) {   // a janela de app mais de cima sob o cursor (o Mac responde em qualquer uma)
    const pilha = workspace.stackingOrder;
    for (let i = pilha.length - 1; i >= 0; i--) {
        const w = pilha[i], g = w.frameGeometry;
        // ilha, Dock e menus são superfícies grandes e transparentes por cima: não contam
        if (!deApp(w) || w.minimized) continue;
        if (c.x >= g.x && c.x < g.x + g.width && c.y >= g.y && c.y < g.y + g.height) return w;
    }
    return null;
}
workspace.cursorPosChanged.connect(() => {
    const c = workspace.cursorPos, w = janelaSob(c);
    let dentro = false, bx = 0, by = 0;
    if (w && !w.noBorder && !w.fullScreen && w.maximizable) {
        bx = w.frameGeometry.x + w.frameGeometry.width - VERDE_DIREITA; by = w.frameGeometry.y + VERDE_Y;
        dentro = Math.hypot(c.x - bx, c.y - by) <= RAIO;
    }
    if (dentro !== sobreVerde) {
        sobreVerde = dentro;
        if (dentro) janelaVerde = w;
        callDBus("org.redrix.MenuVerde", "/Hud", "org.redrix.Hud", "mostrar", dentro ? "entrou" : "saiu", 0,
                 Math.round(bx) + "," + Math.round(by));
    }
});
// o menu ativa a janela do botão antes de aplicar a ação (as ações do KWin valem para a ativa)
registerShortcut("Redrix: ativar janela do botão verde", "Ativar a janela do botão verde", "", () => {
    if (janelaVerde && !janelaVerde.deleted) workspace.activeWindow = janelaVerde;
});

// Tela Cheia como no Mac: a janela ganha um Space (área de trabalho) só dela, logo depois da
// atual; ao sair da tela cheia (ou fechar), volta para onde estava e o Space some.
// Preencher (maximizar) NÃO cria Space, também como no Mac.
const spaces = new Map();   // id da janela -> { espaco, origem }
function entrarEmTelaCheia(w) {
    if (spaces.has(w.internalId.toString())) return;
    const origem = workspace.currentDesktop;
    const pos = workspace.desktops.indexOf(origem) + 1;
    workspace.createDesktop(pos, w.caption.split(" — ").pop());
    const espaco = workspace.desktops[pos];
    spaces.set(w.internalId.toString(), { espaco: espaco, origem: origem });
    w.desktops = [espaco];
    workspace.currentDesktop = espaco;
    workspace.activeWindow = w;
}
function sairDaTelaCheia(w) {
    const k = w.internalId.toString(), e = spaces.get(k);
    if (!e) return;
    spaces.delete(k);
    const origem = workspace.desktops.includes(e.origem) ? e.origem : workspace.desktops[0];
    if (!w.deleted) w.desktops = [origem];
    workspace.currentDesktop = origem;
    if (workspace.desktops.includes(e.espaco) && workspace.desktops.length > 1) workspace.removeDesktop(e.espaco);
    if (!w.deleted) workspace.activeWindow = w;
}
function vigiarTelaCheia(w) {
    if (!deApp(w)) return;
    w.fullScreenChanged.connect(() => w.fullScreen ? entrarEmTelaCheia(w) : sairDaTelaCheia(w));
    w.closed.connect(() => sairDaTelaCheia(w));
}
workspace.windowList().forEach(vigiarTelaCheia);
workspace.windowAdded.connect(vigiarTelaCheia);

// janelas próprias feitas em QML (Visualização Rápida etc.) não aparecem no Dock nem no ⌘Tab,
// como o Quick Look do Mac, que pertence ao Finder
function janelaPropria(w) {
    if (w.resourceClass === "org.qt-project.qml6" && w.normalWindow) { w.skipTaskbar = true; w.skipSwitcher = true; w.skipPager = true; }
}
workspace.windowList().forEach(janelaPropria);
workspace.windowAdded.connect(janelaPropria);
