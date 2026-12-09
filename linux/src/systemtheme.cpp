#include "systemtheme.h"

#include <QDBusArgument>
#include <QDBusConnection>
#include <QDBusMessage>
#include <QDBusReply>
#include <QDBusVariant>
#include <QFontDatabase>
#include <QFontInfo>
#include <QGuiApplication>
#include <QPalette>
#include <QtMath>

namespace {

const QString PortalService = QStringLiteral("org.freedesktop.portal.Desktop");
const QString PortalPath = QStringLiteral("/org/freedesktop/portal/desktop");
const QString PortalInterface = QStringLiteral("org.freedesktop.portal.Settings");
const QString Appearance = QStringLiteral("org.freedesktop.appearance");
const QString GnomeInterface = QStringLiteral("org.gnome.desktop.interface");
const QColor DefaultAccent(0x35, 0x84, 0xe4);

QVariant unwrap(QVariant value) {
    while (value.canConvert<QDBusVariant>() && value.userType() == qMetaTypeId<QDBusVariant>())
        value = value.value<QDBusVariant>().variant();
    return value;
}

enum class Portal { Missing, Answered };

// ReadOne (Settings v2) first, then the deprecated Read. A short timeout keeps
// a stalled portal from freezing startup.
QVariant portalSetting(const QString &nameSpace, const QString &key, Portal *portal) {
    const QDBusConnection bus = QDBusConnection::sessionBus();
    if (!bus.isConnected())
        return {};
    for (const QString &method : {QStringLiteral("ReadOne"), QStringLiteral("Read")}) {
        QDBusMessage request = QDBusMessage::createMethodCall(PortalService, PortalPath, PortalInterface, method);
        request << nameSpace << key;
        const QDBusMessage reply = bus.call(request, QDBus::Block, 200);
        if (reply.type() == QDBusMessage::ReplyMessage && !reply.arguments().isEmpty()) {
            *portal = Portal::Answered;
            return unwrap(reply.arguments().constFirst());
        }
        const QString error = reply.errorName();
        if (error == QLatin1String("org.freedesktop.portal.Error.NotFound")) {
            *portal = Portal::Answered;
            return {};
        }
        if (error != QLatin1String("org.freedesktop.DBus.Error.UnknownMethod"))
            return {};
    }
    return {};
}

QColor withAlpha(QColor color, qreal alpha) {
    color.setAlphaF(alpha);
    return color;
}

// Keep the accent readable as text on the current background.
QColor readableAccent(const QColor &accent, bool dark) {
    float h, s, l, a;
    accent.getHslF(&h, &s, &l, &a);
    if (dark)
        l = qMax(l, 0.68f);
    else
        l = qMin(l, 0.42f);
    return QColor::fromHslF(h < 0 ? 0 : h, s, l);
}

qreal luminance(const QColor &c) {
    return 0.2126 * c.redF() + 0.7152 * c.greenF() + 0.0722 * c.blueF();
}

}

SystemTheme::SystemTheme(QObject *parent) : QObject(parent) {
    const QFont ui = QFontDatabase::systemFont(QFontDatabase::GeneralFont);
    const QFont mono = QFontDatabase::systemFont(QFontDatabase::FixedFont);
    m_uiFamily = ui.family();
    m_monoFamily = mono.family();
    const int base = qBound(11, QFontInfo(ui).pixelSize(), 24);
    m_fontMd = base;
    m_fontXs = qRound(base * 0.78);
    m_fontSm = qRound(base * 0.88);
    m_fontLg = qRound(base * 1.15);
    m_fontXl = qRound(base * 1.6);
    m_fontCode = qRound(base * 0.9);

    m_forced = qEnvironmentVariable("TYPO_GUI_COLOR_SCHEME").toLower();

    QDBusConnection::sessionBus().connect(PortalService, PortalPath, PortalInterface,
                                          QStringLiteral("SettingChanged"), this,
                                          SLOT(handlePortalSettingChanged(QString, QString, QDBusVariant)));
    refresh();
}

QColor SystemTheme::accentFromPortal(const QVariant &value, bool *valid) {
    *valid = false;
    const QVariant v = unwrap(value);
    if (v.userType() != qMetaTypeId<QDBusArgument>())
        return {};
    const QDBusArgument arg = v.value<QDBusArgument>();
    double r = -1, g = -1, b = -1;
    arg.beginStructure();
    arg >> r >> g >> b;
    arg.endStructure();
    // Out-of-range channels mean "no accent set".
    if (r < 0 || r > 1 || g < 0 || g > 1 || b < 0 || b > 1)
        return {};
    *valid = true;
    return QColor::fromRgbF(r, g, b);
}

