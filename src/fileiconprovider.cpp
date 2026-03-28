#include "fileiconprovider.h"

#include <QFileInfo>
#include <QUrl>

FileIconProvider::FileIconProvider()
    : QQuickImageProvider(QQuickImageProvider::Pixmap)
{
}

QPixmap FileIconProvider::requestPixmap(const QString &id, QSize *size, const QSize &requestedSize)
{
    const QString decodedPath = QUrl::fromPercentEncoding(id.toUtf8());
    const QFileInfo fileInfo(decodedPath);

    QIcon icon;
    if (fileInfo.exists()) {
        icon = m_iconProvider.icon(fileInfo);
    } else {
        icon = m_iconProvider.icon(QFileIconProvider::Folder);
    }

    const QSize finalSize = requestedSize.isValid() ? requestedSize : QSize(32, 32);
    const QPixmap pixmap = icon.pixmap(finalSize);

    if (size) {
        *size = pixmap.size();
    }

    return pixmap;
}

