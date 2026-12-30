# usb-hs-mux schema contract (dwc3 v19 0001)

Source of truth: `0001-work/usb-hs-mux.yaml` (v19 0001 patch). Driver/DTS lanes read this
instead of re-deriving intent from the yaml.

## (a) `usb-hs-mux` node properties

| property | required | definition |
|---|---|---|
| `compatible` | yes | const `"usb-hs-mux"` |
| `mux-controls` | yes | `$ref: /schemas/mux/mux-consumer.yaml#/properties/mux-controls`, `maxItems: 1` |
| `usb-role-switch` | yes | `$ref: /schemas/usb/usb-drd.yaml#/properties/usb-role-switch` (empty/flag property) |
| `ports` | yes | `$ref: /schemas/graph.yaml#/properties/ports`, `required: [port@0, port@1, port@2]`; extra or duplicated `port@N` and `reg` values outside 0/1/2 are not expressible in the schema and are rejected by the driver with `-EINVAL` |
| anything else | no | `additionalProperties: false` |

`usb-role-switch` is a **device-level** flag on the mux node: the mux is the device that
assigns the USB data role of its connectors, one role switch per connector port. It is not
a per-link property and is not allowed on endpoints or ports.

## (b) the three ports

`ports` needs `#address-cells = <1>; #size-cells = <0>;`; every port requires one `endpoint`.

| port | reg | meaning | mux state |
|---|---|---|---|
| `port@0` | 0 | connector 0 (HS D+/D-) | 0 (`mux_control_select(mux, 0)`) |
| `port@1` | 1 | connector 1 (HS D+/D-) | 1 (`mux_control_select(mux, 1)`) |
| `port@2` | 2 | upstream: the USB controller's HS port | none, never selected |

Rule set (video-mux precedent, `Documentation/devicetree/bindings/media/video-mux.yaml`):
the **last** port is the upstream/controller port; every other port is a connector port and
its `reg` value is the multiplexer state that selects it. Consequences:

- mux state encoding = port `reg` (video-mux precedent): there is **no** `mux-states`
  property, even though the v18 review reply floated that name; state N is `port@N`'s
  `reg` value and `mux_control_select(mux, N)` selects it.
- state is encoded in the port node's `reg`; endpoints carry only `remote-endpoint`, so no
  mux-state property and no `usb-role-switch` live inside port or endpoint nodes.
- two ports can never share a state (distinct `reg` by construction), and the fixed
  `required: [port@0, port@1, port@2]` rejects an empty or single-port `ports` node.
- the schema accepts any `port@N` (`patternProperties '^port@[0-9a-f]+$'`) and any `reg`;
  a fourth port, a duplicated `reg` or `reg >= 2` on a connector port is rejected by the
  driver at probe time with `-EINVAL` (see 0003 probe), not by the binding.
- the binding is exactly a 2:1 mux (two connector ports). A wider mux needs a binding
  change; there is no `enum: [0, 1]` property to widen.

Graph shape — controller and connector nodes are shaped exactly as without the mux:

```
usb-hs-mux {                       usb@4a030000 {            connector-0 {
  ports {                            port {                    compatible = "usb-c-connector";
    port@0 { reg = <0>;                usb_hs: endpoint {      port {
      endpoint { remote-endpoint       remote-endpoint =         endpoint {
        = <&connector0_hs>; }; };        <&usb_hs_mux_ctrl_hs>;   remote-endpoint
    };                                   }; };                     = <&usb_hs_mux_conn0>; };
    port@1 { reg = <1>; ... };       };                         };
    port@2 { reg = <2>;                                        };
      endpoint { remote-endpoint = <&usb_hs>; }; };
  };
};
```

Each link is 1:1 and bidirectional (`remote-endpoint` on both sides).

## (c) how each connector's mux state is read from DT

For every endpoint of the mux node: take its parent port (`fwnode_get_parent`), read `reg`:

- `reg` 0 or 1 -> connector port, `state = reg`, remote port parent is the connector node.
- `reg` 2 -> upstream port, remote port parent is the USB controller node.

