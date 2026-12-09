# TP – Services Réseaux Avancés

**DGI-ESP / UCAD · L3 GLSI · Dr. GUEYE · 2026-2027**

**Étudiant :** Serigne Fallou Niang Diouf (L3GLSIA)
**Binôme :** Fabrice Théophile Diedhiou

Ce dépôt regroupe les comptes rendus des TP de Services Réseaux Avancés : trois TP d'accès à distance, puis un TP sur le DHCP. Chaque dossier contient le rapport (`README.md`) et ses captures d'écran.

| TP | Sujet | Ce qui a été réalisé |
|---|---|---|
| [**1 – SSH**](1-SSH/) | Mise en place du protocole SSH | Serveur OpenSSH sur une VM Debian, connexion depuis Windows, authentification par clé, tunnels SSH vers un serveur web et une base MariaDB |
| [**2 – RDP**](2-RDP/) | Configuration et utilisation de Remote Desktop Protocol | Serveur RDP (xrdp) sur la VM, clients Windows (`mstsc`) et Linux (Remmina), serveur RDP intégré à VirtualBox, RDP dans un tunnel SSH |
| [**3 – VNC / noVNC**](3-VNC-noVNC/) | Configuration et utilisation de VNC et noVNC | Serveur TigerVNC avec bureau XFCE, client TigerVNC, tunnel SSH vérifié par analyse du trafic, accès par navigateur avec noVNC, démarrage automatique et questions de réflexion |
| [**4 – DHCP Kea**](4-DHCP-Kea/) | Serveur DHCP ISC Kea et stockage des baux dans MariaDB | Serveur Kea avec un pool et une réservation par adresse MAC, validation avec `kea-dhcp4 -t`, cycle DORA observé avec tshark, baux stockés dans MariaDB et lus par l'API REST (`lease4-get-all`) |

## Environnement des TP 1 à 3

| Rôle | Machine | Adresse |
|---|---|---|
| Serveur | VM Debian 13 sous VirtualBox, carte réseau en accès par pont | 192.168.100.60 |
| Client | PC Windows 11 (et Ubuntu sous WSL2 comme client Linux) | 192.168.100.57 |

Le TP 4 a son propre environnement : Ubuntu 24.04 sous WSL 2, avec un réseau interne virtuel 192.168.10.0/24 (voir [son dossier](4-DHCP-Kea/)).

## Fil conducteur

Les trois premiers TP montrent trois façons de prendre la main sur une machine à distance :
- **SSH**, en ligne de commande ;
- **RDP** et **VNC**, en mode graphique ;
- **noVNC**, depuis un simple navigateur.

Ils partagent une même idée de sécurité : **RDP, VNC et noVNC peuvent passer dans un tunnel SSH**, pour ne pas exposer leurs ports sur le réseau. Cette technique est vue au TP 1 et réutilisée aux TP 2 et 3.

Le TP 4 porte sur un autre service : la **distribution automatique des adresses IP** par un serveur DHCP (Kea), dont les baux sont enregistrés dans une base MariaDB.
