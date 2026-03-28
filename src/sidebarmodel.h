#pragma once

#include <QAbstractListModel>
#include <QVector>

class SidebarModel : public QAbstractListModel
{
    Q_OBJECT

public:
    enum Roles {
        TitleRole = Qt::UserRole + 1,
        PathRole,
        SectionRole,
        SymbolNameRole
    };

    struct SidebarEntry {
        QString title;
        QString path;
        QString section;
        QString symbolName;
    };

    explicit SidebarModel(QObject *parent = nullptr);

    int rowCount(const QModelIndex &parent = QModelIndex()) const override;
    QVariant data(const QModelIndex &index, int role = Qt::DisplayRole) const override;
    QHash<int, QByteArray> roleNames() const override;

    Q_INVOKABLE void refresh();
    Q_INVOKABLE QString selectedPathFor(const QString &currentPath) const;

private:
    QVector<SidebarEntry> m_entries;
};
