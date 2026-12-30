#!/bin/bash
# portal-access-unknownmethod-selftest.sh — host 自检：phosh 的 Access 门户
# 「UnknownMethod: Method AccessDialog is not implemented on interface
#  org.freedesktop.impl.portal.Access」不是缺方法/缺后端，而是
# phosh src/portal-access-manager.c handle_access_dialog() 在「已有一个未关闭的
# app_auth_prompt」（`if (self->app_auth_prompt != NULL) return FALSE;`）时返回
# FALSE；gdbus-codegen skeleton 把「handler 未处理」翻译成该 UnknownMethod 错误串
# （见 /usr/share/glib-2.0/codegen/codegen.py：
#  g_dbus_method_invocation_return_error(..., G_DBUS_ERROR_UNKNOWN_METHOD,
#  "Method %s is not implemented on interface %s", ...)）。
#
# 用法（四种模式，均零设备零网络）：
#   portal-access-unknownmethod-selftest.sh                 # 机制复现（gdbus-codegen+gcc+gio+dbus-run-session）
#   portal-access-unknownmethod-selftest.sh --source DIR     # phosh 源树静态判据（0.59.0 源）
#   portal-access-unknownmethod-selftest.sh --binary ELF     # phosh 二进制 strings 判据
#   portal-access-unknownmethod-selftest.sh --conf FILE --portals-dir DIR
#                                                            # 候选 portals.conf 判据（Access 后端有 .portal 且声明 Access）
# 退出码：0 = PASS；1 = FAIL；2 = 环境缺失（诚实 SKIP）/用法错。
set -euo pipefail

die_usage() { echo "usage: $0 [--source DIR | --binary ELF | --conf FILE --portals-dir DIR]" >&2; exit 2; }

mode=repro
src=""; bin=""; conf=""; portals_dir=""
while [ $# -gt 0 ]; do
  case "$1" in
    --source) mode=source; src=${2:-}; shift 2 ;;
    --binary) mode=binary; bin=${2:-}; shift 2 ;;
    --conf) mode=conf; conf=${2:-}; shift 2 ;;
    --portals-dir) portals_dir=${2:-}; shift 2 ;;
    -h|--help) sed -n '2,22p' "$0"; exit 0 ;;
    *) die_usage ;;
  esac
done

