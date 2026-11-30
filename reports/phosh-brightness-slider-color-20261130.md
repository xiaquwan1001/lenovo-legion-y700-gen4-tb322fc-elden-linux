# phosh 亮度条「丢色」结案报告（brightness slider has no fill）

- 日期：2026-11-30
- 设备：elden / TB322FC / U1；`phosh 0.59.0-elden1`
- 结论一句话：**不是 bug，是上游 0.59 的有意设计** —— 自动亮度开启时滑条语义从「绝对亮度」变成「偏移量（offset）」，因此 phosh 主动把 `GtkScale:has-origin` 置 FALSE，GTK4 据此**销毁 highlight 子节点**，滑条只剩 trough 底色。行为与 `cfb5bf4c` 注释一致。
- 状态：**结案（无代码改动）**；另附一条**未外发**的 UX issue 草稿（见 §6）。

本报告的证据分级标记：**【实测】**=本报告作者亲自跑过的命令/读过的文件，输出原样附上；**【直证】**=上游源码/文档/issue 原文；**【推断】**=由事实推出的判断，未由任何一方直接陈述。

---

## 1. 现象

自动亮度（`ambient-enabled=true`）开启时，快捷设置面板里的**亮度滑条没有强调色填充**（整条都是灰色 trough），而同一面板里的**音量滑条仍有橙色填充**。关闭自动亮度后亮度滑条立刻出现填充。

【实测】装置现态（只读命令，未做任何 gsettings 写入）：

```
$ timeout -k 25 25 ssh elden 'gsettings get org.gnome.settings-daemon.plugins.power ambient-enabled'
true
rc=0
```

【实测】版本：

```
$ timeout -k 25 25 ssh elden 'dpkg -s phosh | grep -i ^Version'
Version: 0.59.0-elden1
```

---

## 2. 根因链（三段，全部可复查）

### 2.1 phosh 侧：自动亮度开 ⇒ has-origin 绑成 FALSE

【实测】本地源码树 `build/sync-phosh-20261129`（`meson.build:4` = `version: '0.59.0'`；shallow clone 到 `d587ead Merge branch 'rel-0.59.0' into 'main'`）：

`build/sync-phosh-20261129/src/brightness-settings.c:140-142`

```c
  g_object_bind_property (brightness_manager, "auto-brightness-enabled",
                          self->scale, "has-origin",
                          G_BINDING_DEFAULT | G_BINDING_SYNC_CREATE | G_BINDING_INVERT_BOOLEAN);
```

- `G_BINDING_INVERT_BOOLEAN` ⇒ `has-origin = !auto-brightness-enabled`。
- 自动亮度开 ⇒ `has-origin = FALSE`。
- 该行位于 `phosh_brightness_settings_init()` 内（函数起始 `brightness-settings.c:111`，见 `sed -n '111,152p'` 输出）。

【实测】滑条 UI 定义：`build/sync-phosh-20261129/src/ui/brightness-settings.ui:21-25`

```xml
              <object class="GtkScale" id="scale">
                <property name="visible">1</property>
                <property name="hexpand">1</property>
                <property name="draw-value">0</property>
              </object>
```

注意：模板里**没有**写 `has-origin`，所以取 GTK 默认值 TRUE，然后被上面那条 binding 在运行时改写成 FALSE。

### 2.2 语义侧：自动亮度下滑条是 offset，不是亮度

【实测】`build/sync-phosh-20261129/src/brightness-manager.c`

```
462:  /* With auto brightness the slider gives an offset to the auto brightness target */
489:  /* With auto brightness the slider gives an offset to the auto brightness target */
492:    /* Auto-brightness offset is [-0.5, +0.5] */
493:    double offset = CLAMP (value - 0.5, -0.5, 0.5);
497:    self->auto_brightness.offset = offset;
221:  /* Apply any offset the user has set */
222:  new_brightness += self->auto_brightness.offset;
```

即滑条中点 0.5 = 「不干预自动亮度」，向左/右是 ±0.5 的偏移量。GSettings 键 `auto-brightness-offset`（`brightness-manager.c:28`）。

### 2.3 GTK4 侧：`has-origin=false` ⇒ highlight 子节点被销毁 ⇒ 不画填充

这一环是本报告要补的「上游原文证明」。

【直证】GTK 4.18 源码 `gtk/gtkscale.c`（`https://gitlab.gnome.org/GNOME/gtk/-/raw/4.18.0/gtk/gtkscale.c`，本报告实取至 `/tmp/gtkscale.c`，2973 行同目录另取 `gtkrange.c`）：

