#include "vidro.h"

#include <KWindowEffects>
#include <QDBusPendingReply>
#include <QDBusPendingCallWatcher>
#include <QDBusMessage>
#include <QHash>
#include <QPainterPath>
#include <QtMath>
#include <cmath>
#include <QQuickWindow>

namespace
{
// áreas registradas por janela e a última região enviada ao KWin (para não repetir)
struct Estado {
    QList<QPointer<AreaDeVidro>> areas;
    QRegion enviada;
    QRegion enviadaContraste;
    QMetaObject::Connection conexao;
};
QHash<QQuickWindow *, Estado> &estados()
{
    static QHash<QQuickWindow *, Estado> h;
    return h;
}

// a cada quadro, recalcula a região da janela; só fala com o KWin se mudou
void atualizar(QQuickWindow *w)
{
    auto it = estados().find(w);
    if (it == estados().end())
        return;
    QRegion r, rc;
    for (const auto &a : std::as_const(it->areas)) {
        if (!a || !a->isVisible() || a->opacity() <= 0.01)
            continue;
        const QRegion ra = a->regiao();
        r += ra;
        if (a->contraste())
            rc += ra;
    }
    if (r != it->enviada) {
        KWindowEffects::enableBlurBehind(w, !r.isEmpty(), r);
        it->enviada = r;
    }
    if (rc != it->enviadaContraste) {
        // contraste 1, intensidade 1, saturação 1.2: escurece e realça de leve o que está atrás
        KWindowEffects::enableBackgroundContrast(w, !rc.isEmpty(), 1.0, 1.0, 1.2, rc);
        it->enviadaContraste = rc;
    }
}
}

AreaDeVidro::AreaDeVidro(QQuickItem *parent)
    : QQuickItem(parent)
{
}

AreaDeVidro::~AreaDeVidro()
{
    trocarJanela(nullptr);
}

void AreaDeVidro::setRaio(qreal r)
{
    if (qFuzzyCompare(r, m_raio))
        return;
    m_raio = r;
    Q_EMIT raioChanged();
    if (m_janela)
        m_janela->update();
}

void AreaDeVidro::setSeta(qreal s)
{
    if (s == m_seta)
        return;
    m_seta = s;
    Q_EMIT setaChanged();
    if (m_janela)
        m_janela->update();
}

void AreaDeVidro::setContraste(bool c)
{
    if (c == m_contraste)
        return;
    m_contraste = c;
    Q_EMIT contrasteChanged();
    if (m_janela)
        m_janela->update();
}

QRegion AreaDeVidro::regiao() const
{
    // os quatro cantos mapeados para a cena (respeita escala/posição herdadas)
    const QPointF a = mapToScene(QPointF(0, 0));
    const QPointF b = mapToScene(QPointF(width(), height()));
    const QRectF ret(a, b);
    if (ret.width() < 1 || ret.height() < 1)
        return {};
    const qreal escala = ret.width() / qMax<qreal>(1, width());
    qreal raio = m_raio < 0 ? qMin(ret.width(), ret.height()) / 2 : m_raio * escala;
    raio = qMin(raio, qMin(ret.width(), ret.height()) / 2);
    QRegion r(squircle(ret, raio, 0.6, m_seta < 0 ? qQNaN() : ret.x() + m_seta * escala, escala).toFillPolygon().toPolygon());
    // respeita o recorte (clip) de quem contém a área: um cartão rolado para fora de uma lista não
    // pode deixar o desfoque do KWin desenhado ali, vazio (aparecia ao deslizar o painel, #39)
    for (const QQuickItem *p = parentItem(); p && !r.isEmpty(); p = p->parentItem()) {
        if (!p->clip())
            continue;
        const QRectF c(p->mapToScene(QPointF(0, 0)), p->mapToScene(QPointF(p->width(), p->height())));
        r &= QRegion(c.toAlignedRect());
    }
    return r;
}