# ---------------------------------------------------------------------------
# 机制复现：用 phosh 自己的 Access XML 生成 gdbus-codegen skeleton，按 phosh 的
# iface_init 接线方式实现 handle_access_dialog；"busy" 对应 app_auth_prompt != NULL。
# ---------------------------------------------------------------------------
run_repro() {
  for t in gdbus-codegen gcc pkg-config dbus-run-session; do
    command -v "$t" >/dev/null 2>&1 || { echo "SKIP: 缺 $t" >&2; exit 2; }
  done
  pkg-config --exists gio-2.0 || { echo "SKIP: 缺 gio-2.0 开发件" >&2; exit 2; }

  work=$(mktemp -d "${TMPDIR:-/tmp}/portal-access-selftest.XXXXXX")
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
/* 复刻 phosh src/portal-access-manager.c 的接线：
 * G_DEFINE_TYPE_WITH_CODE(... PHOSH_DBUS_TYPE_IMPL_PORTAL_ACCESS_SKELETON,
 *   G_IMPLEMENT_INTERFACE(...)) + iface->handle_access_dialog = handle_access_dialog;
 * busy=TRUE 对应 if (self->app_auth_prompt != NULL) return FALSE; */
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
  if (self->busy)
    return FALSE;  /* phosh 0.59.0: if (self->app_auth_prompt != NULL) return FALSE; */
  test_portal_access_complete_access_dialog (object, invocation, 0,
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
                             "", "", "\u5141\u8bb8\u5e94\u7528\u4f7f\u7528\u6444\u50cf\u5934\u5417\uff1f",
                             "\u6709\u5e94\u7528\u8bf7\u6c42\u8bbf\u95ee\u6444\u50cf\u5934",
                             "\u60a8\u53ef\u968f\u65f6\u5728\u9690\u79c1\u8bbe\u7f6e\u4e2d\u4fee\u6539\u8be5\u6743\u9650",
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
  call_it (conn, "busy=TRUE  (phosh: app_auth_prompt != NULL)");
  am->busy = FALSE;
  call_it (conn, "busy=FALSE (prompt free)");
  return 0;
}
EOF

  ( cd "$work" \
    && gdbus-codegen --generate-c-code=testportal --c-namespace=TestPortal \
         --interface-prefix=org.freedesktop.impl.portal. access.xml \
    && gcc -Wall -Wno-unused-parameter -o selftest selftest.c testportal.c \
         $(pkg-config --cflags --libs gio-2.0) ) || { echo "FAIL: 复现件编译失败" >&2; exit 1; }

  out=$(cd "$work" && dbus-run-session -- ./selftest 2>/dev/null)
  echo "$out"
  want_err='ERROR name=g-dbus-error-quark message=GDBus.Error:org.freedesktop.DBus.Error.UnknownMethod: Method AccessDialog is not implemented on interface org.freedesktop.impl.portal.Access'
  ok=0
  if grep -F -- "busy=TRUE" <<<"$out" | grep -Fq -- "$want_err"; then
    echo "PASS[repro]: handler 返回 FALSE ⇒ 精确复现设备上的 UnknownMethod 串"
    ok=$((ok + 1))
  else
    echo "FAIL[repro]: busy=TRUE 未复现 UnknownMethod 串" >&2
  fi
  if grep -F -- "busy=FALSE" <<<"$out" | grep -Fq -- "OK reply=(uint32 0,"; then
    echo "PASS[repro]: handler 返回 TRUE ⇒ 正常回 (response 0, results)"
    ok=$((ok + 1))
  else
    echo "FAIL[repro]: busy=FALSE 未得到正常应答" >&2
  fi
  [ "$ok" = 2 ] || exit 1
  exit 0
}

# ---------------------------------------------------------------------------
# 源树静态判据（phosh 0.59.0 源）
# ---------------------------------------------------------------------------
run_source() {
  [ -d "$src" ] || { echo "SKIP: 源树不存在: $src" >&2; exit 2; }
  f="$src/src/portal-access-manager.c"
  req="$src/src/portal-request.c"
  portal="$src/data/phosh-shell.portal"
  conf="$src/data/phosh-portals.conf"
  xml="$src/src/dbus/org.freedesktop.impl.portal.xml"
  for x in "$f" "$portal" "$conf" "$xml"; do
    [ -f "$x" ] || { echo "FAIL: 缺 $x" >&2; exit 1; }
  done
  fail=0
  # 1) guard：handle_access_dialog 里 app_auth_prompt != NULL 时 return FALSE
  if grep -n -A2 'if (self->app_auth_prompt != NULL) {' "$f" | grep -q 'return FALSE;'; then
    echo "PASS[source]: $(grep -n -A2 'if (self->app_auth_prompt != NULL) {' "$f" | tr '\n' ' ')"
  else
    echo "FAIL[source]: $f 缺 app_auth_prompt != NULL → return FALSE guard" >&2; fail=1
  fi
  # 2) 门户声明：phosh-shell.portal ↔ phosh-portals.conf 都把 Access 指到 phosh-shell
  grep -qx 'DBusName=mobi.phosh.Shell.Portal' "$portal" && grep -q '^Interfaces=.*org.freedesktop.impl.portal.Access' "$portal" \
    && echo "PASS[source]: phosh-shell.portal = mobi.phosh.Shell.Portal + Access" || { echo "FAIL[source]: phosh-shell.portal 声明不符" >&2; fail=1; }
  grep -qx 'org.freedesktop.impl.portal.Access=phosh-shell;' "$conf" \
    && echo "PASS[source]: phosh-portals.conf Access=phosh-shell;" || { echo "FAIL[source]: phosh-portals.conf 未把 Access 指到 phosh-shell" >&2; fail=1; }
  # 3) XML 声明（introspection 能看到 AccessDialog 的来源）
  grep -q '<method name="AccessDialog">' "$xml" && echo "PASS[source]: 门户 XML 声明 AccessDialog" || { echo "FAIL[source]: XML 缺 AccessDialog" >&2; fail=1; }
  # 4) 附带发现（只报告，不计 FAIL）：portal-request.c 的 exported 置位写在了 export 失败分支
  if [ -f "$req" ] && grep -n -B1 'self->exported = TRUE;' "$req" | grep -q 'g_warning'; then
    echo "NOTE[source]: portal-request.c 的 exported=TRUE 在 export 失败分支（成功时 exported 仍 FALSE ⇒ unexport/Close 不生效，请求对象残留）"
  fi
  [ "$fail" = 0 ] || exit 1
  echo "sha256: $(sha256sum "$f" "$req" "$portal" "$conf" "$xml" | awk '{print $1" "$2}' | tr '\n' ';')"
  exit 0
}