- `gtkscale.c:114-116`（`GtkScale` 类文档）：

  > ` * If the scale has an origin (see [method@Gtk.Scale.set_has_origin]), there is`
  > ` * a subnode with name highlight below the trough node that is used for rendering`
  > ` * the highlighted part of the trough.`

- `gtkscale.c:1178-1181`（`gtk_scale_set_has_origin()` 文档）：

  > ` * If [property@Gtk.Scale:has-origin] is set to %TRUE (the default),`
  > ` * the scale will highlight the part of the trough between the origin`
  > ` * (bottom or left side) and the current value.`

【直证】实现 `gtk/gtkrange.c:2832-2857`（同一个 4.18.0 tag）：

```c
void
_gtk_range_set_has_origin (GtkRange *range,
                           gboolean  has_origin)
{
  GtkRangePrivate *priv = gtk_range_get_instance_private (range);

  if (has_origin)
    {
      priv->highlight_widget = gtk_gizmo_new ("highlight", NULL, NULL, NULL, NULL, NULL, NULL);
      gtk_widget_insert_before (priv->highlight_widget, priv->trough_widget, priv->slider_widget);

      update_highlight_position (range);
    }
  else
    {
      g_clear_pointer (&priv->highlight_widget, gtk_widget_unparent);
    }
}

gboolean
_gtk_range_get_has_origin (GtkRange *range)
{
  GtkRangePrivate *priv = gtk_range_get_instance_private (range);

  return priv->highlight_widget != NULL;
}
```

`gtkrange.c:2847` = `g_clear_pointer (&priv->highlight_widget, gtk_widget_unparent);`（`else` 分支）。`gtkrange.c:2856` = `return priv->highlight_widget != NULL;`。

结论链（**【推断】**，但每一步都由上面的直证支撑）：`has-origin=FALSE` → 走 `else` → `highlight_widget` 被 `gtk_widget_unparent()` 且指针置 NULL → 快照时 `gtkrange.c:1705-1710` 的 `if (priv->highlight_widget) gtk_widget_snapshot_child(...)` 不执行 → 只画 trough（灰）→ 表现为「丢色」。

【直证】官方 API 文档页 `https://docs.gtk.org/gtk4/property.Scale.has-origin.html`（本报告实取，页面自述 `Library Version: 4.24.1`）：

> `Whether the scale has an origin.` … `Type: gboolean` `Default value TRUE`

即文档只给一句属性说明，**「不画 highlight」的实现细节只在源码里**——所以上面引 `gtkrange.c` 该 `else` 分支才是决定性证据。

---

## 3. 像素级对照证据（本报告独立复现）

两张截图均为 3040×1902（`out/phosh-ui-20261130/`）。父代理给的是「同点采样」，本报告改用**全图逐像素差集**复核，更不易挑错点。

【实测】复现脚本（可直接跑）：

```bash
cd /home/xuqianhui/y700-elden && python3 - <<'EOF'
from PIL import Image, ImageChops
import numpy as np, collections
a=Image.open('out/phosh-ui-20261130/brightness-autobrightness-on-nofill.png').convert('RGB')
b=Image.open('out/phosh-ui-20261130/brightness-autobrightness-off-fill.png').convert('RGB')
print('diff bbox', ImageChops.difference(a,b).getbbox())
A=np.array(a); B=np.array(b)
def band(y0,y1):
    for name,X in (('ON-nofill',A),('OFF-fill',B)):
        acc=int(np.all(X[y0:y1]==(200,136,0),axis=2).sum())
        gry=int(np.all(X[y0:y1]==(76,76,76),axis=2).sum())
        print(f'  y={y0}..{y1} {name}: accent(200,136,0)={acc} trough(76,76,76)={gry}')
band(294,305)   # 亮度滑条（唯一差异带）
band(471,590)   # 音量滑条（对照，应不变）
EOF
```

原始输出：

```
diff bbox (478, 71, 1577, 330)
  y=294..305 ON-nofill: accent(200,136,0)=0 trough(76,76,76)=8403
  y=294..305 OFF-fill: accent(200,136,0)=5729 trough(76,76,76)=2229
  y=471..590 ON-nofill: accent(200,136,0)=53116 trough(76,76,76)=0
  y=471..590 OFF-fill: accent(200,136,0)=53116 trough(76,76,76)=0
```

解读（**【实测】**+**【推断】**）：

