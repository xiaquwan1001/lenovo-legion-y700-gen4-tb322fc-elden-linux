#!/bin/bash
# portal-access-guard-selftest.sh — 路径 B 修复后的 host 自检（零设备、零网络）
#
# 覆盖：
#   1) 机制模型（gdbus-codegen skeleton + gcc + gio + dbus-run-session）：
#      - busy=TRUE （app_auth_prompt != NULL）⇒ 回 (uint32 2, @a{sv} {})，return TRUE，
#        不再出现 UnknownMethod；
#      - busy=FALSE（prompt 空闲）⇒ 回 (uint32 0, @a{sv} {})；
#   2) exported 标记阴性对照（复刻 src/portal-request.c 修复后的 export 函数）：
#      - g_dbus_interface_skeleton_export 失败 ⇒ exported 必须保持 FALSE（旧代码会误置 TRUE）；
#      - 导出成功 ⇒ exported = TRUE；
#   3) --source DIR：对已打补丁的 phosh 0.59.0 源树做静态判据（guard 回 2 / exported 在 else）。
#
# 用法：
#   portal-access-guard-selftest.sh                 # 模型自检（默认）
#   portal-access-guard-selftest.sh --source DIR    # 静态判据（补丁后源树）
# 退出码：0 = PASS；1 = FAIL；2 = 环境缺失/用法错。
set -euo pipefail

mode=model
src=""
while [ $# -gt 0 ]; do
  case "$1" in
    --source) mode=source; src=${2:-}; shift 2 ;;
    -h|--help) sed -n '2,20p' "$0"; exit 0 ;;
    *) echo "usage: $0 [--source DIR]" >&2; exit 2 ;;
  esac
done

run_source() {
  [ -d "$src" ] || { echo "SKIP: 源树不存在: $src" >&2; exit 2; }
  python3 - "$src" <<'PY'
import os, re, sys
src = sys.argv[1]
am = os.path.join(src, "src/portal-access-manager.c")
req = os.path.join(src, "src/portal-request.c")
for p in (am, req):
    if not os.path.isfile(p):
        print(f"FAIL[source]: 缺 {p}"); sys.exit(1)
fail = 0
t = open(am, encoding='utf-8').read()
m = re.search(r'if \(self->app_auth_prompt != NULL\) \{(.*?)\n  \}', t, re.S)
if not m:
    print("FAIL[source]: 找不到 app_auth_prompt != NULL guard 块"); fail = 1
else:
    blk = m.group(1)
    if 'PORTAL_ACCESS_DIALOG_ALREADY_OPEN' in blk and re.search(r'\breturn TRUE;', blk) and 'return FALSE;' not in blk:
        print("PASS[source]: guard 分支回 PORTAL_ACCESS_DIALOG_ALREADY_OPEN(2) + return TRUE（无 return FALSE）")
    else:
        print("FAIL[source]: guard 分支未按补丁回 2/return TRUE"); fail = 1
r = open(req, encoding='utf-8').read()
m2 = re.search(r'if \(!g_dbus_interface_skeleton_export.*?\n  \}', r, re.S)
if not m2:
    print("FAIL[source]: 找不到 export 错误分支"); fail = 1
else:
    blk2 = m2.group(0)
    after = r[m2.end():]
    m3 = re.match(r'\s*else \{\s*self->exported = TRUE;\s*\}', after)
    if 'self->exported = TRUE;' in blk2:
        print("FAIL[source]: exported=TRUE 仍在 export 失败分支"); fail = 1
    elif m3:
        print("PASS[source]: export 失败分支不含 exported=TRUE，else 分支置 exported=TRUE")
    else:
        print("FAIL[source]: exported=TRUE 未在 else 分支"); fail = 1
sys.exit(1 if fail else 0)
PY
  exit $?
}