// Retângulo de cantos contínuos (squircle, como os da Apple): o mesmo cálculo do Squircle.qml
// (suavização 0,6, a do iOS/macOS). Com o raio na metade do lado menor vira pílula, como no Mac.
// Seta embaixo: o mesmo trecho do Squircle.qml (altura 9, pé curvo de raio 6, lado a 45°, ponta de raio 3).
static void setaPara(QPainterPath &c, qreal cx, qreal y, qreal escala)
{
    const qreal h = 9 * escala, pe = 6 * escala, ponta = 3 * escala, k = M_SQRT1_2;
    const qreal lado = h - (1 - k) * (pe + ponta), meia = k * (pe + ponta) + lado;
    c.lineTo(cx + meia, y);
    c.arcTo(QRectF(cx + meia - pe, y, 2 * pe, 2 * pe), 90, 45);
    c.arcTo(QRectF(cx - ponta, y + h - 2 * ponta, 2 * ponta, 2 * ponta), -45, -90);   // arcTo liga com uma reta
    c.arcTo(QRectF(cx - meia - pe, y, 2 * pe, 2 * pe), 45, 45);
}

QPainterPath squircle(const QRectF &q, qreal raio, qreal suave, qreal seta, qreal escala)
{
    const qreal w = q.width(), h = q.height();
    const qreal limite = qMin(w, h) / 2;
    const qreal r = qMin(raio, limite);
    QPainterPath c;
    if (r <= 0) { c.addRect(q); return c; }
    const qreal s = qMin(suave, limite / r - 1);
    const qreal p = qMin((1 + s) * r, limite);
    const qreal arco = 90 * (1 - s);
    const qreal secao = std::sin(qDegreesToRadians(arco / 2)) * r * std::sqrt(2.0);
    const qreal alfa = (90 - arco) / 2;
    const qreal p34 = r * std::tan(qDegreesToRadians(alfa / 2));
    const qreal beta = 45 * s;
    const qreal cc = p34 * std::cos(qDegreesToRadians(beta));
    const qreal d = cc * std::tan(qDegreesToRadians(beta));
    const qreal bb = (p - secao - cc - d) / 3;
    const qreal aa = 2 * bb;
    const qreal x0 = q.x(), y0 = q.y();
    // canto: curva de entrada, arco (centrado na diagonal) e curva de saída; ux/uy = direção do lado
    // que chega ao canto, vx/vy = direção do lado que sai; inicio = ângulo do arco no Qt
    auto canto = [&](QPointF de, QPointF u, QPointF v, QRectF circulo, qreal inicio) {
        const QPointF e1 = de + u * (aa + bb + cc) + v * d;
        c.cubicTo(de + u * aa, de + u * (aa + bb), e1);
        c.arcTo(circulo, inicio, -arco);
        const QPointF ini = c.currentPosition();
        c.cubicTo(ini + v * cc + u * d, ini + v * (bb + cc) + u * d, ini + v * (aa + bb + cc) + u * d);
    };
    c.moveTo(x0 + p, y0);
    c.lineTo(x0 + w - p, y0);
    canto({x0 + w - p, y0}, {1, 0}, {0, 1}, QRectF(x0 + w - 2 * r, y0, 2 * r, 2 * r), 45 + arco / 2);
    c.lineTo(x0 + w, y0 + h - p);
    canto({x0 + w, y0 + h - p}, {0, 1}, {-1, 0}, QRectF(x0 + w - 2 * r, y0 + h - 2 * r, 2 * r, 2 * r), -45 + arco / 2);
    if (!qIsNaN(seta))
        setaPara(c, seta, y0 + h, escala);
    c.lineTo(x0 + p, y0 + h);
    canto({x0 + p, y0 + h}, {-1, 0}, {0, -1}, QRectF(x0, y0 + h - 2 * r, 2 * r, 2 * r), -135 + arco / 2);
    c.lineTo(x0, y0 + p);
    canto({x0, y0 + p}, {0, -1}, {1, 0}, QRectF(x0, y0, 2 * r, 2 * r), 135 + arco / 2);
    c.closeSubpath();
    return c;
}