void SystemTheme::refresh() {
    Portal portal = Portal::Missing;
    const QVariant scheme = portalSetting(Appearance, QStringLiteral("color-scheme"), &portal);
    const uint schemeValue = scheme.isValid() ? scheme.toUInt() : 0;

    if (m_forced == QLatin1String("dark") || m_forced == QLatin1String("light")) {
        m_dark = m_forced == QLatin1String("dark");
        m_source = QStringLiteral("override");
    } else if (schemeValue == 1 || schemeValue == 2) {
        m_dark = schemeValue == 1;
        m_source = QStringLiteral("portal");
    } else {
        const QColor window = QGuiApplication::palette().color(QPalette::Window);
        m_dark = window.lightness() < 128;
        m_source = QStringLiteral("palette");
    }

    bool accentValid = false;
    if (portal == Portal::Answered) {
        Portal ignored = Portal::Missing;
        m_systemAccent = accentFromPortal(portalSetting(Appearance, QStringLiteral("accent-color"), &ignored), &accentValid);
        if (!accentValid)
            m_systemAccent = DefaultAccent;
        const QVariant animations = portalSetting(GnomeInterface, QStringLiteral("enable-animations"), &ignored);
        m_reducedMotion = animations.isValid() && !animations.toBool();
    } else {
        m_systemAccent = QGuiApplication::palette().color(QPalette::Highlight);
        if (!m_systemAccent.isValid())
            m_systemAccent = DefaultAccent;
    }
    if (qEnvironmentVariableIsSet("TYPO_GUI_REDUCED_MOTION"))
        m_reducedMotion = qEnvironmentVariable("TYPO_GUI_REDUCED_MOTION") != QLatin1String("0");

    rebuild();
}

void SystemTheme::setColorScheme(const QString &scheme) {
    m_forced = scheme.toLower();
    refresh();
}

void SystemTheme::handlePortalSettingChanged(const QString &nameSpace, const QString &key, const QDBusVariant &) {
    if ((nameSpace == Appearance && (key == QLatin1String("color-scheme") || key == QLatin1String("accent-color")))
        || (nameSpace == GnomeInterface && key == QLatin1String("enable-animations")))
        refresh();
}

void SystemTheme::rebuild() {
    // Keep a pale or near-black system accent usable for focus rings and fills.
    QColor accent = m_systemAccent;
    float h, s, l, a;
    accent.getHslF(&h, &s, &l, &a);
    if (m_dark && l < 0.45f)
        accent = QColor::fromHslF(h < 0 ? 0 : h, s, 0.55f);
    else if (!m_dark && l > 0.6f)
        accent = QColor::fromHslF(h < 0 ? 0 : h, s, 0.48f);

    if (m_dark) {
        m_bg = QColor(0x1c, 0x1d, 0x21);
        m_sunken = QColor(0x17, 0x18, 0x1b);
        m_surface = QColor(0x23, 0x24, 0x29);
        m_raised = QColor(0x2b, 0x2c, 0x32);
        m_border = QColor(0x2f, 0x31, 0x37);
        m_borderStrong = QColor(0x3e, 0x41, 0x49);
        m_text = QColor(0xe6, 0xe7, 0xeb);
        m_muted = QColor(0xa0, 0xa3, 0xad);
        m_faint = QColor(0x6e, 0x71, 0x7b);
        m_hover = withAlpha(Qt::white, 0.045);
        m_danger = QColor(0xef, 0x6f, 0x77);
        m_ok = QColor(0x63, 0xd0, 0x8e);
        m_warn = QColor(0xe9, 0xb4, 0x4c);
        m_accentSoft = withAlpha(accent, 0.20);
        m_insBg = withAlpha(accent, 0.30);
        m_insLine = withAlpha(accent, 0.09);
        m_delBg = withAlpha(m_danger, 0.28);
        m_delLine = withAlpha(m_danger, 0.08);
        m_shadow = withAlpha(Qt::black, 0.55);
    } else {
        m_bg = QColor(0xf7, 0xf7, 0xf8);
        m_sunken = QColor(0xef, 0xef, 0xf1);
        m_surface = QColor(0xff, 0xff, 0xff);
        m_raised = QColor(0xff, 0xff, 0xff);
        m_border = QColor(0xe2, 0xe2, 0xe6);
        m_borderStrong = QColor(0xcc, 0xcc, 0xd2);
        m_text = QColor(0x1f, 0x20, 0x24);
        m_muted = QColor(0x5c, 0x5f, 0x67);
        m_faint = QColor(0x8c, 0x8f, 0x97);
        m_hover = withAlpha(Qt::black, 0.04);
        m_danger = QColor(0xd2, 0x37, 0x44);
        m_ok = QColor(0x1f, 0x9d, 0x55);
        m_warn = QColor(0xb4, 0x74, 0x00);
        m_accentSoft = withAlpha(accent, 0.12);
        m_insBg = withAlpha(accent, 0.20);
        m_insLine = withAlpha(accent, 0.06);
        m_delBg = withAlpha(m_danger, 0.16);
        m_delLine = withAlpha(m_danger, 0.05);
        m_shadow = withAlpha(Qt::black, 0.22);
    }
    m_accent = accent;
    m_focus = accent;
    m_accentFg = readableAccent(accent, m_dark);
    m_accentText = luminance(accent) > 0.62 ? QColor(0x14, 0x15, 0x18) : QColor(Qt::white);
    emit changed();
}