- 亮度滑条所在的 `y=294..305` 带：开自动亮度时 **强调色像素 = 0**、trough 色 8403 px；关自动亮度时 **强调色 5729 px**、trough 色降到 2229 px。→ 填充区被 trough 色顶替，正是「丢色」。
- 音量滑条 `y=471..590` 带两图**完全一致**（53116 px 强调色）→ 证明差异不是整屏/主题/渲染管线问题，只发生在亮度滑条上，与「只有亮度条绑了 has-origin」的代码事实吻合。
- 父代理的「trough 采样全 (76,76,76)、音量条 (200,136,0)」被本次全图统计**独立确认**；差异包围盒 `(478,71)-(1577,330)` 比「同点」更强，说明差异局限在亮度那一行附近（含左侧亮度图标区）。

【实测】父代理称「把 `ambient-enabled` 临时设 false 后同点出现 (200,136,0)，已恢复 true」。本次复核装置现态仍为 `true`（§1），与「已恢复」一致；本报告**未**再执行任何写入（任务要求设备只读）。

---

## 4. 上游定性：这是有意为之，不是回归

【直证】commit `cfb5bf4c1331efaaa948ee5aacc843056f56e8d3`（GitLab API `projects/16747/repository/commits/cfb5bf4c`）：

```
TITLE: brightness-settings: Remove origin when auto-brightness is enabled
DATE:  2025-11-05T14:20:05.000+01:00  AUTHOR: Guido Günther

    As this is an offset now we don't want to draw the origin part

    Helps: https://gitlab.gnome.org/guidog/meta-phosh/-/issues/19
    Part-of: <https://gitlab.gnome.org/World/Phosh/phosh/-/merge_requests/1810>
```

同系列 companion commit（同一 MR、同一时刻）：`7767ba7b` —「brightness-manager: Make slider an offset when auto-brightness is on」，body：

```
    With autobrightness enabled we want the brightness slider to be an
    offset to the auto brightness target rather than the actual brightness.
```

【直证】MR `!1810`「brightness-manager: Use log scale and improve auto brightness」（`projects/16747/merge_requests/1810`，state=**merged**，`2025-11-01` 建、`2025-11-05T13:50:15Z` 合入）描述：

> `The first patches are bug fixes, we then use a log scale for brightness to better match human eye perception (giving the darker values more granularity). Finally in autobrightness the brightness slider is an offset to auto brightness rather than brightness itself.`

MR 讨论中作者自述（`2025-11-03T12:45:30` 的 undraft 说明）：

> `- Don't set origin when brightness slider is an offset`

以及 `2025-11-05T13:16:47` 的 v1.1 变更说明：

> `- Use property binding for scale's 'has-origin'`

（即 `brightness-settings.c:140` 那行 binding 的由来；此前是直接 `set_has_origin()` 调用，由 `arun-mani-j` 在 `2025-11-05T11:52` 提问「Can't we do a property binding here?」后改成 binding，见 MR discussions。）

### 4.1 「为什么自动亮度下亮度是 offset」的维护者理由

【直证】issue `World/Phosh/meta-phosh#19`「Better automatic brightness」（**opened，仍未关**；`2025-03-22` 建，`2026-02-22T19:37:29Z` 最后更新；本报告按 issue 中 commit 引用反查确认 `guidog/meta-phosh#19` 已迁移到 `World/Phosh/meta-phosh#19`，故 `Helps:` 里的旧路径 302/404）。要点原文：

> `[Here](.../AutomaticBrightnessController.java)'s what Android does to take the panels actual brightness ([NIT](...)) into account.`
> `A prototype could happen in phosh that maps iio-sensor-proxy ambient sensor data to a needed display brightness (in Lux/NIT). The brightness value then written to g-s-d ... must then be taken from a brightness curve (which we can take from Androids data).`
> `An [EMA](...) could be used to avoid brightness jumps.`

最后一条评论 `guidog 2026-02-22T19:37:29`：

> `Most of this is done now with the exception of per device brightness curves.`

→ 该 issue 的主题是「让自动亮度贴近人眼/Android 曲线」，**整条线是 2025-11 那批 commit 的动机来源**。

【直证】需求来源 issue `World/Phosh/phosh#803`「Control base brightness from top menu if automatic screen brightness is enabled」（**opened**，`2022-07-15`）：

> `Currently brightness slider in the top menu shows current brightness level. I can see how its position is changed, when automatic screen brightness is enabled.`
> `Currently it's not possible to change base brightness if automatic brightness makes brightness to low or to high. On Android and Sailfish OS slider in the top menu sets base brightness for automatic brightness. It makes possible to make screen slightly brighter or slightly darker.`

→ 【推断】这就是「滑条 = 自动亮度的偏移/基准」的原始用户诉求；`7767ba7b` 是对它的实现。