void AreaDeVidro::itemChange(ItemChange change, const ItemChangeData &value)
{
    if (change == ItemSceneChange)
        trocarJanela(value.window);
    QQuickItem::itemChange(change, value);
}

void AreaDeVidro::trocarJanela(QQuickWindow *w)
{
    if (m_janela == w)
        return;
    if (m_janela) {
        auto it = estados().find(m_janela);
        if (it != estados().end()) {
            it->areas.removeAll(this);
            if (it->areas.isEmpty()) {
                QObject::disconnect(it->conexao);
                KWindowEffects::enableBlurBehind(m_janela, false);
                KWindowEffects::enableBackgroundContrast(m_janela, false);
                estados().erase(it);
            }
        }
    }
    m_janela = w;
    if (!w)
        return;
    auto &e = estados()[w];
    if (e.areas.isEmpty()) {
        QQuickWindow *janela = w;
        e.conexao = QObject::connect(w, &QQuickWindow::afterAnimating, w, [janela] { atualizar(janela); });
    }
    e.areas.append(this);
    w->update();
}

// ---- AreaDeEntrada ------------------------------------------------------------------------------
namespace
{
struct EstadoEntrada {
    QList<QPointer<AreaDeEntrada>> areas;
    QRegion enviada;
    QMetaObject::Connection conexao;
};
QHash<QQuickWindow *, EstadoEntrada> &entradas()
{
    static QHash<QQuickWindow *, EstadoEntrada> h;
    return h;
}
void atualizarEntrada(QQuickWindow *w)
{
    auto it = entradas().find(w);
    if (it == entradas().end())
        return;
    QRegion r;
    for (const auto &a : std::as_const(it->areas))
        if (a && a->isVisible())
            r += a->retangulo();
    if (r.isEmpty())
        r = QRect(0, 0, 1, 1);   // máscara vazia = janela inteira no Qt; 1 px é o mais perto de "nada"
    if (r != it->enviada) {
        w->setMask(r);
        it->enviada = r;
    }
}
}

AreaDeEntrada::AreaDeEntrada(QQuickItem *parent)
    : QQuickItem(parent)
{
}

AreaDeEntrada::~AreaDeEntrada()
{
    trocarJanela(nullptr);
}

QRect AreaDeEntrada::retangulo() const
{
    const QPointF a = mapToScene(QPointF(0, 0));
    const QPointF b = mapToScene(QPointF(width(), height()));
    return QRectF(a, b).normalized().toAlignedRect();
}

void AreaDeEntrada::itemChange(ItemChange change, const ItemChangeData &value)
{
    if (change == ItemSceneChange)
        trocarJanela(value.window);
    QQuickItem::itemChange(change, value);
}

void AreaDeEntrada::trocarJanela(QQuickWindow *w)
{
    if (m_janela == w)
        return;
    if (m_janela) {
        auto it = entradas().find(m_janela);
        if (it != entradas().end()) {
            it->areas.removeAll(this);
            if (it->areas.isEmpty()) {
                QObject::disconnect(it->conexao);
                m_janela->setMask(QRegion());
                entradas().erase(it);
            }
        }
    }
    m_janela = w;
    if (!w)
        return;
    auto &e = entradas()[w];
    if (e.areas.isEmpty()) {
        QQuickWindow *janela = w;
        e.conexao = QObject::connect(w, &QQuickWindow::afterAnimating, w, [janela] { atualizarEntrada(janela); });
    }
    e.areas.append(this);
    w->update();
}

// ---- ServicoDBus ----------------------------------------------------------------------------------
#include <QDBusConnection>

ServicoDBus::ServicoDBus(QObject *parent)
    : QObject(parent)
{
}

