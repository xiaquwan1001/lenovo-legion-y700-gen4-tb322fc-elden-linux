// SPDX-License-Identifier: GPL-2.0-only
/* Host-only fault injection. The role APIs, graph walks, probe, registration,
 * arbitration and cleanup come from the kernel source named on the command line.
 * No scheduler, electrical behaviour, or real device lifetime is simulated.
 */
#define _GNU_SOURCE
#include <assert.h>
#include <errno.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#define EPROBE_DEFER 517
#define ERR_PTR(e) ((void *)(intptr_t)(e))
#define PTR_ERR(p) ((int)(intptr_t)(p))
#define IS_ERR(p) ((uintptr_t)(p) >= (uintptr_t)-4095)
#define IS_ERR_OR_NULL(p) (!(p) || IS_ERR(p))
#define EXPORT_SYMBOL_GPL(x)
#define EXPORT_SYMBOL_FOR_MODULES(x, y)
#define WARN_ON(x) assert(!(x))
#define GFP_KERNEL 0
#define KOBJ_CHANGE 0
#define container_of(p,t,m) ((t *)(p)) /* dev is the first member */
#define dev_err_probe(dev,e,...) (e)
#define dev_err_ratelimited(...)
#define dev_warn(...)
#define dev_dbg(...)
#define kobject_uevent(...) ((void)0)
#define smp_store_release(p,v) (*(p) = (v))
#define smp_load_acquire(p) (*(p))
#define kzalloc_obj(x) calloc(1, sizeof(x))
#define devm_kzalloc(d,n,f) calloc(1,n)
#define lockdep_register_key(k) ((void)0)
#define mutex_init_with_key(m,k) mutex_init(m)
#define mutex_init(m) ((m)->held = false)
#define mutex_lock(m) do { assert(!(m)->held); (m)->held = true; } while (0)
#define mutex_unlock(m) do { assert((m)->held); (m)->held = false; } while (0)
#define spin_lock_init(m) mutex_init(m)
#define spin_lock_irqsave(m,f) do { (f) = 0; mutex_lock(m); } while (0)
#define spin_unlock_irqrestore(m,f) do { (void)(f); mutex_unlock(m); } while (0)
#define try_module_get(m) true
#define module_put(m) ((void)0)
#define component_add(...) 0
#define component_del(...) ((void)0)
#define usb_role_switch_groups NULL
#define usb_role_switch_uevent NULL
#define usb_role_switch_release NULL
#define dev_name(d) ((d)->name)
#define dev_fwnode(d) ((d)->fwnode)
#define dev_set_drvdata(d,v) ((d)->data = (v))
#define dev_get_drvdata(d) ((d)->data)
#define dev_set_name(d,...) asprintf(&(d)->name, __VA_ARGS__)
#define devm_mux_control_get(d,id) (&hardware)
#define mux_control_states(m) 2U
#define fwnode_graph_for_each_endpoint(n,ep) for (ep = get_node((n)->first); ep; ep = next_node(ep))
#define fwnode_graph_get_remote_port_parent(ep) get_node((ep)->remote)
#define fwnode_graph_get_remote_port(ep) get_node((ep)->port)
#define fwnode_get_parent(n) get_node((n)->parent)
#define fwnode_device_is_available(n) ((n) && !(n)->disabled)
#define fwnode_property_present(n,id) ((n) && (n)->marked)
#define fwnode_device_is_compatible(n,id) ((n) && (n)->usb_b)
#define fwnode_property_read_u32(n,id,val) (*(val) = (n)->reg, 0)
#define device_connection_find_match(d,...) fwnode_connection_find_match(dev_fwnode(d), __VA_ARGS__)

