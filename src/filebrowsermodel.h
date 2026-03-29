#pragma once

#include <QAbstractListModel>
#include <QDir>
#include <QFileIconProvider>
#include <QStringList>
#include <QVector>

class FileBrowserModel : public QAbstractListModel
{
    Q_OBJECT
    Q_PROPERTY(QString currentPath READ currentPath WRITE setCurrentPath NOTIFY currentPathChanged)
    Q_PROPERTY(QString currentFolderName READ currentFolderName NOTIFY currentFolderNameChanged)
    Q_PROPERTY(QString filterText READ filterText WRITE setFilterText NOTIFY filterTextChanged)
    Q_PROPERTY(bool canGoBack READ canGoBack NOTIFY navigationStateChanged)
    Q_PROPERTY(bool canGoForward READ canGoForward NOTIFY navigationStateChanged)
    Q_PROPERTY(int itemCount READ itemCount NOTIFY itemCountChanged)
    Q_PROPERTY(QString lastErrorMessage READ lastErrorMessage NOTIFY lastErrorMessageChanged)

public:
    enum Roles {
        NameRole = Qt::UserRole + 1,
        PathRole,
        ModifiedRole,
        SizeTextRole,
        KindRole,
        IsDirRole,
        IconSourceRole
    };

    explicit FileBrowserModel(QObject *parent = nullptr);

    int rowCount(const QModelIndex &parent = QModelIndex()) const override;
    QVariant data(const QModelIndex &index, int role = Qt::DisplayRole) const override;
    QHash<int, QByteArray> roleNames() const override;

    QString currentPath() const;
    QString currentFolderName() const;
    QString filterText() const;
    bool canGoBack() const;
    bool canGoForward() const;
    int itemCount() const;
    QString lastErrorMessage() const;

    Q_INVOKABLE void goBack();
    Q_INVOKABLE void goForward();
    Q_INVOKABLE void goUp();
    Q_INVOKABLE void refresh();
    Q_INVOKABLE void openEntry(int index);
    Q_INVOKABLE bool openPath(const QString &path);
    Q_INVOKABLE bool copyTextToClipboard(const QString &text);
    Q_INVOKABLE bool copyPathToClipboard(const QString &path);
    Q_INVOKABLE QString machineMacAddress() const;
    Q_INVOKABLE bool openTerminalAtPath(const QString &path);
    Q_INVOKABLE bool renameEntry(const QString &path, const QString &newName);
    Q_INVOKABLE bool moveEntryToTrash(const QString &path);
    Q_INVOKABLE bool createFolder(const QString &parentPath, const QString &name = QString());
    Q_INVOKABLE QString suggestedFolderName(const QString &parentPath,
                                           const QString &baseName = QStringLiteral("新建文件夹")) const;
    Q_INVOKABLE bool isCurrentPath(const QString &path) const;

public slots:
    void setCurrentPath(const QString &path);
    void setFilterText(const QString &text);

signals:
    void currentPathChanged();
    void currentFolderNameChanged();
    void filterTextChanged();
    void navigationStateChanged();
    void itemCountChanged();
    void lastErrorMessageChanged();

private:
    struct FileEntry {
        QString name;
        QString path;
        QString modified;
        QString sizeText;
        QString kind;
        bool isDir = false;
        QString iconSource;
    };

    QVector<FileEntry> m_entries;
    QString m_currentPath;
    QString m_filterText;
    QString m_lastErrorMessage;
    QStringList m_history;
    int m_historyIndex = -1;
    QFileIconProvider m_iconProvider;

    QString localPathFromInput(const QString &path) const;
    void navigateTo(const QString &path, bool trackHistory);
    QString normalizeDirectoryPath(const QString &path) const;
    QString uniqueNameInDirectory(const QDir &directory, const QString &baseName) const;
    QString humanReadableSize(qint64 bytes) const;
    void setLastErrorMessage(const QString &message);
    void rebuildEntries();
};
