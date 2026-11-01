#include "menudbus.h"

#include <QDBusArgument>
#include <QDBusConnection>
#include <QDBusMessage>
#include <QDBusPendingCallWatcher>
#include <QDBusPendingReply>
#include <QDBusVariant>
#include <QDateTime>
#include <QKeySequence>
#include <QRegularExpression>
#include <QTimer>

static const QString s_iface = QStringLiteral("com.canonical.dbusmenu");

MenuDBus::MenuDBus(QObject *parent)
    : QObject(parent)
{
}

void MenuDBus::setServico(const QString &s)
{
    if (s == m_servico)
        return;
    m_servico = s;
    Q_EMIT origemChanged();
    QTimer::singleShot(0, this, &MenuDBus::recarregar);
}

void MenuDBus::setCaminho(const QString &c)
{
    if (c == m_caminho)
        return;
    m_caminho = c;
    Q_EMIT origemChanged();
    QTimer::singleShot(0, this, &MenuDBus::recarregar);
}

void MenuDBus::conectarSinais()
{
    auto bus = QDBusConnection::sessionBus();
    const QString chave = m_servico + m_caminho;
    if (chave == m_conectadoA)
        return;
    if (!m_conectadoA.isEmpty()) {
        bus.disconnect(QString(), QString(), s_iface, QStringLiteral("LayoutUpdated"), this, SLOT(layoutAtualizado()));
        bus.disconnect(QString(), QString(), s_iface, QStringLiteral("ItemsPropertiesUpdated"), this, SLOT(layoutAtualizado()));
    }
    bus.connect(m_servico, m_caminho, s_iface, QStringLiteral("LayoutUpdated"), this, SLOT(layoutAtualizado()));
    bus.connect(m_servico, m_caminho, s_iface, QStringLiteral("ItemsPropertiesUpdated"), this, SLOT(layoutAtualizado()));
    m_conectadoA = chave;
}

void MenuDBus::layoutAtualizado()
{
    // vários sinais em sequência: junta numa leitura só
    static bool marcado = false;
    if (marcado)
        return;
    marcado = true;
    QTimer::singleShot(80, this, [this] {
        marcado = false;
        recarregar();
    });
}

void MenuDBus::recarregar()
{
    if (m_servico.isEmpty() || m_caminho.isEmpty() || m_caminho == QLatin1String("/")) {
        if (!m_itens.isEmpty()) {
            m_itens.clear();
            Q_EMIT itensChanged();
        }
        return;
    }
    conectarSinais();
    auto msg = QDBusMessage::createMethodCall(m_servico, m_caminho, s_iface, QStringLiteral("GetLayout"));
    msg << 0 << -1 << QStringList();
    auto *w = new QDBusPendingCallWatcher(QDBusConnection::sessionBus().asyncCall(msg, 3000), this);
    const QString origem = m_servico + m_caminho;
    connect(w, &QDBusPendingCallWatcher::finished, this, [this, w, origem] {
        w->deleteLater();
        if (origem != m_servico + m_caminho)
            return;   // a janela ativa mudou no meio
        const QDBusMessage r = w->reply();
        if (r.type() != QDBusMessage::ReplyMessage || r.arguments().size() < 2) {
            m_itens.clear();
            Q_EMIT itensChanged();
            return;
        }
        const QVariantMap raiz = lerNo(r.arguments().at(1).value<QDBusArgument>());
        m_itens = raiz.value(QStringLiteral("submenu")).toList();
        Q_EMIT itensChanged();
    });
}

QVariantMap MenuDBus::lerNo(const QDBusArgument &arg) const
{
    // (ia{sv}av): id, propriedades, filhos (cada filho é um variant com outro (ia{sv}av))
    int id = 0;
    QVariantMap props;
    QVariantList filhos;
    arg.beginStructure();
    arg >> id;
    arg.beginMap();
    while (!arg.atEnd()) {
        QString k;
        QDBusVariant v;
        arg.beginMapEntry();
        arg >> k >> v;
        arg.endMapEntry();
        props.insert(k, v.variant());
    }
    arg.endMap();
    arg.beginArray();
    while (!arg.atEnd()) {
        QDBusVariant v;
        arg >> v;
        const QVariantMap f = lerNo(v.variant().value<QDBusArgument>());
        if (f.value(QStringLiteral("visivel")).toBool())
            filhos << f;
    }
    arg.endArray();
    arg.endStructure();

    QVariantMap no;
    QString rotulo = props.value(QStringLiteral("label")).toString();
    rotulo.remove(QRegularExpression(QStringLiteral("_(?=[^_])")));   // mnemônico "_Arquivo"
    rotulo.replace(QStringLiteral("__"), QStringLiteral("_"));
    no[QStringLiteral("id")] = id;
    no[QStringLiteral("rotulo")] = rotulo;
    no[QStringLiteral("ativo")] = props.value(QStringLiteral("enabled"), true).toBool();
    no[QStringLiteral("visivel")] = props.value(QStringLiteral("visible"), true).toBool();
    no[QStringLiteral("separador")] = props.value(QStringLiteral("type")).toString() == QLatin1String("separator");
    no[QStringLiteral("temSubmenu")] = props.value(QStringLiteral("children-display")).toString() == QLatin1String("submenu") || !filhos.isEmpty();
    no[QStringLiteral("tipoMarca")] = props.value(QStringLiteral("toggle-type")).toString();
    no[QStringLiteral("marcado")] = props.value(QStringLiteral("toggle-state")).toInt() == 1;
    no[QStringLiteral("icone")] = props.value(QStringLiteral("icon-name")).toString();
    // atalho: aa{s}, ex. [["Control","S"]] -> "Ctrl+S"
    QString atalho;
    const QVariant sc = props.value(QStringLiteral("shortcut"));
    if (sc.canConvert<QDBusArgument>()) {
        const QDBusArgument a = sc.value<QDBusArgument>();
        a.beginArray();
        while (!a.atEnd()) {
            QStringList partes;
            a >> partes;
            if (atalho.isEmpty())
                atalho = partes.join(QLatin1Char('+')).replace(QStringLiteral("Control"), QStringLiteral("Ctrl"));
        }
        a.endArray();
    }
    no[QStringLiteral("atalho")] = atalho;
    no[QStringLiteral("submenu")] = filhos;
    return no;
}

void MenuDBus::clicar(int id)
{
    auto msg = QDBusMessage::createMethodCall(m_servico, m_caminho, s_iface, QStringLiteral("Event"));
    msg << id << QStringLiteral("clicked") << QVariant::fromValue(QDBusVariant(QString()))
        << static_cast<uint>(QDateTime::currentSecsSinceEpoch());
    QDBusConnection::sessionBus().asyncCall(msg);
}

void MenuDBus::vaiAbrir(int id)
{
    auto msg = QDBusMessage::createMethodCall(m_servico, m_caminho, s_iface, QStringLiteral("AboutToShow"));
    msg << id;
    auto *w = new QDBusPendingCallWatcher(QDBusConnection::sessionBus().asyncCall(msg, 2000), this);
    connect(w, &QDBusPendingCallWatcher::finished, this, [this, w] {
        w->deleteLater();
        const QDBusPendingReply<bool> r = *w;
        if (r.isValid() && r.value())
            recarregar();   // o app mudou o submenu ao abrir
    });
}
