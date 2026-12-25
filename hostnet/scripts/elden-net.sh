#!/bin/bash
# Configure the host side of the TB322FC USB-NCM link (tablet is 192.168.7.1).
# Run once per tablet boot (the NCM iface re-enumerates and loses its addrs):
#   sudo bash hostnet/scripts/elden-net.sh
set -e
IF=${IF:-$(ip -br link | awk '/enx/{print $1; exit}')}
HOST_IP=${HOST_IP:-192.168.7.2}
DEVICE_IP=${DEVICE_IP:-192.168.7.1}
if [ -z "$IF" ]; then
	echo "no enx (USB-NCM) interface found - is the gadget up?" >&2
	exit 1
fi
ip addr flush dev "$IF" 2>/dev/null || true
ip addr add "$HOST_IP/24" dev "$IF"
ip link set "$IF" up
echo "interface : $IF"
echo "host ip   : $HOST_IP/24"
echo "tablet    : $DEVICE_IP"
echo
echo "now:  ssh -o StrictHostKeyChecking=no root@$DEVICE_IP"
