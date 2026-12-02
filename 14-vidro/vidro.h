// Vidro: áreas desfocadas para QML no KDE Plasma (Wayland/X11).
// Cada AreaDeVidro marca um retângulo de cantos contínuos (squircle) da janela. O módulo junta as áreas de cada
// janela e pede ao KWin desfoque (e, se pedido, ajuste de contraste) só nessas formas, com o raio
// que o QML define, e atualiza quando elas mudam de lugar, tamanho, escala ou visibilidade.
#pragma once

#include <QPainterPath>
#include <QPointer>
#include <QQuickItem>
#include <QRegion>
#include <QtNumeric>
#include <QtQml/qqmlregistration.h>

// seta: centro em x da seta de balão embaixo (NaN = sem seta); escala: a do item na cena
QPainterPath squircle(const QRectF &q, qreal raio, qreal suave = 0.6, qreal seta = qQNaN(), qreal escala = 1);

class AreaDeVidro : public QQuickItem
{
    Q_OBJECT
    QML_ELEMENT
    // raio dos cantos (px lógicos); negativo = metade do lado menor (pílula/círculo)
    Q_PROPERTY(qreal raio READ raio WRITE setRaio NOTIFY raioChanged)
    // seta de balão embaixo (a mesma do Squircle.qml): centro em x; negativo = sem seta
    Q_PROPERTY(qreal seta READ seta WRITE setSeta NOTIFY setaChanged)
    // ajuste de contraste/saturação do KWin junto com o desfoque
    Q_PROPERTY(bool contraste READ contraste WRITE setContraste NOTIFY contrasteChanged)

public:
    explicit AreaDeVidro(QQuickItem *parent = nullptr);
    ~AreaDeVidro() override;

    qreal raio() const { return m_raio; }
    void setRaio(qreal r);
    qreal seta() const { return m_seta; }
    void setSeta(qreal s);
    bool contraste() const { return m_contraste; }
    void setContraste(bool c);

    QRegion regiao() const;   // em coordenadas da janela

Q_SIGNALS:
    void raioChanged();
    void setaChanged();
    void contrasteChanged();

protected:
    void itemChange(ItemChange change, const ItemChangeData &value) override;

private:
    void trocarJanela(QQuickWindow *w);
    qreal m_raio = -1;
    qreal m_seta = -1;
    bool m_contraste = false;
    QPointer<QQuickWindow> m_janela;
};

// AreaDeEntrada: marca onde a janela recebe mouse/toque. Fora da união das áreas visíveis, os
// cliques passam para o que está atrás (QWindow::setMask = região de entrada no Wayland).
// Serve para janelas de tamanho fixo (Dock) que não podem redimensionar ao passar o mouse.
class AreaDeEntrada : public QQuickItem
{
    Q_OBJECT
    QML_ELEMENT

public:
    explicit AreaDeEntrada(QQuickItem *parent = nullptr);
    ~AreaDeEntrada() override;
    QRect retangulo() const;   // em coordenadas da janela

protected:
    void itemChange(ItemChange change, const ItemChangeData &value) override;

private:
    void trocarJanela(QQuickWindow *w);
    QPointer<QQuickWindow> m_janela;
};

// ServicoDBus: publica um serviço no barramento da sessão e entrega as chamadas ao QML.
//   ServicoDBus { nome: "org.redrix.Hud"; onChamada: (tipo, valor, texto) => … }
// Outros processos chamam: qdbus6 org.redrix.Hud /Hud org.redrix.Hud.mostrar volume 40 ""
class ServicoDBus : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    Q_CLASSINFO("D-Bus Interface", "org.redrix.Hud")
    Q_PROPERTY(QString nome READ nome WRITE setNome NOTIFY nomeChanged)
    Q_PROPERTY(bool registrado READ registrado NOTIFY nomeChanged)
    // estado que o QML quer mostrar para fora (testes): qdbus6 <nome> /Hud org.redrix.Hud.estado
    Q_PROPERTY(QString estado MEMBER m_estado)
    // caminho do objeto; vazio = só registra o nome (ex.: org.kde.kappmenuview)
    Q_PROPERTY(QString caminho MEMBER m_caminho)

public:
    explicit ServicoDBus(QObject *parent = nullptr);
    QString nome() const { return m_nome; }
    void setNome(const QString &n);
    bool registrado() const { return m_registrado; }

public Q_SLOTS:
    Q_SCRIPTABLE void mostrar(const QString &tipo, int valor, const QString &texto);
    Q_SCRIPTABLE QString estado() const { return m_estado; }
    // sem argumentos, para atalhos que só chamam um método (KWin ModifierOnlyShortcuts):
    // vira chamada("alternar", 0, "")
    Q_SCRIPTABLE void alternar() { Q_EMIT chamada(QStringLiteral("alternar"), 0, QString()); }

Q_SIGNALS:
    void nomeChanged();
    void chamada(const QString &tipo, int valor, const QString &texto);

private:
    QString m_nome;
    QString m_estado;
    QString m_caminho = QStringLiteral("/Hud");
    bool m_registrado = false;
};

// ModoTablet: o aparelho dobrado como tablet (#41). Vem do KWin (TabletModeManager, que lê o sensor
// SW_TABLET_MODE); sem o sensor, fica sempre false. Em QML: ModoTablet.ativo, ModoTablet.disponivel.
// Para testar sem dobrar: dbus-send --session --type=signal / org.redrix.ModoTablet.simular int32:1
// (0 = forçar desligado, -1 = voltar ao sensor); vale para todas as peças abertas.
class ModoTablet : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON
    Q_PROPERTY(bool ativo READ ativo NOTIFY mudou)
    Q_PROPERTY(bool disponivel READ disponivel NOTIFY mudou)

public:
    explicit ModoTablet(QObject *parent = nullptr);
    bool ativo() const { return m_simulado >= 0 ? m_simulado == 1 : m_kwin; }
    bool disponivel() const { return m_disponivel || m_simulado >= 0; }

Q_SIGNALS:
    void mudou();

private Q_SLOTS:
    void kwinMudou(bool tablet);
    void kwinDisponivel(bool disponivel);
    void simular(int modo);

private:
    void lerKWin();
    bool m_kwin = false;
    bool m_disponivel = false;
    int m_simulado = -1;
};
