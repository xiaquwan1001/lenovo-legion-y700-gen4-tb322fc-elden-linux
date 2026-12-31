/* Host-only control: include the actual PERI arm, request, wake and setup
 * functions. No radio, workqueue, firmware transfer, timing or locking model.
 */
#include <assert.h>
#include <errno.h>
#include <stdbool.h>
#include <stdio.h>
#include <string.h>

typedef unsigned char u8;
struct sk_buff { int unused; } packet;
struct qca_data {
    int peri_lock, peri_done, peri_ready, peri_notify, peri_state, peri_opcode;
    int peri_subopcode, peri_ssid, peri_status, peri_supported;
};
struct hci_uart { struct qca_data *priv; };
enum { OK, WAKE1, DRAIN, WAKE2, VERSION, PATCH, MISSING } fault;
static int wakes, flow, logs;
static char message[160];
#define scoped_guard(...) if (true)
#define guard(...) (void)
#define reinit_completion(...)
#define bt_skb_alloc(...) (&packet)
#define skb_put_data(...) ((void)skb)
#define get_unaligned_le16(p) ((p)[0] | ((p)[1] << 8))
#define skb_queue_tail(...)
#define send_hci_ibs_cmd(...) 0
#define hci_uart_tx_wakeup(...)
#define hci_uart_set_flow_control(hu, on) (flow = (on))
#define poll_timeout_us(op, cond, delay, us, ...) \
    (assert((us) == 100000), fault == DRAIN ? -ETIMEDOUT : 0)
#define serdev_device_wait_until_sent(...)
#define msleep(...)
#define serdev_device_set_baudrate(dev, rate) (rate)
#define msecs_to_jiffies(ms) (ms)
#define bt_dev_info(...)
#define skb_queue_empty_lockless(...) 1
#define test_bit(...) 0
#define READ_ONCE(...) 0U
#define bt_dev_err(dev, ...) do { logs++; snprintf(message, sizeof(message), __VA_ARGS__); } while (0)
#define qca_peripheral_download(...) (fault == MISSING ? -ENOENT : 0)
#define wait_for_completion_timeout(c, ms) reply(qca, c, ms)

#include "protocol.h"
static int reply(struct qca_data *q, int *c, int ms)
{
    if (ms == 100) {
        assert(q->peri_state == QCA_PERI_WAKE && c == &q->peri_done);
        wakes++;
        return !(fault == WAKE1 && wakes == 1) && !(fault == WAKE2 && wakes == 2);
    }
    assert(ms == 3000);
    if (c == &q->peri_ready)
        return !(fault == PATCH && q->peri_notify == QCA_PERI_NOTIFY_PATCH);
    assert(c == &q->peri_done && q->peri_state == QCA_PERI_COMMAND);
    if (q->peri_subopcode == 5) {
        if (fault == VERSION)
            return 0;
        q->peri_supported = true;
    }
    q->peri_status = q->peri_subopcode == 2 ? 1 : 0;
    return 1;
}
#include "control.h"

int main(void)
{
    const char *name[] = {"normal", "wake-version", "baud-drain", "wake-tme",
                          "version-reply", "patch-ready", "missing-fw"};
    const int expected[] = {0, -ETIMEDOUT, -ETIMEDOUT, -ETIMEDOUT,
                            -ETIMEDOUT, -ETIMEDOUT, -ENOENT};
    for (fault = OK; fault <= MISSING; fault++) {
        struct qca_data q = {0};
        struct hci_uart hu = {&q};
        wakes = logs = 0;
        message[0] = 0;
        int rc = qca_peripheral_setup(&hu);
        bool tagged = DIAG && (fault == WAKE1 || fault == WAKE2 || fault == DRAIN);
        assert(rc == expected[fault] && !flow && logs == (int)tagged);
        assert(!tagged || strstr(message, name[fault]));
        printf("%d\t%s\t%d\t%d\t%s\n", DIAG, name[fault], rc, wakes,
               tagged ? name[fault] : "-");
    }
}