typedef uint64_t u64;
typedef uint32_t u32;
typedef struct mutex { bool held; } spinlock_t;
struct lock_class_key { int unused; };
struct device_type { const char *name; void *groups, *uevent, *release; };
struct driver { struct module *owner; };
struct fwnode_handle {
    struct fwnode_handle *first, *next, *parent, *remote, *port, *ref;
    bool disabled, marked, usb_b;
    int reg, refs;
};
struct device {
    struct driver *driver;
    struct device *parent;
    struct fwnode_handle *fwnode;
    const struct device_type *type;
    void *class, *data;
    char *name;
    int refs;
};
struct platform_device { struct device dev; };
struct mux_control { int selected; } hardware;
static int role_class, calls, selects, fail_select, fail_role, fail_register, published_early;
static int failed, total, registered, nodes_held, fail_deselect, observed;
static struct device *devices[8];
static void (*cleanup)(void *);
static void *cleanup_data;
static char *names[2];
static int nnames;
static void observe(struct fwnode_handle *n);
static int device_register(struct device *d)
{
    d->refs = 1;
    if (fail_register && !--fail_register) return -EIO;
    for (int i = 0; i < registered; i++)
        if (!strcmp(devices[i]->name, d->name)) return -EEXIST;
    devices[registered++] = d;
    if (cleanup) observe(d->fwnode);
    return 0;
}
static void put_device(struct device *d)
{
    assert(d->refs > 0);
    if (!--d->refs) { free(d->name); free(d); }
}
static void device_unregister(struct device *d)
{
    int i = 0;
    while (i < registered && devices[i] != d) i++;
    assert(i < registered && d->refs == 1);
    devices[i] = devices[--registered];
    put_device(d);
}
static struct device *class_find_device_by_fwnode(void *c, const struct fwnode_handle *n)
{
    for (int i = 0; i < registered; i++)
        if (n && devices[i]->fwnode == n) { devices[i]->refs++; return devices[i]; }
    return NULL;
}
static char *devm_kasprintf(struct device *d, int g, const char *fmt, const char *name, int i)
{
    assert(nnames < 2);
    if (asprintf(&names[nnames], fmt, name, i) < 0) abort();
    return names[nnames++];
}
static int devm_add_action_or_reset(struct device *d, void (*fn)(void *), void *p)
{
    cleanup = fn; cleanup_data = p; return 0;
}
static struct fwnode_handle *get_node(struct fwnode_handle *n)
{
    if (n) { nodes_held++; n->refs++; }
    return n;
}
static void fwnode_handle_put(struct fwnode_handle *n)
{
    if (n) { nodes_held--; assert(--n->refs >= 0); }
}
static struct fwnode_handle *next_node(struct fwnode_handle *n)
{
    fwnode_handle_put(n);
    return get_node(n->next);
}
static struct fwnode_handle *fwnode_find_reference(const struct fwnode_handle *n, const char *id, int i)
{
    return !i && n->ref ? get_node(n->ref) : ERR_PTR(-ENOENT);
}
typedef void *(*devcon_match_fn_t)(const struct fwnode_handle *, const char *, void *);
static int mux_control_select(struct mux_control *m, int i)
{
    selects++;
    assert(m->selected < 0);
    if (fail_select) { fail_select--; return -EIO; }
    m->selected = i;
    return 0;
}
static int mux_control_deselect(struct mux_control *m)
{
    assert(m->selected >= 0);
    /* The provider can fail to enter idle, but core.c always unlocks. */
    m->selected = -1;
    if (fail_deselect) { fail_deselect--; return -EIO; }
    return 0;
}
#include "descriptor.inc"
#include "connections.inc"
#include "role_type.inc"
#include "role_api.inc"
void usb_role_switch_unregister(struct usb_role_switch *sw);
#include "registration.inc"
#include "driver.inc"

#define NONE USB_ROLE_NONE
#define HOST USB_ROLE_HOST
#define DEV USB_ROLE_DEVICE
#define CHECK(label,expr) do { bool ok = !!(expr); total++; failed += !ok; \
    printf("%s %s\n", ok ? "PASS" : "FAIL", label); } while (0)
