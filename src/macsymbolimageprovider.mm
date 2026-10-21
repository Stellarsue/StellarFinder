#include "macsymbolimageprovider.h"

#include <QColor>
#include <QImage>
#include <QSize>
#include <QStringList>
#include <QUrl>

#ifdef Q_OS_MACOS
#import <AppKit/AppKit.h>
#endif

namespace {

struct SymbolRequest {
    QString symbolName;
    int pointSize = 18;
    QString weight = QStringLiteral("regular");
    QColor color = QColor(QStringLiteral("#6E6E73"));
    QString fallbackSymbolName = QStringLiteral("questionmark.circle");
};

SymbolRequest parseRequest(const QString &id)
{
    const QStringList parts = id.split(u'/');

    SymbolRequest request;
    request.symbolName = QUrl::fromPercentEncoding(parts.value(0).toUtf8());

    bool sizeOk = false;
    const int pointSize = parts.value(1).toInt(&sizeOk);
    if (sizeOk && pointSize > 0) {
        request.pointSize = pointSize;
    }

    if (!parts.value(2).isEmpty()) {
        request.weight = parts.value(2).toLower();
    }

    if (!parts.value(3).isEmpty()) {
        const QColor parsedColor(QStringLiteral("#") + parts.value(3));
        if (parsedColor.isValid()) {
            request.color = parsedColor;
        }
    }

    if (!parts.value(4).isEmpty()) {
        request.fallbackSymbolName = QUrl::fromPercentEncoding(parts.value(4).toUtf8());
    }

    return request;
}

QImage transparentImage(const QSize &size)
{
    const QSize safeSize(qMax(1, size.width()), qMax(1, size.height()));
    QImage image(safeSize, QImage::Format_ARGB32_Premultiplied);
    image.fill(Qt::transparent);
    return image;
}

#ifdef Q_OS_MACOS

NSFontWeight fontWeightForString(const QString &weight)
{
    if (weight == QStringLiteral("ultralight")) {
        return NSFontWeightUltraLight;
    }
    if (weight == QStringLiteral("thin")) {
        return NSFontWeightThin;
    }
    if (weight == QStringLiteral("light")) {
        return NSFontWeightLight;
    }
    if (weight == QStringLiteral("medium")) {
        return NSFontWeightMedium;
    }
    if (weight == QStringLiteral("semibold")) {
        return NSFontWeightSemibold;
    }
    if (weight == QStringLiteral("bold")) {
        return NSFontWeightBold;
    }
    if (weight == QStringLiteral("heavy")) {
        return NSFontWeightHeavy;
    }
    if (weight == QStringLiteral("black")) {
        return NSFontWeightBlack;
    }

    return NSFontWeightRegular;
}

NSImageSymbolScale symbolScaleForPointSize(const int pointSize)
{
    if (pointSize <= 14) {
        return NSImageSymbolScaleSmall;
    }
    if (pointSize >= 22) {
        return NSImageSymbolScaleLarge;
    }

    return NSImageSymbolScaleMedium;
}

NSImage *configuredSymbolImage(const QString &name, const int pointSize, const QString &weight)
{
    if (name.isEmpty()) {
        return nil;
    }

    if (@available(macOS 11.0, *)) {
        NSString *nativeName = name.toNSString();
        NSImage *image = [NSImage imageWithSystemSymbolName:nativeName accessibilityDescription:nil];
        if (!image) {
            return nil;
        }

        NSImageSymbolConfiguration *configuration =
            [NSImageSymbolConfiguration configurationWithPointSize:pointSize
                                                            weight:fontWeightForString(weight)
                                                             scale:symbolScaleForPointSize(pointSize)];
        NSImage *configuredImage = [image imageWithSymbolConfiguration:configuration];
        return configuredImage ? configuredImage : image;
    }

    return nil;
}

NSColor *nsColorFromQColor(const QColor &color)
{
    return [NSColor colorWithSRGBRed:color.redF()
                               green:color.greenF()
                                blue:color.blueF()
                               alpha:color.alphaF()];
}

NSImage *tintedImage(NSImage *source, const QSize &size, const QColor &color)
{
    if (!source) {
        return nil;
    }

    const NSSize targetSize = NSMakeSize(size.width(), size.height());
    NSImage *canvas = [[NSImage alloc] initWithSize:targetSize];
    const NSSize sourceSize = source.size;

    NSRect drawRect = NSMakeRect(0.0, 0.0, targetSize.width, targetSize.height);
    if (sourceSize.width > 0.0 && sourceSize.height > 0.0) {
        const CGFloat widthScale = targetSize.width / sourceSize.width;
        const CGFloat heightScale = targetSize.height / sourceSize.height;
        const CGFloat scale = MIN(widthScale, heightScale);
        const CGFloat fittedWidth = sourceSize.width * scale;
        const CGFloat fittedHeight = sourceSize.height * scale;
        drawRect = NSMakeRect((targetSize.width - fittedWidth) * 0.5,
                              (targetSize.height - fittedHeight) * 0.5,
                              fittedWidth,
                              fittedHeight);
    }

    [canvas lockFocus];
    [[NSGraphicsContext currentContext] setImageInterpolation:NSImageInterpolationHigh];
    [source drawInRect:drawRect
              fromRect:NSZeroRect
             operation:NSCompositingOperationSourceOver
              fraction:1.0];
    [nsColorFromQColor(color) set];
    NSRectFillUsingOperation(NSMakeRect(0.0, 0.0, targetSize.width, targetSize.height),
                             NSCompositingOperationSourceIn);
    [canvas unlockFocus];

    return canvas;
}

QImage qImageFromNSImage(NSImage *image)
{
    if (!image) {
        return {};
    }

    CGImageRef cgImage = [image CGImageForProposedRect:nullptr context:nil hints:nil];
    if (!cgImage) {
        return {};
    }

    NSBitmapImageRep *bitmap = [[NSBitmapImageRep alloc] initWithCGImage:cgImage];
    NSData *data = [bitmap representationUsingType:NSBitmapImageFileTypePNG properties:@{}];
    if (!data) {
        return {};
    }

    QImage imageOut;
    imageOut.loadFromData(QByteArray(static_cast<const char *>(data.bytes),
                                     static_cast<qsizetype>(data.length)),
                          "PNG");
    return imageOut;
}

#endif

} // namespace

MacSymbolImageProvider::MacSymbolImageProvider()
    : QQuickImageProvider(QQuickImageProvider::Image)
{
}

QImage MacSymbolImageProvider::requestImage(const QString &id,
                                            QSize *size,
                                            const QSize &requestedSize)
{
    const SymbolRequest request = parseRequest(id);
    const QSize targetSize = requestedSize.isValid()
                                 ? requestedSize
                                 : QSize(request.pointSize, request.pointSize);

    if (size) {
        *size = targetSize;
    }

#ifdef Q_OS_MACOS
    @autoreleasepool {
        NSImage *symbol = configuredSymbolImage(request.symbolName, request.pointSize, request.weight);
        if (!symbol && request.fallbackSymbolName != request.symbolName) {
            symbol = configuredSymbolImage(request.fallbackSymbolName, request.pointSize, request.weight);
        }

        const QImage renderedImage = qImageFromNSImage(tintedImage(symbol, targetSize, request.color));
        if (!renderedImage.isNull()) {
            return renderedImage;
        }
    }
#endif

    return transparentImage(targetSize);
}
