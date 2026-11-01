// Vidro: áreas desfocadas para QML no KDE Plasma (Wayland/X11).
// Cada AreaDeVidro marca um retângulo arredondado da janela. O módulo junta as áreas de cada
// janela e pede ao KWin desfoque (e, se pedido, ajuste de contraste) só nessas formas, com o raio
// que o QML define, e atualiza quando elas mudam de lugar, tamanho, escala ou visibilidade.
#pragma once

#include <QPointer>
#include <QQuickItem>
#include <QRegion>
#include <QtQml/qqmlregistration.h>

class AreaDeVidro : public QQuickItem
{
    Q_OBJECT
    QML_ELEMENT
    // raio dos cantos (px lógicos); negativo = metade do lado menor (pílula/círculo)
    Q_PROPERTY(qreal raio READ raio WRITE setRaio NOTIFY raioChanged)
    // ajuste de contraste/saturação do KWin junto com o desfoque
    Q_PROPERTY(bool contraste READ contraste WRITE setContraste NOTIFY contrasteChanged)

public:
    explicit AreaDeVidro(QQuickItem *parent = nullptr);
    ~AreaDeVidro() override;

    qreal raio() const { return m_raio; }
    void setRaio(qreal r);
    bool contraste() const { return m_contraste; }
    void setContraste(bool c);

    QRegion regiao() const;   // em coordenadas da janela

Q_SIGNALS:
    void raioChanged();
    void contrasteChanged();

protected:
    void itemChange(ItemChange change, const ItemChangeData &value) override;

private:
    void trocarJanela(QQuickWindow *w);
    qreal m_raio = -1;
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