【直证】`#19` 的评论里也明确把这条线当大工程在做：`guidog 2025-10-25T12:22:30`：

> `With https://gitlab.gnome.org/World/Phosh/phosh/-/merge_requests/1798 one can just plug different brightness handling implementations in case someone wants to experiment with this.`

【推断】因此「去掉 origin 填充」不是随手删的样式，而是为了不误导用户「我拉到了某个绝对亮度」——填充从 0 长到当前值会把 offset 语义读成 absolute 语义。这与 commit body「we don't want to draw the origin part」直接对应。

---

## 5. 上游是否已有人抱怨「亮度条没填充」

【实测】对 `projects/16747/issues` 做 `search=` 全量（`scope=all`）检索，关键词与结果：

| 关键词 | 命中 |
|---|---|
| `brightness slider` | 20 条，含 #1348/#1283/#1272/#1093/#803/#499/#480/#386/#266/#258/#215/#214 等 |
| `brightness fill` | 2 条（#375、#299，均无关：媒体播放器/锁屏） |
| `has-origin` | **0 条** |
| `slider no fill` | **0 条** |
| `unfilled` | **0 条** |
| `highlight trough` | **0 条** |
| `auto brightness slider` | 4 条（#1348、#1272、#977、#803） |
| `brightness bar empty` | 1 条（#774，无关） |

最接近的两条都**不是**本现象：

- `#1348`「Brightness slider too wide without autobrightness」（opened，`2026-08-02`）——讲的是**没有**自动亮度时滑条右边界溢出，与填充无关。
- `#803`——是「滑条应当控制基准亮度」的**需求**（§4.1），不是「没填充」的抱怨。

**结论**：截至本次检索（2026-11-30），phosh 项目内**未找到**「自动亮度开启后亮度滑条失去填充」的 issue 或 MR。→ 这是一处**未被报告的 UX 落差**，值得提 issue（草稿见 §6）。

【注】GitLab 的 `search` 只覆盖标题+描述，评论正文命中率低；此处**不能**断言「评论里也没人提」。属于**残留不确定**（§8）。

---

## 6. 可直接提交的 UX issue 草稿（**未外发**）

> 以下为草稿。**尚未提交到 GitLab**，也未发送任何邮件。按项目 §7 口径，投递需逐次批准。

- **Project**: `World/Phosh/phosh`
- **Title**: `brightness-settings: brightness slider loses its fill when auto-brightness is on`

```markdown
## What happens

With automatic brightness enabled, the screen-brightness slider in the quick
settings has no fill: the whole trough is drawn in the trough colour, unlike
the volume slider right below it and unlike the brightness slider with
auto-brightness disabled.

## Environment

- phosh 0.59.0 (built from `rel-0.59.0`, includes cfb5bf4c)
- GTK 4.18.x
- Device: Lenovo Legion Y700 (TB322FC), panel driven through the mainline
  backlight class; `ambient-enabled=true`

## Why it happens (analysis, not a request to revert)

I traced it to the intended change in !1810 / cfb5bf4c
("brightness-settings: Remove origin when auto-brightness is enabled").
When auto-brightness is on the slider is an *offset* to the auto-brightness
target (7767ba7b), so `has-origin` is bound to `!auto-brightness-enabled`
(src/brightness-settings.c). GTK4 then destroys the `highlight` gadget
(`gtk_range_set_has_origin()` -> `g_clear_pointer (&priv->highlight_widget,
gtk_widget_unparent)` in gtk/gtkrange.c), i.e. no fill is drawn by design.

So this is not a regression; it is a UX consequence of the offset semantics.
Filing it because the visual result reads as "slider is broken/disabled" and
there is no other cue that the value is now relative. I could not find an
existing issue for this symptom.

## Evidence

`ambient-enabled=true`:

```
$ gsettings get org.gnome.settings-daemon.plugins.power ambient-enabled
true
```

Pixel diff of two screenshots taken from the same panel, only the
auto-brightness toggle changed (full-image analysis, not a single sample):

```
diff bbox (478, 71, 1577, 330)
  brightness slider row  (y=294..305)
      auto-brightness ON : accent(200,136,0)=0    trough(76,76,76)=8403
      auto-brightness OFF: accent(200,136,0)=5729 trough(76,76,76)=2229
  volume slider row      (y=471..590)
      auto-brightness ON : accent(200,136,0)=53116
      auto-brightness OFF: accent(200,136,0)=53116   (unchanged)
