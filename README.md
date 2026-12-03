# TP – Services Réseaux Avancés

**DGI-ESP / UCAD · L3 GLSI · Dr. GUEYE · 2026-2027**

**Étudiant :** Serigne Fallou Niang Diouf (L3GLSIA)
**Binôme :** Fabrice Théophile Diedhiou

Ce dépôt regroupe les comptes rendus des trois TP d'accès à distance. Chaque dossier contient le rapport (`README.md`) et ses captures d'écran.

| TP | Sujet | Ce qui a été réalisé |
|---|---|---|
| [**1 – SSH**](1-SSH/) | Mise en place du protocole SSH | Serveur OpenSSH sur une VM Debian, connexion depuis Windows, authentification par clé, tunnels SSH vers un serveur web et une base MariaDB |
| [**2 – RDP**](2-RDP/) | Configuration et utilisation de Remote Desktop Protocol | Serveur RDP (xrdp) sur la VM, clients Windows (`mstsc`) et Linux (Remmina), serveur RDP intégré à VirtualBox, RDP dans un tunnel SSH |
| [**3 – VNC / noVNC**](3-VNC-noVNC/) | Configuration et utilisation de VNC et noVNC | Serveur TigerVNC avec bureau XFCE, client TigerVNC, tunnel SSH vérifié par analyse du trafic, accès par navigateur avec noVNC, démarrage automatique et questions de réflexion |

## Environnement commun

| Rôle | Machine | Adresse |
|---|---|---|
| Serveur | VM Debian 13 sous VirtualBox, carte réseau en accès par pont | 192.168.100.60 |
| Client | PC Windows 11 (et Ubuntu sous WSL2 comme client Linux) | 192.168.100.57 |

## Fil conducteur

Les trois TP montrent trois façons de prendre la main sur une machine à distance :
- **SSH**, en ligne de commande ;
- **RDP** et **VNC**, en mode graphique ;
- **noVNC**, depuis un simple navigateur.

Ils partagent une même idée de sécurité : **RDP, VNC et noVNC peuvent passer dans un tunnel SSH**, pour ne pas exposer leurs ports sur le réseau. Cette technique est vue au TP 1 et réutilisée aux TP 2 et 3.
