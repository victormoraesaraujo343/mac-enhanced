// App Exposé do Mac: escolhe as janelas do app da frente e escreve os ids no log com a marca
// passada no nome do script; o gestos.py lê e abre o efeito Window View pelo DBus (o callDBus
// dos scripts do KWin não converte a lista para o tipo que o efeito espera).
// A ilha, o Dock e os menus contam como janelas para o KWin: ficam de fora (skipTaskbar).
const deApp = w => w.normalWindow && !w.skipTaskbar && !w.minimized;
let ativa = workspace.activeWindow;
if (!ativa || !deApp(ativa)) {
    const pilha = workspace.stackingOrder.filter(deApp);
    ativa = pilha.length ? pilha[pilha.length - 1] : null;
}
const ids = ativa ? workspace.windowList().filter(w => deApp(w) && w.resourceClass === ativa.resourceClass)
                                          .map(w => w.internalId.toString()) : [];
print("REDRIX-EXPOSE " + ids.join(" "));