static enum usb_role actual, last;
static struct fwnode_handle controller, port[3], ep[3], node, client[2], link[2];
static struct driver driver;
static struct platform_device pdev;
static struct usb_role_switch *ctrl, *sw[2];
static int set(struct usb_role_switch *s, enum usb_role r)
{
    calls++; last = r;
    if (fail_role) { fail_role--; return -EIO; }
    actual = r;
    return 0;
}
static enum usb_role get(struct usb_role_switch *s) { return actual; }
static void observe(struct fwnode_handle *n)
{
    struct device d = {.fwnode = &client[n->reg]};
    struct fwnode_handle usb_b = {.usb_b = true, .parent = n};
    struct usb_role_switch *s = usb_role_switch_find_by_fwnode(n);
    observed++;
    if (s) { published_early++; usb_role_switch_put(s); }
    s = usb_role_switch_get(&d);
    if (s != ERR_PTR(-EPROBE_DEFER)) published_early++;
    usb_role_switch_put(s);
    s = fwnode_usb_role_switch_get(d.fwnode);
    if (s != ERR_PTR(-EPROBE_DEFER)) published_early++;
    usb_role_switch_put(s);
    /* Also exercise the USB-B parent shortcut with a marked supplier. */
    bool marked = n->marked;
    n->marked = true;
    s = fwnode_usb_role_switch_get(&usb_b);
    n->marked = marked;
    if (s != ERR_PTR(-EPROBE_DEFER)) published_early++;
    usb_role_switch_put(s);
}
static void prepare(enum usb_role initial, char *name)
{
    assert(!registered && !nodes_held);
    hardware.selected = -1;
    calls = selects = fail_select = fail_deselect = fail_role = fail_register = published_early = 0;
    observed = 0;
    actual = initial; last = NONE;
    controller = (struct fwnode_handle){.marked = true};
    node = (struct fwnode_handle){.marked = true, .first = ep};
    pdev.dev = (struct device){.driver = &driver, .name = name, .fwnode = &node};
    for (int i = 0; i < 3; i++) {
        port[i] = (struct fwnode_handle){.reg = i};
        ep[i] = (struct fwnode_handle){.parent = &port[i], .remote = &controller,
                                      .next = i < 2 ? &ep[i+1] : NULL};
        if (i == 2) break;
        link[i] = (struct fwnode_handle){.remote = &node, .port = &port[i]};
        client[i] = (struct fwnode_handle){.first = &link[i]};
    }
    struct usb_role_switch_desc desc = {.set = set, .get = get, .fwnode = &controller, .name = "ctrl"};
    ctrl = usb_role_switch_register(&pdev.dev, &desc);
    assert(!IS_ERR(ctrl));
}
static void start(enum usb_role initial)
{
    prepare(initial, "mux");
    assert(!usb_hs_mux_probe(&pdev));
    for (int i = 0; i < 2; i++) {
        sw[i] = fwnode_usb_role_switch_get(&client[i]);
        assert(!IS_ERR_OR_NULL(sw[i]) && sw[i] != ctrl);
    }
}
static void finish(void)
{
    for (int i = 0; i < 2; i++) { usb_role_switch_put(sw[i]); sw[i] = NULL; }
    cleanup(cleanup_data); free(cleanup_data); cleanup = NULL;
    usb_role_switch_unregister(ctrl);
    while (nnames) free(names[--nnames]);
    assert(!registered && !nodes_held && hardware.selected < 0);
}
static int send(int i, enum usb_role r) { return usb_role_switch_set_role(sw[i], r); }
static void graph(void)
{
    start(NONE);
    struct fwnode_handle first = {.remote = &controller, .next = link};
    struct fwnode_handle consumer = {.first = &first};
    struct fwnode_handle pending = {.marked = true};
    struct device d = {.fwnode = &consumer};
    for (int i = 0; i < 2; i++) {
#define LOOK(label,expected) do { struct usb_role_switch *s = i ? usb_role_switch_get(&d) : \
    fwnode_usb_role_switch_get(&consumer); CHECK(label, s == (expected)); usb_role_switch_put(s); } while (0)
        printf("lookup=%s\n", i ? "device" : "fwnode");
        first.remote = &controller; first.next = link; consumer.usb_b = false;
        LOOK("earlier parent before later mux", ctrl);
        first.remote = &pending;
        LOOK("earlier defer before later mux", ERR_PTR(-EPROBE_DEFER));
        pending.disabled = true; LOOK("disabled parent skipped", sw[0]); pending.disabled = false;
        pending.marked = false; LOOK("unmarked parent skipped", sw[0]); pending.marked = true;
        first.remote = &controller; first.next = NULL; first.port = &port[2];
        LOOK("direct parent with bare port", ctrl);
        first.port = &port[1]; LOOK("same endpoint port first", sw[1]); first.port = NULL;
        first.remote = NULL; consumer.ref = &controller; LOOK("non-graph reference", ctrl);
        consumer.ref = NULL; LOOK("no match", NULL);
        first.next = link; consumer.usb_b = true; consumer.parent = &controller; LOOK("usb-b parent", ctrl);
    }
    finish();
}
static void retry_and_reverse(void)
{
    start(NONE); fail_role = 1;
    CHECK("failed set does not claim success", send(1, DEV) == -EIO && usb_role_switch_get_role(sw[1]) == NONE);
    CHECK("reserve route on partial set", hardware.selected == 1 && send(0, HOST) == -EBUSY && calls == 1);
    CHECK("same connector may retry", !send(1, DEV) && actual == DEV && hardware.selected == 1);
    CHECK("reverse overlap rejected", send(0, DEV) == -EBUSY && hardware.selected == 1);
    CHECK("reverse detach without automatic handoff", !send(1, NONE) && last == NONE && hardware.selected == 1);
    CHECK("reverse stale retry rejected", send(0, DEV) == -EBUSY && hardware.selected == 1);
    CHECK("reverse fresh report", !send(0, NONE) && !send(0, DEV) && hardware.selected == 0);
    finish();
    start(NONE); assert(!send(1, DEV)); assert(!send(1, NONE)); fail_deselect = 1;
    int before = calls;
    CHECK("deselect error reported before controller set", send(0, HOST) == -EIO &&
          calls == before && hardware.selected < 0);
    CHECK("deselect failure does not block NONE", !send(0, NONE) && last == NONE);
    CHECK("reselect after failed deselect", !send(0, HOST) && hardware.selected == 0 && actual == HOST);
    finish();
}
int main(void)
{
    graph();
    prepare(DEV, "mux"); fail_register = 2;
    CHECK("failed second registration: no direct/graph/USB-B early lookup",
          usb_hs_mux_probe(&pdev) == -EIO && observed == 1 && !published_early);
    finish(); CHECK("no cleanup of inherited role", !calls);
    prepare(NONE, "0123456789012345678901234567890123456789012345678901234567890123456789");
    CHECK("long device name", !usb_hs_mux_probe(&pdev)); finish();
    start(DEV); CHECK("HS mux probe does not request a route", !selects);
    CHECK("first matching device forwarded", !send(0, DEV) && calls == 1 && last == DEV);
    actual = HOST; CHECK("active repeat after external change", !send(0, DEV) && actual == DEV);
    CHECK("in-place role swap", !send(0, HOST) && actual == HOST && selects == 1);
    CHECK("idle peer cannot reset owner", !send(1, NONE) && actual == HOST);
    finish(); CHECK("cleanup resets claimed role", last == NONE);
    start(HOST); CHECK("first matching host on port1", !send(1, HOST) && calls == 1 && hardware.selected == 1); finish();
    start(NONE); CHECK("initial NONE forwarded", !send(1, NONE) && calls == 1 && !selects); finish();
    start(NONE); fail_select = 4;
    CHECK("select failure propagates", send(1, HOST) == -EIO);
    int attempts = selects;
    CHECK("NONE independent of broken mux", !send(1, NONE) && calls && last == NONE && selects == attempts);
    fail_select = 0; CHECK("recover after select error", !send(0, DEV) && actual == DEV); finish();
    start(NONE); assert(!send(0, HOST)); fail_role = 1;
    CHECK("failed NONE never revives owner", send(0, NONE) == -EIO && usb_role_switch_get_role(sw[0]) == NONE);
    CHECK("failed NONE fences a fresh move", send(1, DEV) < 0 && hardware.selected != 1);
    CHECK("fresh request after NONE retry", !send(1, NONE) && !send(1, DEV) && actual == DEV && hardware.selected == 1); finish();
    for (int r = HOST; r <= DEV; r++) {
        start(NONE); assert(!send(0, HOST));
        CHECK(r == HOST ? "same-role busy" : "opposite-role busy", send(1, r) == -EBUSY && actual == HOST);
        CHECK("detach does not select waiting peer", !send(0, NONE) && last == NONE && hardware.selected != 1);
        CHECK("repeated stale report still blocked", send(1, r) == -EBUSY && hardware.selected != 1);
        CHECK("fresh attach after peer detach", !send(1, NONE) && !send(1, r) && hardware.selected == 1);
        finish();
    }
    start(NONE); assert(!send(0, HOST)); send(1, DEV); fail_select = 5;
    send(0, NONE);
    CHECK("broken mux cannot revive disconnected port", usb_role_switch_get_role(sw[0]) == NONE);
    CHECK("one-shot disconnect not lost", last == NONE && actual == NONE);
    finish();
    printf("core: %d/%d passed\n", total - failed, total);
    int core_failed = failed;
    failed = total = 0;
    retry_and_reverse();
    printf("retry/reverse: %d/%d passed\n", total - failed, total);
    return core_failed || failed;
}
