#include "licensemanager.h"

#include <QDateTime>
#include <QDir>
#include <QFileInfo>
#include <QJsonDocument>
#include <QJsonObject>
#include <QNetworkInterface>
#include <QNetworkReply>
#include <QNetworkRequest>
#include <QSqlError>
#include <QSqlQuery>
#include <QStandardPaths>
#include <QUrl>

namespace {

const QString kLicenseApiUrl = QStringLiteral("http://43.143.209.246:6004/v1/licenses/validate");

QString normalizedTimestamp(const QDateTime &dateTime)
{
    return dateTime.toUTC().toString(Qt::ISODate);
}

bool executeStatement(QSqlQuery &query, const QString &statement, QString *errorMessage = nullptr)
{
    if (query.exec(statement)) {
        return true;
    }

    if (errorMessage) {
        *errorMessage = query.lastError().text();
    }
    return false;
}

QString responseMessage(const QJsonObject &object, const QString &fallbackText)
{
    const QString message = object.value(QStringLiteral("message")).toString();
    if (!message.isEmpty()) {
        return message;
    }

    const QString error = object.value(QStringLiteral("error")).toString();
    if (!error.isEmpty()) {
        return error;
    }

    const QString detail = object.value(QStringLiteral("detail")).toString();
    if (!detail.isEmpty()) {
        return detail;
    }

    const QString status = object.value(QStringLiteral("status")).toString();
    if (!status.isEmpty()) {
        return status;
    }

    return fallbackText;
}

QString normalizedMacAddress(const QString &value)
{
    const QString upper = value.trimmed().toUpper();
    if (upper.isEmpty() || upper == QStringLiteral("00:00:00:00:00:00")) {
        return {};
    }
    return upper;
}

} // namespace

LicenseManager::LicenseManager(QObject *parent)
    : QObject(parent)
    , m_connectionName(QStringLiteral("license_state_%1")
                           .arg(reinterpret_cast<quintptr>(this), 0, 16))
    , m_databasePath(defaultDatabasePath())
{
    if (openDatabase()) {
        loadStoredState();
        if (m_storedLicenseKey.isEmpty()) {
            setStatusText(QStringLiteral("未发现本地授权记录，请先完成授权。"));
        } else {
            setStatusText(QStringLiteral("已加载本地授权记录，等待启动鉴权。"));
        }
    } else {
        setStatusText(QStringLiteral("授权数据库初始化失败。"));
    }
}

LicenseManager::~LicenseManager()
{
    const QString connectionName = m_connectionName;
    if (m_database.isValid()) {
        m_database.close();
    }
    m_database = {};
    QSqlDatabase::removeDatabase(connectionName);
}

bool LicenseManager::authorized() const
{
    return m_authorized;
}

bool LicenseManager::busy() const
{
    return m_busy;
}

bool LicenseManager::startupCheckCompleted() const
{
    return m_startupCheckCompleted;
}

bool LicenseManager::hasStoredLicense() const
{
    return !m_storedLicenseKey.isEmpty();
}

QString LicenseManager::statusText() const
{
    return m_statusText;
}

QString LicenseManager::databasePath() const
{
    return m_databasePath;
}

QString LicenseManager::storedLicenseKey() const
{
    return m_storedLicenseKey;
}

QString LicenseManager::storedMacAddress() const
{
    return m_storedMacAddress;
}

QString LicenseManager::lastValidatedAt() const
{
    return m_lastValidatedAt;
}

void LicenseManager::performStartupCheck()
{
    if (m_busy) {
        return;
    }

    if (!openDatabase()) {
        setAuthorized(false);
        setStartupCheckCompleted(true);
        const QString message = QStringLiteral("本地授权数据库不可用，无法完成启动鉴权。");
        setStatusText(message);
        emit startupCheckFinished(false, message);
        return;
    }

    loadStoredState();
    if (m_storedLicenseKey.isEmpty()) {
        setAuthorized(false);
        setStartupCheckCompleted(true);
        const QString message = QStringLiteral("未发现本地授权记录，请先完成授权。");
        setStatusText(message);
        emit startupCheckFinished(false, message);
        return;
    }

    setStartupCheckCompleted(false);
    setBusy(true);
    setStatusText(QStringLiteral("正在检查本地授权，请稍候..."));
    const QString macAddress = !m_storedMacAddress.isEmpty() ? m_storedMacAddress : machineMacAddress();
    sendValidationRequest(m_storedLicenseKey, macAddress, true);
}