Driver sketch (replaces v18's `fwnode_property_read_u32(ep, "mux-state")`):

```c
fwnode_graph_for_each_endpoint(dev_fwnode(dev), ep) {
        port = fwnode_get_parent(ep);                  /* port@N */
        fwnode_property_read_u32(port, "reg", &state);
        ...
}
```

API note (corrected, see P2-5 of the audit): `fwnode_graph_get_port_parent(ep)` does
**not** return `port@N`. Per `drivers/base/property.c:1155-1175` ("Return: the firmware
node of the device the @endpoint belongs to") it does `port = fwnode_get_parent(endpoint)`
and then `graph_get_port_parent`, i.e. it returns the port's parent **device** node (the
mux node here). The driver therefore uses `fwnode_get_parent(ep)` to reach `port@N`; the
contract intent (read `reg` from the port node) is unchanged.

`ports[i].state = i` for i in {0, 1}; `mux_control_select(mux, ports[i].state)`.

## (d) how the controller is found

No custom phandle. Take `port@2` (`reg = <2>`) -> its endpoint -> remote port parent via
`fwnode_graph_get_remote_port_parent(ep)`, which is the USB controller node, then
`usb_role_switch_find_by_fwnode(ctrl_fwnode)` (unchanged from v18's lookup call, only the
phandle source changes from `fwnode_find_reference(dev, "usb-controller", 0)` to the graph).
The controller's own role switch stays registered on the controller node by dwc3. Using a
graph link (not a custom phandle) is what gives fw_devlink a supplier/consumer link
(`parse_remote_endpoint()` in `drivers/of/property.c`).

## (e) where `usb-role-switch` is

On the `usb-hs-mux` node itself, required (see (a)). Definition comes from
`Documentation/devicetree/bindings/usb/usb-drd.yaml`; the v18 local
`$ref: /schemas/types.yaml#/definitions/flag` is gone and the property is gone from the
endpoints.

## (f) fwnode the connector-side role switch lookup must use

- The driver registers one role switch per connector port with
  `desc.fwnode` = the fwnode of the mux **port node** (`port@0` / `port@1`), not the
  endpoint node and not the mux node. `desc.name` as today (`<dev>-port0`, `<dev>-port1`).
- Connector side (`drivers/usb/roles/class.c`, v19 0002): for each of the caller's graph
  endpoints:
  1. `remote_port = fwnode_graph_get_remote_port(ep)` — the mux connector port;
  2. `parent = fwnode_graph_get_remote_port_parent(ep)` — the mux node;
  3. `fwnode_property_present(parent, "usb-role-switch")` is the **provider marker**: if the
     parent does not have it, skip this endpoint (no mux here); if it does, the switch is
     `usb_role_switch_match(remote_port, NULL, NULL)` — note `id = NULL`, because the flag
     is no longer on the endpoint the matcher receives;
  4. registered switch found (`!IS_ERR_OR_NULL(sw)`) -> return it; no switch registered on
     that port -> keep iterating and finally return NULL, so the existing
     `device_connection_find_match()` / `fwnode_connection_find_match()` decides
     (`usb_role_switch_at_endpoint()` never propagates `-EPROBE_DEFER` itself; that was the
     P1-1 regression of the first v19 cut).
- Consequences of the NULL fallback (both regression shapes, verified statically):
  - mux shape, switch not probed yet: the old path matches the **mux node**
    (`fwnode_graph_get_remote_port_parent(ep)`), which carries `usb-role-switch`, and no
    role switch device is registered on that node, so `usb_role_switch_match(node,
    "usb-role-switch", ...)` returns `ERR_PTR(-EPROBE_DEFER)` -> deferral is preserved.
  - connector -> controller shape (switch registered on the controller node, e.g.
    `arch/arm64/boot/dts/freescale/imx8mp-evk.dts:672-685` connector `usb_con` endpoint
    `typec_con_hs` -> `:916-935` `&usb_dwc3_0` with `usb-role-switch`, registered by
    `drivers/usb/dwc3/drd.c:515-521` on `dev_fwnode(dwc->dev)`; same for
    `arch/arm64/boot/dts/nvidia/tegra234-p3740-0002+p3701-0008.dts:104-116,194-205` with
    `drivers/phy/tegra/xusb.c:674-693`): the fallback matches the controller node and
    returns the controller's switch, as before the series.
- Uniqueness: a connector's HS endpoint can only point at one mux port, and one switch is
  registered per port, so each connector resolves to exactly its own switch.
- Known limitation to state in 0002: the same helper run on the *controller's* endpoint
  sees `parent = usb-hs-mux` (which has `usb-role-switch`) and `remote_port = port@2`,
  where no switch is registered, so it returns NULL and the connection lookup runs on the
  mux node (flag present, no switch there) -> `-EPROBE_DEFER`. Only connector/Type-C code
  calls `usb_role_switch_get()`/`fwnode_usb_role_switch_get()`; controllers register their
  own switch instead of looking one up, so this path is not hit today.

## (g) knock-on edits for the other lanes

- `usb-hs-mux.c`: drop `fwnode_find_reference(dev, "usb-controller", 0)` and the endpoint
  `mux-state` / `usb-role-switch` reads; iterate ports by `reg` as in (c)/(d); register each
  switch on the port fwnode as in (f).
- `class.c` 0002: `usb_role_switch_at_endpoint()` switches from the remote endpoint to the
  remote port and from `id = "usb-role-switch"` to the parent-node marker test in (f).
- Board DTS: `usb-hs-mux` node gains `usb-role-switch;`, loses `usb-controller`; its
  `ports` become `port@0/port@1/port@2` with `reg` and link-only endpoints; the dwc3 HS port
  endpoint and each connector `port@0` endpoint point at the mux ports.
- 0003 MAINTAINERS hunk adds `F: drivers/usb/roles/usb-hs-mux.c` under the same entry that
  0001 inserts between `USB HID PID DRIVERS` and `USB INTEL XHCI ROLE MUX DRIVER`.
