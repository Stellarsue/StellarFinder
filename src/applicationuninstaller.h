#pragma once

#include <QObject>
#include <QString>

class ApplicationUninstaller final : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QString applicationPath READ applicationPath CONSTANT)

public:
    explicit ApplicationUninstaller(QObject *parent = nullptr);

    QString applicationPath() const;
    Q_INVOKABLE QString uninstall();

private:
    QString m_applicationPath;
    quint64 m_bundleDevice = 0;
    quint64 m_bundleInode = 0;
};
