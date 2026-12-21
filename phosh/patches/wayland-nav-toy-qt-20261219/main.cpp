/*
 * nav-toy-qt — minimal Qt 6 client for wp_navigation_intent_v1 (wayland-protocols #343 draft).
 *
 * Purpose: test vehicle for the per-surface protocol shape (get_navigation_intent(wl_surface),
 * set_availability request, intent event) using only Qt 6 native interfaces; it deliberately
 * does NOT patch Qt/QtWayland: it binds the global on the QWaylandDisplay connection Qt already
 * owns, takes each window's wl_surface via QNativeInterface::Private::QWaylandWindow::surface(),
 * and tracks surfaceCreated()/surfaceDestroyed() to create and destroy the per-surface object.
 *
 * Two pages (two QWindow, only the current page visible):
 *   page 0: back=unavailable forward=available
 *   page 1: back=available   forward=unavailable
 * Page switches send set_availability for every surface; an intent event switches the page
 * (back/forward whose direction is currently unavailable is ignored, as the protocol requires).
 *
 * Options:
 *   --check-ms N      print "post-start check: manager=... nav_object=..." after N ms (default 1500)
 *   --exit-after-ms N quit after N ms (default 0 = run until closed/killed)
 */
#include <cstdio>
#include <cstring>

#include <QCoreApplication>
#include <QGuiApplication>
#include <QWindow>
#include <QTimer>
#include <QDebug>

#include <QtGui/qguiapplication_platform.h>
#include <QtGui/qpa/qplatformwindow_p.h>

#include <wayland-client.h>

#include "nav-client.h"

namespace {

constexpr int kPageCount = 2;

using WlWindow = QNativeInterface::Private::QWaylandWindow;

struct Page {
    int index = 0;
    QWindow *window = nullptr;
    WlWindow *native = nullptr;
    wl_surface *surface = nullptr;
    wp_navigation_intent_v1 *nav = nullptr;
};

wl_display *g_display = nullptr;
wl_registry *g_registry = nullptr;
wp_navigation_intent_manager_v1 *g_manager = nullptr;
Page g_pages[kPageCount];
int g_currentPage = 0;

void attachNav(Page &p);
void setPage(int page);

void sendAvailability(Page &p)
{
    if (!p.nav)
        return;
    const uint32_t back = g_currentPage > 0 ? WP_NAVIGATION_INTENT_V1_AVAILABILITY_AVAILABLE
                                             : WP_NAVIGATION_INTENT_V1_AVAILABILITY_UNAVAILABLE;
    const uint32_t forward = g_currentPage < kPageCount - 1
            ? WP_NAVIGATION_INTENT_V1_AVAILABILITY_AVAILABLE
            : WP_NAVIGATION_INTENT_V1_AVAILABILITY_UNAVAILABLE;
    wp_navigation_intent_v1_set_availability(p.nav,
        WP_NAVIGATION_INTENT_V1_DIRECTION_BACK, back);
    wp_navigation_intent_v1_set_availability(p.nav,
        WP_NAVIGATION_INTENT_V1_DIRECTION_FORWARD, forward);
    wl_display_flush(g_display);
}

void handleIntent(void *data, wp_navigation_intent_v1 *nav, uint32_t direction)
{
    Q_UNUSED(nav);
    Page *p = static_cast<Page *>(data);
    const bool back = direction == WP_NAVIGATION_INTENT_V1_DIRECTION_BACK;
    qInfo().noquote() << QStringLiteral("intent: %1 (page %2, current page %3)")
        .arg(back ? QStringLiteral("back") : QStringLiteral("forward"))
        .arg(p->index).arg(g_currentPage);
    if (back) {
        if (g_currentPage > 0)
            setPage(g_currentPage - 1);
        else
            qInfo() << "ignored: back is unavailable on page" << g_currentPage;
    } else {
        if (g_currentPage < kPageCount - 1)
            setPage(g_currentPage + 1);
        else
            qInfo() << "ignored: forward is unavailable on page" << g_currentPage;
    }
}

const wp_navigation_intent_v1_listener g_navListener = { handleIntent };

void attachNav(Page &p)
{
    if (p.nav || !g_manager || !p.surface)
        return;
    p.nav = wp_navigation_intent_manager_v1_get_navigation_intent(g_manager, p.surface);
    wp_navigation_intent_v1_add_listener(p.nav, &g_navListener, &p);
    qInfo() << "bound wp_navigation_intent_v1 for page" << p.index;
    sendAvailability(p);
}

void detachNav(Page &p)
{
    if (!p.nav)
        return;
    wp_navigation_intent_v1_destroy(p.nav);
    p.nav = nullptr;
    qInfo() << "destroyed wp_navigation_intent_v1 for page" << p.index;
}

void registryHandleGlobal(void *data, wl_registry *registry, uint32_t name,
                          const char *interface, uint32_t version)
{
    Q_UNUSED(data);
    if (std::strcmp(interface, wp_navigation_intent_manager_v1_interface.name) == 0) {
        g_manager = static_cast<wp_navigation_intent_manager_v1 *>(
            wl_registry_bind(registry, name, &wp_navigation_intent_manager_v1_interface, 1));
        qInfo() << "compositor offers" << interface << "v" << version;
        for (Page &p : g_pages)
            attachNav(p);
    }
}

void registryHandleGlobalRemove(void *data, wl_registry *registry, uint32_t name)
{
    Q_UNUSED(data); Q_UNUSED(registry); Q_UNUSED(name);
}

const wl_registry_listener g_registryListener = {
    registryHandleGlobal, registryHandleGlobalRemove
};

void setupPage(Page &p, int index, const char *title)
{
    p.index = index;
    p.window = new QWindow();
    p.window->setTitle(QString::fromLatin1(title));
    p.window->resize(480, 320);
    p.window->create();

    p.native = p.window->nativeInterface<WlWindow>();
    if (!p.native) {
        qWarning() << "page" << index << ": no QWaylandWindow native interface";
        return;
    }
    // Qt creates the wl_surface in QWaylandWindow's constructor, before the surfaceCreated()
    // connection exists, so take the initial surface directly and listen for later ones.
    p.surface = p.native->surface();
    QObject::connect(p.native, &WlWindow::surfaceCreated, p.window, [page = &p]() {
        page->surface = page->native->surface();
        qInfo() << "surfaceCreated: page" << page->index;
        attachNav(*page);
    });
    QObject::connect(p.native, &WlWindow::surfaceDestroyed, p.window, [page = &p]() {
        qInfo() << "surfaceDestroyed: page" << page->index;
        detachNav(*page);
        page->surface = nullptr;
    });
    if (p.surface)
        attachNav(p);
}

void setPage(int page)
{
    if (page < 0 || page >= kPageCount || page == g_currentPage)
        return;
    qInfo() << "switch page" << g_currentPage << "->" << page;
    if (g_pages[g_currentPage].window)
        g_pages[g_currentPage].window->hide();
    g_currentPage = page;
    if (g_pages[g_currentPage].window)
        g_pages[g_currentPage].window->show();
    for (Page &p : g_pages)
        sendAvailability(p);
}

void printStatus()
{
    int bound = 0;
    for (const Page &p : g_pages) {
        if (p.nav)
            ++bound;
    }
    qInfo().noquote() << QStringLiteral("post-start check: manager=%1 nav_object=%2 (bound=%3/%4)")
        .arg(g_manager ? QStringLiteral("present") : QStringLiteral("absent"),
             bound ? QStringLiteral("bound") : QStringLiteral("unbound"))
        .arg(bound).arg(kPageCount);
}

} // namespace