// Cada serviço tem a própria conexão com o barramento (nomeada pelo serviço): assim vários
// ServicoDBus no mesmo processo (a "sessão" que junta HUD, menu verde, Apps e Spotlight) podem
// exportar o mesmo caminho /Hud sem colidir.
static QDBusConnection conexaoDe(const QString &nome)
{
    return QDBusConnection::connectToBus(QDBusConnection::SessionBus, QStringLiteral("redrix-") + nome);
}

void ServicoDBus::setNome(const QString &n)
{
    if (n == m_nome)
        return;
    if (m_registrado) {
        auto bus = conexaoDe(m_nome);
        if (!m_caminho.isEmpty())
            bus.unregisterObject(m_caminho);
        bus.unregisterService(m_nome);
        QDBusConnection::disconnectFromBus(QStringLiteral("redrix-") + m_nome);
        m_registrado = false;
    }
    m_nome = n;
    // o nome é registrado depois que o QML terminou de ler as propriedades (caminho pode vir depois)
    QMetaObject::invokeMethod(this, [this] {
        if (m_nome.isEmpty())
            return;
        auto bus = conexaoDe(m_nome);
        m_registrado = bus.isConnected() && bus.registerService(m_nome)
            && (m_caminho.isEmpty() || bus.registerObject(m_caminho, this, QDBusConnection::ExportScriptableSlots));
        Q_EMIT nomeChanged();
    }, Qt::QueuedConnection);
    Q_EMIT nomeChanged();
}

void ServicoDBus::mostrar(const QString &tipo, int valor, const QString &texto)
{
    Q_EMIT chamada(tipo, valor, texto);
}

// ---- ModoTablet -----------------------------------------------------------------------------------
ModoTablet::ModoTablet(QObject *parent)
    : QObject(parent)
{
    auto bus = QDBusConnection::sessionBus();
    const QString kwin = QStringLiteral("org.kde.KWin"), obj = QStringLiteral("/org/kde/KWin"),
                  iface = QStringLiteral("org.kde.KWin.TabletModeManager");
    bus.connect(kwin, obj, iface, QStringLiteral("tabletModeChanged"), this, SLOT(kwinMudou(bool)));
    bus.connect(kwin, obj, iface, QStringLiteral("tabletModeAvailableChanged"), this, SLOT(kwinDisponivel(bool)));
    bus.connect(QString(), QString(), QStringLiteral("org.redrix.ModoTablet"), QStringLiteral("simular"), this, SLOT(simular(int)));
    lerKWin();
}

void ModoTablet::lerKWin()
{
    auto m = QDBusMessage::createMethodCall(QStringLiteral("org.kde.KWin"), QStringLiteral("/org/kde/KWin"),
                                            QStringLiteral("org.freedesktop.DBus.Properties"), QStringLiteral("GetAll"));
    m << QStringLiteral("org.kde.KWin.TabletModeManager");
    auto *w = new QDBusPendingCallWatcher(QDBusConnection::sessionBus().asyncCall(m), this);
    connect(w, &QDBusPendingCallWatcher::finished, this, [this](QDBusPendingCallWatcher *w) {
        QDBusPendingReply<QVariantMap> r = *w;
        w->deleteLater();
        if (r.isError())
            return;
        m_kwin = r.value().value(QStringLiteral("tabletMode")).toBool();
        m_disponivel = r.value().value(QStringLiteral("tabletModeAvailable")).toBool();
        Q_EMIT mudou();
    });
}

void ModoTablet::kwinMudou(bool tablet)
{
    m_kwin = tablet;
    Q_EMIT mudou();
}

void ModoTablet::kwinDisponivel(bool disponivel)
{
    m_disponivel = disponivel;
    Q_EMIT mudou();
}

void ModoTablet::simular(int modo)
{
    m_simulado = modo < 0 ? -1 : (modo ? 1 : 0);
    Q_EMIT mudou();
}
