#pragma once

#include <QAbstractListModel>
#include <QDir>
#include <QFileIconProvider>
#include <QFileSystemWatcher>
#include <QStringList>
#include <QTimer>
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
    Q_PROPERTY(QString sortField READ sortField WRITE setSortField NOTIFY sortChanged)
    Q_PROPERTY(bool sortAscending READ sortAscending WRITE setSortAscending NOTIFY sortChanged)
    Q_PROPERTY(bool showHiddenFiles READ showHiddenFiles WRITE setShowHiddenFiles NOTIFY showHiddenFilesChanged)
    Q_PROPERTY(bool canPaste READ canPaste NOTIFY clipboardStateChanged)
    Q_PROPERTY(QStringList lastOperationPaths READ lastOperationPaths NOTIFY lastOperationPathsChanged)

public:
    enum Roles {
        NameRole = Qt::UserRole + 1,
        PathRole,
        ModifiedRole,
        SizeTextRole,
        KindRole,
        IsDirRole,
        IconSourceRole,
        SizeBytesRole,
        ModifiedTimestampRole,
        IsHiddenRole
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
    QString sortField() const;
    bool sortAscending() const;
    bool showHiddenFiles() const;
    bool canPaste() const;
    QStringList lastOperationPaths() const;

    Q_INVOKABLE void goBack();
    Q_INVOKABLE void goForward();
    Q_INVOKABLE void goUp();
    Q_INVOKABLE void refresh();
    Q_INVOKABLE void openEntry(int index);
    Q_INVOKABLE bool activatePath(const QString &path);
    Q_INVOKABLE bool openPath(const QString &path);
    Q_INVOKABLE QVariantMap entryAt(int index) const;
    Q_INVOKABLE QString pathAt(int index) const;
    Q_INVOKABLE int indexForPath(const QString &path) const;
    Q_INVOKABLE void sortBy(const QString &field);
    Q_INVOKABLE bool copyTextToClipboard(const QString &text);
    Q_INVOKABLE bool copyPathToClipboard(const QString &path);
    Q_INVOKABLE bool copyEntriesToClipboard(const QStringList &paths);
    Q_INVOKABLE bool startCopyDrag(const QStringList &paths);
    Q_INVOKABLE bool canCopyEntriesToDirectory(const QStringList &paths,
                                               const QString &targetDirectory) const;
    Q_INVOKABLE bool copyEntriesToDirectory(const QStringList &paths,
                                            const QString &targetDirectory);
    Q_INVOKABLE bool pasteEntries(const QString &targetDirectory, bool move = false);
    Q_INVOKABLE bool duplicateEntries(const QStringList &paths);
    Q_INVOKABLE QString selectionSizeText(const QStringList &paths) const;
    Q_INVOKABLE bool quickLook(const QString &path);
    Q_INVOKABLE bool revealInFinder(const QString &path);
    Q_INVOKABLE bool sendViaAirDrop(const QStringList &paths);
    Q_INVOKABLE QString machineMacAddress() const;
    Q_INVOKABLE bool openTerminalAtPath(const QString &path);
    Q_INVOKABLE bool renameEntry(const QString &path, const QString &newName);
    Q_INVOKABLE bool moveEntryToTrash(const QString &path);
    Q_INVOKABLE bool moveEntriesToTrash(const QStringList &paths);
    Q_INVOKABLE bool createFolder(const QString &parentPath, const QString &name = QString());
    Q_INVOKABLE QString suggestedFolderName(const QString &parentPath,
                                           const QString &baseName = QStringLiteral("新建文件夹")) const;
    Q_INVOKABLE bool isCurrentPath(const QString &path) const;

public slots:
    void setCurrentPath(const QString &path);
    void setFilterText(const QString &text);
    void setSortField(const QString &field);
    void setSortAscending(bool ascending);
    void setShowHiddenFiles(bool show);

signals:
    void currentPathChanged();
    void currentFolderNameChanged();
    void filterTextChanged();
    void navigationStateChanged();
    void itemCountChanged();
    void lastErrorMessageChanged();
    void sortChanged();
    void showHiddenFilesChanged();
    void clipboardStateChanged();
    void lastOperationPathsChanged();
    void folderActivationFeedbackRequested();

private:
    struct FileEntry {
        QString name;
        QString path;
        QString modified;
        QString sizeText;
        QString kind;
        bool isDir = false;
        QString iconSource;
        qint64 sizeBytes = 0;
        qint64 modifiedTimestamp = 0;
        bool isHidden = false;
    };

    QVector<FileEntry> m_entries;
    QVector<FileEntry> m_allEntries;
    QString m_currentPath;
    QString m_filterText;
    QString m_lastErrorMessage;
    QString m_sortField = QStringLiteral("name");
    bool m_sortAscending = true;
    bool m_showHiddenFiles = false;
    QStringList m_history;
    int m_historyIndex = -1;
    QFileIconProvider m_iconProvider;
    QFileSystemWatcher m_fileSystemWatcher;
    QTimer m_refreshTimer;
    QTimer m_directoryPollTimer;
    qint64 m_watchedDirectoryTimestamp = -1;
    QStringList m_lastOperationPaths;
    bool m_dragPending = false;
    bool m_dragInProgress = false;
    bool m_refreshAfterDrag = false;

    QString localPathFromInput(const QString &path) const;
    void navigateTo(const QString &path, bool trackHistory);
    QString normalizeDirectoryPath(const QString &path) const;
    QString uniqueNameInDirectory(const QDir &directory, const QString &baseName) const;
    QString uniqueDestinationPath(const QString &targetDirectory,
                                  const QFileInfo &sourceInfo) const;
    QString humanReadableSize(qint64 bytes) const;
    QStringList clipboardLocalPaths() const;
    QStringList existingLocalPaths(const QStringList &paths) const;
    void executeCopyDrag(const QStringList &paths);
    bool transferEntries(const QStringList &paths,
                         const QString &targetDirectory,
                         bool move,
                         bool deferRefresh = false);
    bool directoryContainsTarget(const QFileInfo &sourceInfo,
                                 const QString &targetDirectory) const;
    bool copyRecursively(const QString &sourcePath, const QString &destinationPath);
    bool removeRecursively(const QString &path);
    void clearFilterForNavigation();
    void setLastOperationPaths(const QStringList &paths);
    void setLastErrorMessage(const QString &message);
    void updateWatchedPath();
    void rebuildEntries(bool reloadFromDisk = true);
};
