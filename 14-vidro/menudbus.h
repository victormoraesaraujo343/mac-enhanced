// MenuDBus: lê o menu de um app pelo protocolo com.canonical.dbusmenu (o mesmo do menu global do
// KDE) e entrega ao QML como uma árvore simples; também clica nos itens.
//   MenuDBus { servico: tarefa.ApplicationMenuServiceName; caminho: tarefa.ApplicationMenuObjectPath }
//   itens: [{ id, rotulo, ativo, visivel, separador, submenu: [...], marcado, tipoMarca, atalho }]
#pragma once

#include <QObject>
#include <QVariantList>
#include <QtQml/qqmlregistration.h>

class QDBusArgument;

class MenuDBus : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(QString servico READ servico WRITE setServico NOTIFY origemChanged)
    Q_PROPERTY(QString caminho READ caminho WRITE setCaminho NOTIFY origemChanged)
    Q_PROPERTY(QVariantList itens READ itens NOTIFY itensChanged)

public:
    explicit MenuDBus(QObject *parent = nullptr);
    QString servico() const { return m_servico; }
    QString caminho() const { return m_caminho; }
    void setServico(const QString &s);
    void setCaminho(const QString &c);
    QVariantList itens() const { return m_itens; }

    Q_INVOKABLE void clicar(int id);
    Q_INVOKABLE void vaiAbrir(int id);   // AboutToShow (apps que montam o submenu na hora)
    Q_INVOKABLE void recarregar();

Q_SIGNALS:
    void origemChanged();
    void itensChanged();

private Q_SLOTS:
    void layoutAtualizado();

private:
    QVariantMap lerNo(const QDBusArgument &arg) const;
    void conectarSinais();
    QString m_servico, m_caminho, m_conectadoA;
    QVariantList m_itens;
};
