// Host-only: exercise the real libssc sync helper, not a sensor or QMI service.
#include <time.h>
#include "libssc-common-private.h"

static GPollFunc original_poll;
static guint polls, immediate;

static gint count_poll(GPollFD *fds, guint n, gint ms)
{
    polls++;
    immediate += ms == 0;
    return original_poll(fds, n, ms);
}

static gboolean reply(gpointer data)
{
    g_task_return_boolean(G_TASK(data), TRUE);
    return G_SOURCE_REMOVE;
}

static gint64 cpu_us(void)
{
    struct timespec t;
    g_assert_cmpint(clock_gettime(CLOCK_THREAD_CPUTIME_ID, &t), ==, 0);
    return (gint64)t.tv_sec * G_USEC_PER_SEC + t.tv_nsec / 1000;
}

int main(void)
{
    SyncContext ctx = {0};
    GMainContext *main_ctx = g_main_context_default();
    original_poll = g_main_context_get_poll_func(main_ctx);
    g_main_context_set_poll_func(main_ctx, count_poll);
    ssc_common_init_sync_context(&ctx);
    GTask *task = g_task_new(NULL, NULL, ssc_common_callback_sync_context, &ctx);
    g_timeout_add(250, reply, task);
    gint64 start = g_get_monotonic_time(), cpu = cpu_us();
    ssc_common_wait_sync_context(&ctx);
    cpu = cpu_us() - cpu;
    gint64 elapsed = g_get_monotonic_time() - start;
    g_main_context_set_poll_func(main_ctx, original_poll);
    g_assert_true(ctx.finished);
    g_assert_true(G_TASK(ctx.result) == task);
    g_assert_true(g_task_propagate_boolean(task, NULL));
    g_print("wall_us=%" G_GINT64_FORMAT " thread_cpu_us=%" G_GINT64_FORMAT
            " glib_polls=%u timeout_zero=%u reply=ok\n", elapsed, cpu, polls, immediate);
    ssc_common_clear_sync_context(&ctx);
    g_object_unref(task);
    return 0;
}