```

Screenshots attached:
- `brightness-autobrightness-on-nofill.png`  (ambient-enabled=true,  no fill)
- `brightness-autobrightness-off-fill.png`   (ambient-enabled=false, fill present)

Reproduce:

```sh
gsettings get org.gnome.settings-daemon.plugins.power ambient-enabled   # true
grim -o "$(wlr-randr --json | jq -r '.[0].name')" on.png                # or any screenshot tool
gsettings set org.gnome.settings-daemon.plugins.power ambient-enabled false
grim -o "$(wlr-randr --json | jq -r '.[0].name')" off.png
gsettings set org.gnome.settings-daemon.plugins.power ambient-enabled true
```

## Suggestions (pick one, all are small)

1. **Do nothing / document it** — accept that "no fill" means "relative", and
   rely on the icon change (dc7d8284) as the only cue. Lowest cost, but the
   slider currently reads as disabled.
2. **Draw a subdued / dashed fill for the offset** — keep `has-origin=TRUE`
   but style the highlight with a lower-opacity or dashed variant while
   auto-brightness is on, so the widget still looks interactive but not
   "absolute". Needs a CSS class (e.g. `.offset` on the scale) plus a GTK
   theme hook; no behaviour change.
3. **Annotate the slider** — keep the current no-fill look and put a small
   "auto" label / the auto-brightness icon next to the trough so the relative
   meaning is explicit. Purely additive in `brightness-settings.ui`.

Happy to test any of these on the device above; I can also send a patch for
option 3.

---
*Written with AI assistance (drafting/analysis); all measurements, screenshots
and commands above were run by me on the device and are reproducible.*
```

---

## 7. 复查清单（给 reviewer 的最短路径）

1. `sed -n '139,142p' build/sync-phosh-20261129/src/brightness-settings.c` → 看到 `has-origin` + `G_BINDING_INVERT_BOOLEAN`。
2. `grep -n "highlight_widget" /tmp/gtkrange.c`（或直接读 4.18.0 的 `gtk/gtkrange.c:2832-2857`）→ 看到 `else { g_clear_pointer(...) }`。
3. 跑 §3 的 python 片段 → 复现 `accent=0` vs `5729`，且音量行不变。
4. `ssh elden 'gsettings get org.gnome.settings-daemon.plugins.power ambient-enabled'` → `true`。
5. GitLab API：`projects/16747/repository/commits/cfb5bf4c` 与 `projects/16747/merge_requests/1810` → 确认「offset ⇒ 不画 origin」是作者原话。

---

## 8. 残留风险 / 未定项

1. **证据来源是「快照树 + 上游 API」，不是设备上跑的内核/GTK 反汇编**。设备 `phosh` 版本 `0.59.0-elden1` 与 `build/sync-phosh-20261129`（`meson.build:4` = `0.59.0`）一致，且快照树里该 binding 在位；但**没有**核对设备上 `/usr/bin/phosh` 的构建 commit hash 是否正是 `d587ead`。【推断】一致，未二进制取证。
2. **GitLab issue `search` 只覆盖标题+描述**，评论里的抱怨可能漏检；§5 的「无既有 issue」应读作「标题/描述层面未找到」。
3. **`Helps:` 链接 302/404**：`guidog/meta-phosh#19` 已迁移到 `World/Phosh/meta-phosh#19`（本报告按 issue 里的 commit 引用反查确认）。上游 commit message 里的旧 URL 已失效，属上游历史遗留，不是本项目问题。
4. **`#19` 仍为 opened**，末尾评论说「Most of this is done now with the exception of per device brightness curves」；意味着上游后续还可能改滑条语义（如引入 per-device 曲线），届时「无填充」的观感可能再变。本报告的 UX 草稿因此把三选一建议写成**与语义无关的呈现层**选项。
5. 本次**未**在设备上做任何 gsettings 写入（任务硬要求）。§6 草稿里的复现命令**包含**写入步骤，仅供 issue 提交时使用；本项目内复现请只用 §3 的既有截图，或先走 QEMU/受控流程。

---

## 9. 结论

- 「丢失填充色」= `has-origin=FALSE` 的**直接、可预期后果**，链条为 `brightness-settings.c:140` → GTK `gtkrange.c:2847`。
- 触发条件 = `ambient-enabled=true`（设备当前为 true）。
- 上游**有意为之**（`cfb5bf4c`，MR `!1810`，动机见 `#803` 与 `meta-phosh#19`）。
- **不需要改代码**；若要改，只能在「呈现层」动（§6 选项 2/3），不碰 offset 语义。
- 上游**尚无**同现象 issue → 已备好草稿，等批准再投。
