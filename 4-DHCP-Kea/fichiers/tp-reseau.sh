#!/bin/bash
# Réseau interne du TP DHCP (l'équivalent du « réseau interne » de VirtualBox)
#  - br-tp    : commutateur virtuel ; le serveur y a l'adresse 192.168.10.1/24
#  - pc1, pc2 : deux postes clients isolés (espaces de noms réseau),
#               chacun avec sa carte eth0, sans adresse IP au départ
set -e

ip link show br-tp >/dev/null 2>&1 || ip link add br-tp type bridge
ip addr replace 192.168.10.1/24 dev br-tp
ip link set br-tp up

poste() {   # poste <nom> <adresse MAC>
  local nom=$1 mac=$2
  ip netns list | grep -qw "$nom" || ip netns add "$nom"
  ip link show "veth-$nom" >/dev/null 2>&1 || \
    ip link add "veth-$nom" type veth peer name eth0 netns "$nom"
  ip link set "veth-$nom" master br-tp up
  ip -n "$nom" link set eth0 address "$mac"
  ip -n "$nom" link set lo up
  ip -n "$nom" link set eth0 up
  mkdir -p "/etc/netns/$nom"            # resolv.conf propre à chaque poste
  touch "/etc/netns/$nom/resolv.conf"
}

poste pc1 02:00:00:00:10:50   # poste qui aura une réservation
poste pc2 02:00:00:00:10:99   # poste sans réservation (pool)
