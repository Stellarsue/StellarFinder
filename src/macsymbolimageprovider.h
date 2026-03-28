#pragma once

#include <QQuickImageProvider>

class MacSymbolImageProvider : public QQuickImageProvider
{
public:
    MacSymbolImageProvider();

    QImage requestImage(const QString &id, QSize *size, const QSize &requestedSize) override;
};