# ---------------------------------------------------------------------------
# 二进制 strings 判据
# ---------------------------------------------------------------------------
run_binary() {
  [ -f "$bin" ] || { echo "SKIP: 二进制不存在: $bin" >&2; exit 2; }
  command -v strings >/dev/null 2>&1 || { echo "SKIP: 缺 strings" >&2; exit 2; }
  have=$(strings -a "$bin")
  fail=0
  for s in 'Method %s is not implemented on interface %s' 'AccessDialog' 'mobi.phosh.Shell.Portal' 'org.freedesktop.impl.portal.Access'; do
    if grep -Fq -- "$s" <<<"$have"; then
      echo "PASS[binary]: 命中 '$s'"
    else
      echo "FAIL[binary]: 未命中 '$s'" >&2; fail=1
    fi
  done
  [ "$fail" = 0 ] || exit 1
  echo "PASS[binary]: $bin 带 gdbus-codegen skeleton 的 UnknownMethod 文案（Access 门户走该 skeleton）"
  exit 0
}

# ---------------------------------------------------------------------------
# 候选 portals.conf 判据
# ---------------------------------------------------------------------------
run_conf() {
  [ -f "$conf" ] || { echo "SKIP: 候选 conf 不存在: $conf" >&2; exit 2; }
  [ -d "$portals_dir" ] || { echo "SKIP: portals 目录不存在: $portals_dir" >&2; exit 2; }
  val=$(sed -n 's/^[[:space:]]*org\.freedesktop\.impl\.portal\.Access[[:space:]]*=[[:space:]]*//p' "$conf" | tail -1)
  [ -n "$val" ] || { echo "FAIL[conf]: 未设 org.freedesktop.impl.portal.Access" >&2; exit 1; }
  echo "conf Access 后端列表 = '$val'"
  first=$(printf '%s' "$val" | tr ';' '\n' | grep -v '^$' | head -1)
  if [ -z "$first" ] || [ "$first" = none ]; then echo "FAIL[conf]: 首后端为 none/空 ⇒ Access 不提供" >&2; exit 1; fi
  p="$portals_dir/$first.portal"
  [ -f "$p" ] || { echo "FAIL[conf]: 缺 $p" >&2; exit 1; }
  grep -q '^Interfaces=.*org.freedesktop.impl.portal.Access' "$p" \
    && echo "PASS[conf]: $p 声明 org.freedesktop.impl.portal.Access（首后端 = $first）" \
    || { echo "FAIL[conf]: $p 未声明 Access" >&2; exit 1; }
  grep -qx 'UseIn=phosh' "$conf" && echo "NOTE[conf]: 候选 conf 带 UseIn（portals.conf 不用 UseIn，只有 .portal 才有）" || true
  exit 0
}

case "$mode" in
  repro) run_repro ;;
  source) run_source ;;
  binary) run_binary ;;
  conf) run_conf ;;
  *) die_usage ;;
esac
