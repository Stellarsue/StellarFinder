#pragma once

#include <QAbstractListModel>
#include <QTimer>
#include <QVector>

class SidebarModel : public QAbstractListModel
{
    Q_OBJECT

public:
    enum Roles {
        TitleRole = Qt::UserRole + 1,
        PathRole,
        SectionRole,
        SymbolNameRole,
        IsVolumeRole
    };

    struct SidebarEntry {
        QString title;
        QString path;
        QString section;
        QString symbolName;
        bool isVolume = false;

        bool operator==(const SidebarEntry &) const = default;
    };

    explicit SidebarModel(QObject *parent = nullptr);

    int rowCount(const QModelIndex &parent = QModelIndex()) const override;
    QVariant data(const QModelIndex &index, int role = Qt::DisplayRole) const override;
    QHash<int, QByteArray> roleNames() const override;

    Q_INVOKABLE void refresh();
    Q_INVOKABLE QString selectedPathFor(const QString &currentPath) const;
    Q_INVOKABLE bool ejectVolume(const QString &path);

private:
    QVector<SidebarEntry> m_entries;
    QTimer m_volumeRefreshTimer;
};