run_model() {
  for t in gdbus-codegen gcc pkg-config dbus-run-session; do
    command -v "$t" >/dev/null 2>&1 || { echo "SKIP: 缺 $t" >&2; exit 2; }
  done
  pkg-config --exists gio-2.0 || { echo "SKIP: 缺 gio-2.0 开发件" >&2; exit 2; }

  work=$(mktemp -d "${TMPDIR:-/tmp}/portal-access-guard-selftest.XXXXXX")
  trap 'rm -rf "$work"' EXIT

  cat > "$work/access.xml" <<'XML'
<!DOCTYPE node PUBLIC "-//freedesktop//DTD D-BUS Object Introspection 1.0//EN" "http://www.freedesktop.org/standards/dbus/1.0/introspect.dtd">
<node name="/" xmlns:doc="http://www.freedesktop.org/dbus/1.0/doc.dtd">
  <interface name="org.freedesktop.impl.portal.Request">
    <method name="Close"></method>
  </interface>
  <interface name="org.freedesktop.impl.portal.Access">
    <method name="AccessDialog">
      <arg type="o" name="handle" direction="in" />
      <arg type="s" name="app_id" direction="in" />
      <arg type="s" name="parent_window" direction="in" />
      <arg type="s" name="title" direction="in" />
      <arg type="s" name="subtitle" direction="in" />
      <arg type="s" name="body" direction="in" />
      <arg type="a{sv}" name="options" direction="in" />
      <arg type="u" name="response" direction="out" />
      <arg type="a{sv}" name="results" direction="out" />
    </method>
  </interface>
</node>
XML

  cat > "$work/selftest.c" <<'EOF'
/* 复刻补丁后的 phosh src/portal-access-manager.c：
 *  busy=TRUE  => complete_access_dialog(..., PORTAL_ACCESS_DIALOG_ALREADY_OPEN=2, {});
 *                return TRUE;
 *  busy=FALSE => complete_access_dialog(..., 0, {}); return TRUE;
 * 复刻补丁后的 src/portal-request.c：
 *  export 失败 => 只告警，不置 exported；成功 => exported = TRUE */
#include <stdio.h>
#include "testportal.h"

typedef struct { TestPortalAccessSkeleton parent_instance; gboolean busy; } TestAM;
typedef struct { TestPortalAccessSkeletonClass parent_class; } TestAMClass;
#define TEST_TYPE_AM (test_am_get_type ())
#define TEST_AM(o) (G_TYPE_CHECK_INSTANCE_CAST ((o), TEST_TYPE_AM, TestAM))

static void test_am_access_iface_init (TestPortalAccessIface *iface);

G_DEFINE_TYPE_WITH_CODE (TestAM, test_am, TEST_PORTAL_TYPE_ACCESS_SKELETON,
                         G_IMPLEMENT_INTERFACE (TEST_PORTAL_TYPE_ACCESS,
                                                test_am_access_iface_init));

static gboolean
handle_access_dialog (TestPortalAccess *object, GDBusMethodInvocation *invocation,
                      const gchar *arg_handle, const gchar *arg_app_id,
                      const gchar *arg_parent_window, const gchar *arg_title,
                      const gchar *arg_subtitle, const gchar *arg_body,
                      GVariant *arg_options)
{
  TestAM *self = (TestAM *) object;
  guint response = 0;
  if (self->busy)
    response = 2;  /* PORTAL_ACCESS_DIALOG_ALREADY_OPEN */
  test_portal_access_complete_access_dialog (object, invocation, response,
      g_variant_new_array (G_VARIANT_TYPE ("{sv}"), NULL, 0));
  return TRUE;
}

static void
test_am_access_iface_init (TestPortalAccessIface *iface)
{
  iface->handle_access_dialog = handle_access_dialog;
}

static void test_am_class_init (TestAMClass *klass) {}
static void test_am_init (TestAM *self) {}

/* portal-request.c 修复后逻辑：失败不置 exported，成功才置 TRUE */
static gboolean
request_export (GDBusInterfaceSkeleton *skeleton, gboolean *exported,
                GDBusConnection *conn, const char *path)
{
  g_autoptr (GError) error = NULL;
  if (!g_dbus_interface_skeleton_export (skeleton, conn, path, &error)) {
    g_printerr ("request_export failed: %s\n", error ? error->message : "(no GError)");
    return FALSE;
  }
  *exported = TRUE;
  return TRUE;
}

static GMainLoop *loop;

static void
on_reply (GObject *source, GAsyncResult *res, gpointer user_data)
{
  const char *label = user_data;
  g_autoptr (GError) error = NULL;
  g_autoptr (GVariant) out = g_dbus_connection_call_finish (G_DBUS_CONNECTION (source), res, &error);
  if (error)
    printf ("%s -> ERROR name=%s message=%s\n", label, g_quark_to_string (error->domain), error->message);
  else
    printf ("%s -> OK reply=%s\n", label, g_variant_print (out, TRUE));
  g_main_loop_quit (loop);
}

static void
call_it (GDBusConnection *conn, const char *label)
{
  GVariantBuilder opts;
  g_variant_builder_init (&opts, G_VARIANT_TYPE ("a{sv}"));
  g_variant_builder_add (&opts, "{sv}", "icon", g_variant_new_string ("camera-web-symbolic"));
  g_dbus_connection_call (conn,
              "mobi.phosh.Shell.Portal", "/org/freedesktop/portal/desktop",
              "org.freedesktop.impl.portal.Access", "AccessDialog",
              g_variant_new ("(osssss@a{sv})",
                             "/org/freedesktop/portal/desktop/request/1_999/droidloom1",
                             "", "", "Allow camera?", "sub", "body",
                             g_variant_builder_end (&opts)),
              G_VARIANT_TYPE ("(ua{sv})"), G_DBUS_CALL_FLAGS_NONE, 5000, NULL,
              on_reply, (gpointer) label);
  g_main_loop_run (loop);
}

int
main (void)
{
  g_autoptr (GError) error = NULL;
  g_autoptr (GDBusConnection) conn = NULL;
  TestAM *am;
  TestPortalRequest *req;
  gboolean exported = FALSE;
  gboolean ok;

  am = g_object_new (TEST_TYPE_AM, NULL);
  am->busy = TRUE;
  conn = g_bus_get_sync (G_BUS_TYPE_SESSION, NULL, &error);
  if (!conn) { g_printerr ("bus: %s\n", error->message); return 2; }
  g_bus_own_name_on_connection (conn, "mobi.phosh.Shell.Portal",
      G_BUS_NAME_OWNER_FLAGS_NONE, NULL, NULL, NULL, NULL);
  if (!g_dbus_interface_skeleton_export (G_DBUS_INTERFACE_SKELETON (am), conn,
          "/org/freedesktop/portal/desktop", &error)) {
    g_printerr ("export: %s\n", error->message); return 2;
  }
  loop = g_main_loop_new (NULL, FALSE);
  call_it (conn, "busy=TRUE  (patched: answer 2 ALREADY_OPEN)");
  am->busy = FALSE;
  call_it (conn, "busy=FALSE (prompt free: answer 0)");

  /* exported 标记阴性对照：先占住同一 object path，让本次 export 失败（用独立 skeleton） */
  req = test_portal_request_skeleton_new ();
  {
    TestPortalRequest *holder = test_portal_request_skeleton_new ();
    if (!g_dbus_interface_skeleton_export (G_DBUS_INTERFACE_SKELETON (holder), conn,
            "/org/freedesktop/portal/desktop/request/1_999/holder1", &error)) {
      g_printerr ("holder export: %s\n", error->message); return 2;
    }
    ok = request_export (G_DBUS_INTERFACE_SKELETON (req), &exported, conn,
                         "/org/freedesktop/portal/desktop/request/1_999/holder1");
    printf ("export_failure ok=%d exported=%d\n", ok, exported);
    fflush (stdout);
    if (ok || exported) return 1;
  }
  {
    TestPortalRequest *req2 = test_portal_request_skeleton_new ();
    ok = request_export (G_DBUS_INTERFACE_SKELETON (req2), &exported, conn,
                         "/org/freedesktop/portal/desktop/request/1_999/droidloom1");
    printf ("export_success ok=%d exported=%d\n", ok, exported);
    fflush (stdout);
    if (!ok || !exported) return 1;
  }
  return 0;
}
EOF

  ( cd "$work" \
    && gdbus-codegen --generate-c-code=testportal --c-namespace=TestPortal \
         --interface-prefix=org.freedesktop.impl.portal. access.xml \
    && gcc -Wall -Wno-unused-parameter -o selftest selftest.c testportal.c \
         $(pkg-config --cflags --libs gio-2.0) ) || { echo "FAIL: 模型编译失败" >&2; exit 1; }

  if ! out=$(cd "$work" && dbus-run-session -- ./selftest 2>"$work/stderr.txt"); then
    echo "$out"
    echo "--- stderr ---" >&2; sed -n '1,40p' "$work/stderr.txt" >&2
    echo "FAIL: 模型运行失败" >&2; exit 1
  fi
  echo "$out"
  fail=0
  if grep -F -- "busy=TRUE" <<<"$out" | grep -Fq -- "OK reply=(uint32 2, @a{sv} {})"; then
    echo "PASS[busy=TRUE]: 已有 prompt ⇒ 回 (uint32 2, {})，不再是 UnknownMethod"
  else
    echo "FAIL[busy=TRUE]: 未得到 (uint32 2, {})" >&2; fail=1
  fi
  if grep -F -- "busy=TRUE" <<<"$out" | grep -Fq -- "UnknownMethod"; then
    echo "FAIL[busy=TRUE]: 仍出现 UnknownMethod" >&2; fail=1
  fi
  if grep -F -- "busy=FALSE" <<<"$out" | grep -Fq -- "OK reply=(uint32 0, @a{sv} {})"; then
    echo "PASS[busy=FALSE]: prompt 空闲 ⇒ 正常回 (uint32 0, {})"
  else
    echo "FAIL[busy=FALSE]: 未得到 (uint32 0, {})" >&2; fail=1
  fi
  if grep -Fq -- "export_failure ok=0 exported=0" <<<"$out"; then
    echo "PASS[export-neg]: 导出失败时 exported 保持 FALSE（阴性对照，旧代码会误置 TRUE）"
  else
    echo "FAIL[export-neg]: 导出失败时 exported 被误置 TRUE 或行为不符" >&2; fail=1
  fi
  if grep -Fq -- "export_success ok=1 exported=1" <<<"$out"; then
    echo "PASS[export-pos]: 导出成功时 exported = TRUE"
  else
    echo "FAIL[export-pos]: 导出成功时 exported 未置 TRUE" >&2; fail=1
  fi
  [ "$fail" = 0 ] || exit 1
  echo "PASS[guard-selftest]: busy=TRUE/FALSE + exported 阴性对照 全过"
  exit 0
}

case "$mode" in
  model) run_model ;;
  source) run_source ;;
esac