void LicenseManager::validateAndStore(const QString &licenseKey, const QString &macAddress)
{
    if (m_busy) {
        return;
    }

    const QString trimmedLicenseKey = licenseKey.trimmed();
    const QString normalizedMac = normalizedMacAddress(macAddress);
    if (trimmedLicenseKey.isEmpty() || normalizedMac.isEmpty()) {
        const QString message = QStringLiteral("授权码或设备 MAC 地址无效。");
        setAuthorized(false);
        setStatusText(message);
        emit validationFinished(false, message);
        return;
    }

    setBusy(true);
    setStatusText(QStringLiteral("正在验证授权..."));
    sendValidationRequest(trimmedLicenseKey, normalizedMac, false);
}

bool LicenseManager::openDatabase()
{
    if (m_database.isValid() && m_database.isOpen()) {
        return true;
    }

    const QFileInfo databaseInfo(m_databasePath);
    QDir().mkpath(databaseInfo.absolutePath());

    if (!m_database.isValid()) {
        m_database = QSqlDatabase::addDatabase(QStringLiteral("QSQLITE"), m_connectionName);
        m_database.setDatabaseName(m_databasePath);
    }

    if (!m_database.open()) {
        return false;
    }

    return initializeSchema();
}

bool LicenseManager::initializeSchema()
{
    QSqlQuery query(m_database);
    QString errorMessage;

    if (!executeStatement(query, QStringLiteral("PRAGMA journal_mode=WAL"), &errorMessage)
        || !executeStatement(query, QStringLiteral("PRAGMA synchronous=NORMAL"), &errorMessage)
        || !executeStatement(query,
                             QStringLiteral(
                                 "CREATE TABLE IF NOT EXISTS license_state ("
                                 "id INTEGER PRIMARY KEY CHECK(id = 1),"
                                 "license_key TEXT,"
                                 "mac_address TEXT,"
                                 "authorized INTEGER NOT NULL DEFAULT 0,"
                                 "status TEXT,"
                                 "last_message TEXT,"
                                 "validated_at_utc TEXT,"
                                 "last_checked_at_utc TEXT)"),
                             &errorMessage)) {
        return false;
    }

    return true;
}

void LicenseManager::loadStoredState()
{
    if (!openDatabase()) {
        return;
    }

    QSqlQuery query(m_database);
    query.prepare(QStringLiteral(
        "SELECT license_key, mac_address, authorized, status, validated_at_utc, last_message "
        "FROM license_state WHERE id = 1"));
    if (!query.exec() || !query.next()) {
        m_storedLicenseKey.clear();
        m_storedMacAddress.clear();
        m_lastValidatedAt.clear();
        emit storedLicenseChanged();
        return;
    }

    m_storedLicenseKey = query.value(0).toString();
    m_storedMacAddress = query.value(1).toString();
    m_lastValidatedAt = query.value(4).toString();
    setAuthorized(query.value(2).toInt() != 0);
    const QString lastMessage = query.value(5).toString();
    if (!lastMessage.isEmpty()) {
        setStatusText(lastMessage);
    }
    emit storedLicenseChanged();
}

void LicenseManager::sendValidationRequest(const QString &licenseKey,
                                           const QString &macAddress,
                                           bool startupCheck)
{
    QNetworkRequest request{QUrl(kLicenseApiUrl)};
    request.setHeader(QNetworkRequest::ContentTypeHeader, QStringLiteral("application/json"));

    QJsonObject payload;
    payload.insert(QStringLiteral("license_key"), licenseKey);
    payload.insert(QStringLiteral("mac_address"), macAddress);

    QNetworkReply *reply =
        m_networkAccessManager.post(request, QJsonDocument(payload).toJson(QJsonDocument::Compact));
    connect(reply,
            &QNetworkReply::finished,
            this,
            [this, reply, licenseKey, macAddress, startupCheck]() {
                handleValidationReply(reply, licenseKey, macAddress, startupCheck);
            });
}

void LicenseManager::handleValidationReply(QNetworkReply *reply,
                                           const QString &licenseKey,
                                           const QString &macAddress,
                                           bool startupCheck)
{
    const QByteArray responseBytes = reply->readAll();
    const int httpStatus = reply->attribute(QNetworkRequest::HttpStatusCodeAttribute).toInt();
    QJsonObject object;
    const QJsonDocument document = QJsonDocument::fromJson(responseBytes);
    if (document.isObject()) {
        object = document.object();
    }

    const bool ok = httpStatus >= 200 && httpStatus < 300
                    && object.value(QStringLiteral("ok")).toBool()
                    && object.value(QStringLiteral("valid")).toBool();

    QString message;
    QString status = object.value(QStringLiteral("status")).toString();
    if (ok) {
        const QString boundMac = normalizedMacAddress(object.value(QStringLiteral("mac_address")).toString());
        const QString persistedMac = boundMac.isEmpty() ? macAddress : boundMac;
        message = startupCheck ? QStringLiteral("启动鉴权通过。")
                               : QStringLiteral("授权成功：%1").arg(status.isEmpty() ? QStringLiteral("active") : status);
        saveState(licenseKey,
                  persistedMac,
                  true,
                  status.isEmpty() ? QStringLiteral("active") : status,
                  message);
        setAuthorized(true);
        setStatusText(message);
    } else {
        if (status == QStringLiteral("machine_mismatch")) {
            message = QStringLiteral("鉴权失败：当前设备与已绑定设备不一致。");
        } else {
            message = QStringLiteral("鉴权失败：%1")
                          .arg(responseMessage(object,
                                               reply->error() == QNetworkReply::NoError
                                                   ? QStringLiteral("服务端返回异常。")
                                                   : reply->errorString()));
        }
        saveState(licenseKey, macAddress, false, status, message);
        setAuthorized(false);
        setStatusText(message);
    }

    setBusy(false);
    if (startupCheck) {
        setStartupCheckCompleted(true);
        emit startupCheckFinished(ok, message);
    } else {
        emit validationFinished(ok, message);
    }

    reply->deleteLater();
}

