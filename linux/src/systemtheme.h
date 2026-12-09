#pragma once

#include <QColor>
#include <QObject>

class QDBusVariant;

// Design tokens derived from the desktop: XDG portal color-scheme and
// accent-color (live), falling back to the Qt palette; system UI and
// monospace fonts with a type scale relative to the system font size.
class SystemTheme : public QObject {
    Q_OBJECT
    Q_PROPERTY(bool dark READ dark NOTIFY changed)
    Q_PROPERTY(QString source READ source NOTIFY changed)
    Q_PROPERTY(QColor bg MEMBER m_bg NOTIFY changed)
    Q_PROPERTY(QColor surface MEMBER m_surface NOTIFY changed)
    Q_PROPERTY(QColor raised MEMBER m_raised NOTIFY changed)
    Q_PROPERTY(QColor sunken MEMBER m_sunken NOTIFY changed)
    Q_PROPERTY(QColor border MEMBER m_border NOTIFY changed)
    Q_PROPERTY(QColor borderStrong MEMBER m_borderStrong NOTIFY changed)
    Q_PROPERTY(QColor text MEMBER m_text NOTIFY changed)
    Q_PROPERTY(QColor muted MEMBER m_muted NOTIFY changed)
    Q_PROPERTY(QColor faint MEMBER m_faint NOTIFY changed)
    Q_PROPERTY(QColor accent MEMBER m_accent NOTIFY changed)
    Q_PROPERTY(QColor accentText MEMBER m_accentText NOTIFY changed)
    Q_PROPERTY(QColor accentFg MEMBER m_accentFg NOTIFY changed)
    Q_PROPERTY(QColor accentSoft MEMBER m_accentSoft NOTIFY changed)
    Q_PROPERTY(QColor hover MEMBER m_hover NOTIFY changed)
    Q_PROPERTY(QColor insBg MEMBER m_insBg NOTIFY changed)
    Q_PROPERTY(QColor delBg MEMBER m_delBg NOTIFY changed)
    Q_PROPERTY(QColor delLine MEMBER m_delLine NOTIFY changed)
    Q_PROPERTY(QColor insLine MEMBER m_insLine NOTIFY changed)
    Q_PROPERTY(QColor danger MEMBER m_danger NOTIFY changed)
    Q_PROPERTY(QColor ok MEMBER m_ok NOTIFY changed)
    Q_PROPERTY(QColor warn MEMBER m_warn NOTIFY changed)
    Q_PROPERTY(QColor focus MEMBER m_focus NOTIFY changed)
    Q_PROPERTY(QColor shadow MEMBER m_shadow NOTIFY changed)
    Q_PROPERTY(QString uiFamily READ uiFamily CONSTANT)
    Q_PROPERTY(QString monoFamily READ monoFamily CONSTANT)
    Q_PROPERTY(int fontXs MEMBER m_fontXs CONSTANT)
    Q_PROPERTY(int fontSm MEMBER m_fontSm CONSTANT)
    Q_PROPERTY(int fontMd MEMBER m_fontMd CONSTANT)
    Q_PROPERTY(int fontLg MEMBER m_fontLg CONSTANT)
    Q_PROPERTY(int fontXl MEMBER m_fontXl CONSTANT)
    Q_PROPERTY(int fontCode MEMBER m_fontCode CONSTANT)
    Q_PROPERTY(bool reducedMotion READ reducedMotion NOTIFY changed)
    Q_PROPERTY(int motion READ motion NOTIFY changed)

public:
    explicit SystemTheme(QObject *parent = nullptr);

    bool dark() const { return m_dark; }
    QString source() const { return m_source; }
    QString uiFamily() const { return m_uiFamily; }
    QString monoFamily() const { return m_monoFamily; }
    bool reducedMotion() const { return m_reducedMotion; }
    // Animation duration in ms; 0 when the desktop asks for reduced motion.
    int motion() const { return m_reducedMotion ? 0 : 110; }

    // "dark", "light", or "" to follow the system again.
    Q_INVOKABLE void setColorScheme(const QString &scheme);

    static QColor accentFromPortal(const QVariant &value, bool *valid);

public slots:
    void refresh();

signals:
    void changed();

private slots:
    void handlePortalSettingChanged(const QString &nameSpace, const QString &key, const QDBusVariant &value);

private:
    void rebuild();

    QString m_forced;
    bool m_dark = true;
    QString m_source;
    QColor m_systemAccent;
    bool m_reducedMotion = false;

    QColor m_bg, m_surface, m_raised, m_sunken, m_border, m_borderStrong;
    QColor m_text, m_muted, m_faint;
    QColor m_accent, m_accentText, m_accentFg, m_accentSoft, m_hover;
    QColor m_insBg, m_delBg, m_insLine, m_delLine;
    QColor m_danger, m_ok, m_warn, m_focus, m_shadow;

    QString m_uiFamily;
    QString m_monoFamily;
    int m_fontXs = 11, m_fontSm = 12, m_fontMd = 14, m_fontLg = 16, m_fontXl = 21, m_fontCode = 13;
};