int main(int argc, char **argv)
{
    QGuiApplication app(argc, argv);

    auto *wlApp = app.nativeInterface<QNativeInterface::QWaylandApplication>();
    if (!wlApp || !wlApp->display()) {
        qWarning() << "not running on Wayland (platform:" << QGuiApplication::platformName() << ")";
        return 2;
    }
    g_display = wlApp->display();

    g_registry = wl_display_get_registry(g_display);
    wl_registry_add_listener(g_registry, &g_registryListener, nullptr);
    qInfo() << "Wayland display, binding registry listener";
    // Qt's own registry roundtrip ran before this listener existed; re-scan globals.
    wl_display_roundtrip(g_display);

    int checkMs = 1500;
    int exitAfterMs = 0;
    const QStringList args = app.arguments();
    for (int i = 1; i < args.size(); ++i) {
        const bool check = args[i] == "--check-ms";
        const bool exit = args[i] == "--exit-after-ms";
        if ((check || exit) && i + 1 < args.size()) {
            const int ms = args[++i].toInt();
            if (check)
                checkMs = ms;
            else
                exitAfterMs = ms;
        }
    }

    setupPage(g_pages[0], 0, "nav-toy-qt page 0");
    setupPage(g_pages[1], 1, "nav-toy-qt page 1");
    if (g_pages[0].window)
        g_pages[0].window->show();

    QTimer::singleShot(checkMs, &app, printStatus);
    if (exitAfterMs > 0)
        QTimer::singleShot(exitAfterMs, &app, &QCoreApplication::quit);

    const int rc = app.exec();

    for (Page &p : g_pages) {
        detachNav(p);
        delete p.window;
        p.window = nullptr;
    }
    if (g_manager) {
        wp_navigation_intent_manager_v1_destroy(g_manager);
        g_manager = nullptr;
    }
    if (g_registry) {
        wl_registry_destroy(g_registry);
        g_registry = nullptr;
    }
    return rc;
}