void LicenseManager::saveState(const QString &licenseKey,
                               const QString &macAddress,
                               bool authorized,
                               const QString &status,
                               const QString &message)
{
    if (!openDatabase()) {
        return;
    }

    const QString timestamp = normalizedTimestamp(QDateTime::currentDateTimeUtc());
    QSqlQuery query(m_database);
    query.prepare(QStringLiteral(
        "INSERT INTO license_state (id, license_key, mac_address, authorized, status, last_message, "
        "validated_at_utc, last_checked_at_utc) "
        "VALUES (1, :license_key, :mac_address, :authorized, :status, :last_message, :validated_at, :last_checked) "
        "ON CONFLICT(id) DO UPDATE SET "
        "license_key = excluded.license_key, "
        "mac_address = excluded.mac_address, "
        "authorized = excluded.authorized, "
        "status = excluded.status, "
        "last_message = excluded.last_message, "
        "validated_at_utc = excluded.validated_at_utc, "
        "last_checked_at_utc = excluded.last_checked_at_utc"));
    query.bindValue(QStringLiteral(":license_key"), licenseKey);
    query.bindValue(QStringLiteral(":mac_address"), macAddress);
    query.bindValue(QStringLiteral(":authorized"), authorized ? 1 : 0);
    query.bindValue(QStringLiteral(":status"), status);
    query.bindValue(QStringLiteral(":last_message"), message);
    query.bindValue(QStringLiteral(":validated_at"), authorized ? timestamp : m_lastValidatedAt);
    query.bindValue(QStringLiteral(":last_checked"), timestamp);
    query.exec();

    m_storedLicenseKey = licenseKey;
    m_storedMacAddress = macAddress;
    if (authorized) {
        m_lastValidatedAt = timestamp;
    }
    emit storedLicenseChanged();
}

QString LicenseManager::defaultDatabasePath() const
{
    QString basePath = QStandardPaths::writableLocation(QStandardPaths::AppLocalDataLocation);
    if (basePath.isEmpty()) {
        basePath = QDir::homePath() + QStringLiteral("/.stellarfinder");
    }

    return QDir(basePath).filePath(QStringLiteral("license_state.sqlite"));
}

QString LicenseManager::machineMacAddress() const
{
    const QList<QNetworkInterface> interfaces = QNetworkInterface::allInterfaces();
    for (const QNetworkInterface &iface : interfaces) {
        if (!iface.flags().testFlag(QNetworkInterface::IsUp)
            || !iface.flags().testFlag(QNetworkInterface::IsRunning)
            || iface.flags().testFlag(QNetworkInterface::IsLoopBack)) {
            continue;
        }

        const QString mac = normalizedMacAddress(iface.hardwareAddress());
        if (!mac.isEmpty()) {
            return mac;
        }
    }

    for (const QNetworkInterface &iface : interfaces) {
        if (iface.flags().testFlag(QNetworkInterface::IsLoopBack)) {
            continue;
        }

        const QString mac = normalizedMacAddress(iface.hardwareAddress());
        if (!mac.isEmpty()) {
            return mac;
        }
    }

    return {};
}

void LicenseManager::setAuthorized(bool authorized)
{
    if (m_authorized == authorized) {
        return;
    }

    m_authorized = authorized;
    emit authorizationChanged();
}

void LicenseManager::setBusy(bool busy)
{
    if (m_busy == busy) {
        return;
    }

    m_busy = busy;
    emit busyChanged();
}

void LicenseManager::setStartupCheckCompleted(bool completed)
{
    if (m_startupCheckCompleted == completed) {
        return;
    }

    m_startupCheckCompleted = completed;
    emit startupCheckStateChanged();
}

void LicenseManager::setStatusText(const QString &text)
{
    if (m_statusText == text) {
        return;
    }

    m_statusText = text;
    emit statusTextChanged();
}
