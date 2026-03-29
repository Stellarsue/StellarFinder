#pragma once

#include <QNetworkAccessManager>
#include <QObject>
#include <QSqlDatabase>

class QNetworkReply;

class LicenseManager : public QObject
{
    Q_OBJECT
    Q_PROPERTY(bool authorized READ authorized NOTIFY authorizationChanged)
    Q_PROPERTY(bool busy READ busy NOTIFY busyChanged)
    Q_PROPERTY(bool startupCheckCompleted READ startupCheckCompleted NOTIFY startupCheckStateChanged)
    Q_PROPERTY(bool hasStoredLicense READ hasStoredLicense NOTIFY storedLicenseChanged)
    Q_PROPERTY(QString statusText READ statusText NOTIFY statusTextChanged)
    Q_PROPERTY(QString databasePath READ databasePath CONSTANT)
    Q_PROPERTY(QString storedLicenseKey READ storedLicenseKey NOTIFY storedLicenseChanged)
    Q_PROPERTY(QString storedMacAddress READ storedMacAddress NOTIFY storedLicenseChanged)
    Q_PROPERTY(QString lastValidatedAt READ lastValidatedAt NOTIFY storedLicenseChanged)

public:
    explicit LicenseManager(QObject *parent = nullptr);
    ~LicenseManager() override;

    bool authorized() const;
    bool busy() const;
    bool startupCheckCompleted() const;
    bool hasStoredLicense() const;
    QString statusText() const;
    QString databasePath() const;
    QString storedLicenseKey() const;
    QString storedMacAddress() const;
    QString lastValidatedAt() const;

    Q_INVOKABLE void performStartupCheck();
    Q_INVOKABLE void validateAndStore(const QString &licenseKey, const QString &macAddress);

signals:
    void authorizationChanged();
    void busyChanged();
    void startupCheckStateChanged();
    void statusTextChanged();
    void storedLicenseChanged();
    void validationFinished(bool success, const QString &message);
    void startupCheckFinished(bool success, const QString &message);

private:
    bool openDatabase();
    bool initializeSchema();
    void loadStoredState();
    void sendValidationRequest(const QString &licenseKey, const QString &macAddress, bool startupCheck);
    void handleValidationReply(QNetworkReply *reply,
                               const QString &licenseKey,
                               const QString &macAddress,
                               bool startupCheck);
    void saveState(const QString &licenseKey,
                   const QString &macAddress,
                   bool authorized,
                   const QString &status,
                   const QString &message);
    QString defaultDatabasePath() const;
    QString machineMacAddress() const;
    void setAuthorized(bool authorized);
    void setBusy(bool busy);
    void setStartupCheckCompleted(bool completed);
    void setStatusText(const QString &text);

    QSqlDatabase m_database;
    QString m_connectionName;
    QString m_databasePath;
    QNetworkAccessManager m_networkAccessManager;
    QString m_storedLicenseKey;
    QString m_storedMacAddress;
    QString m_lastValidatedAt;
    QString m_statusText;
    bool m_authorized = false;
    bool m_busy = false;
    bool m_startupCheckCompleted = false;
};
