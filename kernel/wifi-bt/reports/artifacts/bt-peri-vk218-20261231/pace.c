/* Exercise the driver's TLV send function and segmentation loop. No radio.
 * Header parsing, HCI responses, time and allocations are test doubles.
 */
#include <assert.h>
#include <errno.h>
#include <stdbool.h>
#include <stdio.h>
#include <string.h>
#include "defs.h"

typedef unsigned char u8;
struct hci_dev { int unused; };
enum qca_btsoc_type { QCA_WCN3991, QCA_WCN7861 };
struct edl_event_hdr { u8 cresp, rtype, data[]; };
struct tlv_seg_resp { u8 result; };
struct sk_buff { int len; struct edl_event_hdr *data; };
static struct edl_event_hdr event = {EDL_CMD_REQ_RES_EVT, EDL_PATCH_TLV_REQ_CMD};
static struct sk_buff reply = {sizeof(event), &event};
#define HCI_EV_VENDOR 0xff
#define IS_ERR(p) (!(p))
#define PTR_ERR(p) (-ETIMEDOUT)
#define bt_dev_err(...) ((void)0)
#define bt_dev_dbg(...) ((void)0)
#define kfree_skb(p) assert((p) == &reply)
#define min(a,b) ((a) < (b) ? (a) : (b))
static u8 data[219296];
static int sent, asyncs, syncs, delays, injects, fail_at, lower, upper, tail;

static bool tx(int length, const u8 *cmd, bool sync)
{
    int n = length - 2;
    assert(n > 0 && n <= MAX_SIZE_PER_TLV_SEGMENT && n == cmd[1]);
    assert(cmd[0] == EDL_PATCH_TLV_REQ_CMD && sent + n <= sizeof(data));
    assert(!memcmp(data + sent, cmd + 2, n));
    sent += n;
    tail = n;
    if (sync) syncs++; else asyncs++;
    return asyncs + syncs != fail_at;
}
#define __hci_cmd_send(h,op,n,cmd) (tx(n,cmd,false) ? 0 : -EIO)
#define __hci_cmd_sync_ev(h,op,n,cmd,ev,to) (assert((ev)==0), tx(n,cmd,true) ? &reply : NULL)
#define usleep_range(lo,hi) do { delays++; lower += (lo); upper += (hi); } while (0)
#define qca_inject_cmd_complete_event(h) (injects++, 0)
#include "send.h"

static int download(int size, enum qca_tlv_dnld_mode mode, bool current)
{
    struct { enum qca_tlv_dnld_mode dnld_mode, dnld_type; bool current_baud_download; }
        cfg = {mode, mode, current}, *config = &cfg;
    struct hci_dev *hdev = NULL;
    enum qca_btsoc_type soc_type = QCA_WCN7861;
    int remain, ret = 0;
    const u8 *segment;
#include "loop.h"
    return ret;
}

static void check(const char *name, int n, int mode, bool current, int fail,
                  int rc, int a, int s, int sleeps, int inject, int last)
{
    sent = asyncs = syncs = delays = injects = lower = upper = tail = 0;
    fail_at = fail;
    assert(download(n, mode, current) == rc);
    assert(asyncs == a && syncs == s && delays == sleeps && injects == inject && tail == last);
    assert(lower == 24000 * sleeps && upper == 25000 * sleeps);
    assert(sent == (fail && fail * 243 < n ? fail * 243 : n));
    printf("%s\t%d\t%d\t%d\t%d\t%d\t%d\t%d\t%d\n", name, rc, asyncs, syncs, tail, delays, lower, upper, injects);
}

int main(void)
{
    assert(fread(data, 1, sizeof(data), stdin) == sizeof(data) && getchar() == EOF);
    assert(data[0] == 1 && data[1] + (data[2] << 8) + (data[3] << 16) == sizeof(data)-4);
    int mode = data[14]; /* packed tlv_type_hdr + offsetof(tlv_type_patch, download_mode) */
    assert(mode == QCA_SKIP_EVT_VSE_CC && MAX_SIZE_PER_TLV_SEGMENT == 243);
    puts("case\trc\tasync_attempts\tsync_attempts\tlast_bytes\tsleeps\tmin_us\tmax_requested_us\tinjects");
    check("ramdisk", sizeof(data), mode, true, 0, 0, 902, 1, 902, 1, 110);
    check("not-current", sizeof(data), mode, false, 0, 0, 902, 1, 0, 1, 110);
    check("sync-mode", sizeof(data), QCA_SKIP_EVT_NONE, true, 0, 0, 0, 903, 0, 0, 110);
    check("one-full", 243, mode, true, 0, 0, 0, 1, 0, 1, 243);
    check("two-full", 486, mode, true, 0, 0, 1, 1, 1, 1, 243);
    check("async-error", sizeof(data), mode, true, 2, -EIO, 2, 0, 1, 0, 243);
    check("final-timeout", sizeof(data), mode, true, 903, -ETIMEDOUT, 902, 1, 902, 0, 110);
}
