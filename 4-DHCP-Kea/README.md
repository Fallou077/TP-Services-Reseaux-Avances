# TP : Serveur DHCP ISC Kea et stockage des baux dans MariaDB

**DGI-ESP / UCAD · L3 GLSI · Services Réseaux Avancés · Dr. GUEYE · 2026-2027**

**Étudiant :** Serigne Falou Niang Diouf (L3GLSIA)

**Objectif :** installer le serveur DHCP Kea, lui faire distribuer des adresses sur un sous-réseau (pool + réservation par adresse MAC), observer le cycle DORA, puis enregistrer les baux dans MariaDB et les lire par l'API REST.

## Sommaire

1. [Environnement](#1-environnement)
2. [Installation](#2-installation)
3. [Configuration de Kea](#3-configuration-de-kea)
4. [Validation et redémarrage](#4-validation-et-redémarrage)
5. [Demande d'adresse et cycle DORA](#5-demande-dadresse-et-cycle-dora)
6. [Réservation par adresse MAC](#6-réservation-par-adresse-mac)
7. [Stockage des baux dans MariaDB](#7-stockage-des-baux-dans-mariadb)
8. [Lecture des baux par l'API REST](#8-lecture-des-baux-par-lapi-rest)
9. [Difficultés rencontrées](#9-difficultés-rencontrées)
10. [Conclusion](#10-conclusion)

## 1. Environnement

| Rôle | Machine | Adresse |
|---|---|---|
| Serveur DHCP | Ubuntu 24.04 LTS sous WSL 2 (hôte `srv-falou`), Kea 2.4.1, MariaDB 10.11 | 192.168.10.1 sur le pont `br-tp` |
| Poste pc1 | espace de noms réseau, MAC `02:00:00:00:10:50` | réservée : 192.168.10.50 |
| Poste pc2 | espace de noms réseau, MAC `02:00:00:00:10:99` | prise dans le pool |

Paramètres du sujet :
- sous-réseau 192.168.10.0/24 et passerelle 192.168.10.1 ;
- pool 192.168.10.100 à 192.168.10.200 et réservation 192.168.10.50 ;
- DNS 1.1.1.1 et 8.8.8.8, domaine `glsi.local` ;
- durées 3600 s (bail), 900 s (T1) et 1800 s (T2).

Le TP a été fait sous WSL 2 et non sous VirtualBox. Le pont `br-tp` joue le rôle du « réseau interne » de VirtualBox. Les deux postes clients sont des espaces de noms réseau Linux (`ip netns`) : chacun a sa propre carte, sa propre adresse MAC et sa propre table de routage, comme une VM.

![Topologie du TP](captures/00_topologie.png)

Le réseau est créé au démarrage par le script [`tp-reseau.sh`](fichiers/tp-reseau.sh), lancé par un petit service systemd :

```bash
systemctl enable --now tp-reseau
```

![Le pont br-tp porte 192.168.10.1/24 ; pc1 et pc2 y sont branchés, sans adresse IPv4](captures/01_reseau_interne.png)

## 2. Installation

Toutes les commandes du TP ont été lancées en `root` sur le serveur.

```bash
apt update
apt install -y kea-dhcp4-server kea-admin mariadb-server isc-dhcp-client tcpdump tshark
```

![Installation des paquets](captures/02_installation.png)

![Versions installées](captures/03_versions.png)

## 3. Configuration de Kea

J'ai gardé une copie du fichier d'origine, puis j'ai écrit la configuration du TP dans `/etc/kea/kea-dhcp4.conf` :

![Configuration de Kea](captures/04_configuration_kea.png)

- `interfaces` : Kea écoute sur le pont `br-tp` ;
- `pools` : adresses prêtées de 192.168.10.100 à 192.168.10.200 ;
- `reservations` : la MAC `02:00:00:00:10:50` reçoit toujours 192.168.10.50 ; cette adresse est hors du pool, donc aucun autre poste ne peut l'obtenir ;
- `option-data` : passerelle, serveurs DNS et nom de domaine envoyés avec le bail ;
- `valid-lifetime`, `renew-timer`, `rebind-timer` : 3600, 900 et 1800 secondes ;
- `lease-database` : pour commencer, les baux sont dans un fichier CSV (`memfile`).

## 4. Validation et redémarrage

```bash
kea-dhcp4 -t /etc/kea/kea-dhcp4.conf
systemctl restart kea-dhcp4-server
systemctl status kea-dhcp4-server --no-pager
```

![Validation de la configuration : aucune erreur](captures/05_validation.png)

![Kea redémarré : actif, il écoute sur br-tp](captures/06_redemarrage.png)

## 5. Demande d'adresse et cycle DORA

Dans un premier terminal, tshark écoute le pont côté serveur. Dans un second, pc1 demande une adresse :

```bash
# terminal 1 (serveur)
tshark -i br-tp -f "port 67 or port 68" -a duration:20 -w /root/tp/dora.pcap -P
# terminal 2 (poste pc1)
poste-dhcp pc1 -v
```

`poste-dhcp` est un raccourci que j'ai écrit pour lancer `dhclient` dans le poste voulu : `ip netns exec pc1 dhclient -cf /etc/dhcp/pc1.conf … eth0`.

![Côté serveur : les quatre messages capturés par tshark](captures/07_dora_serveur.png)

![Côté poste : les mêmes messages vus par dhclient](captures/08_dora_client.png)

| Message | De → vers | Rôle |
|---|---|---|
| DISCOVER | 0.0.0.0 → 255.255.255.255 | pc1 cherche un serveur DHCP |
| OFFER | 192.168.10.1 → 192.168.10.50 | Kea propose l'adresse réservée |
| REQUEST | 0.0.0.0 → 255.255.255.255 | pc1 accepte l'offre |
| ACK | 192.168.10.1 → 192.168.10.50 | Kea confirme : le bail commence |

Les quatre messages ont le même identifiant de transaction (`0xb07102`) et l'échange a duré 4,2 ms. La capture est fournie dans [`dora.pcap`](fichiers/dora.pcap), à ouvrir avec Wireshark (filtre `dhcp`).

![pc1 a reçu son adresse, sa passerelle et ses DNS, et il joint le serveur](captures/09_poste_configure.png)

## 6. Réservation par adresse MAC

pc1 libère son bail (`-r`) puis en redemande un, trois fois de suite. Ensuite, pc2 demande une adresse :

```bash
for i in 1 2 3; do poste-dhcp pc1 -r; poste-dhcp pc1; ip netns exec pc1 ip -4 -br addr show eth0; done
poste-dhcp pc2 -v
```

![pc1 reçoit 192.168.10.50 à chaque fois](captures/10_reservation_pc1.png)

![pc2, sans réservation, reçoit 192.168.10.100 du pool](captures/11_pool_pc2.png)

Résultat :
- pc1, dont la MAC est réservée, reçoit toujours 192.168.10.50 ;
- pc2 reçoit la première adresse libre du pool, 192.168.10.100.

## 7. Stockage des baux dans MariaDB

### 7.1 Base et compte

```sql
CREATE DATABASE kea;
CREATE USER 'kea'@'localhost' IDENTIFIED BY 'KeaTP2026';
GRANT ALL PRIVILEGES ON kea.* TO 'kea'@'localhost';
FLUSH PRIVILEGES;
```

![Création de la base kea et du compte kea](captures/12_mariadb_base.png)

### 7.2 Création des tables avec kea-admin

```bash
kea-admin db-init mysql -u kea -p KeaTP2026 -n kea
```

![Schéma créé en version 19.0](captures/13_kea_admin_db_init.png)

### 7.3 Bascule de Kea vers MySQL

Dans `kea-dhcp4.conf`, le bloc `lease-database` passe de `memfile` à `mysql` :

```json
"lease-database": {
    "type": "mysql",
    "name": "kea",
    "user": "kea",
    "password": "KeaTP2026",
    "host": "localhost",
    "port": 3306
},
```

![Le bloc lease-database modifié](captures/14_config_mysql.png)

Après validation (`kea-dhcp4 -t`) et redémarrage, Kea ouvre la base sans erreur :

![Kea démarre sur la base MySQL](captures/15_redemarrage_mysql.png)

### 7.4 Les baux dans la table lease4

La table est vide juste après la bascule : les baux du fichier CSV ne sont pas recopiés. Après une nouvelle demande des deux postes, ils y apparaissent :

```sql
SELECT INET_NTOA(address) AS ip, HEX(hwaddr) AS mac, hostname, valid_lifetime, expire, state FROM lease4;
```

![Les baux de pc1 et pc2 dans MariaDB](captures/16_baux_mariadb.png)

## 8. Lecture des baux par l'API REST

L'API REST est fournie par un programme séparé, `kea-ctrl-agent`. Il reçoit les requêtes HTTP et les transmet à Kea par un socket de contrôle. La commande `lease4-get-all` vient de la bibliothèque `libdhcp_lease_cmds.so`. J'ai donc ajouté ces deux blocs à `kea-dhcp4.conf` :

```json
"control-socket": {
    "socket-type": "unix",
    "socket-name": "/run/kea/kea4-ctrl-socket"
},
"hooks-libraries": [
    { "library": "/usr/lib/x86_64-linux-gnu/kea/hooks/libdhcp_lease_cmds.so" }
],
```

![Socket de contrôle et bibliothèque lease_cmds chargés](captures/17_socket_lease_cmds.png)

Ensuite, j'ai installé l'agent et fait générer son mot de passe (voir la partie 9) :

```bash
apt install -y kea-ctrl-agent
echo "kea-ctrl-agent kea-ctrl-agent/make_a_choice select configured_random_password" | debconf-set-selections
dpkg-reconfigure -f noninteractive kea-ctrl-agent
```

![L'agent est actif et écoute sur 127.0.0.1:8000](captures/18_ctrl_agent.png)

Enfin, j'ai interrogé l'API. Le mot de passe est lu dans son fichier et n'apparaît pas à l'écran :

```bash
curl -s -u kea-api:"$(cat /etc/kea/kea-api-password)" -X POST http://127.0.0.1:8000/ \
     -H "Content-Type: application/json" \
     -d '{"command":"lease4-get-all","service":["dhcp4"]}' | python3 -m json.tool
```

![Réponse de lease4-get-all : les deux baux actifs](captures/19_lease4_get_all.png)

`"result": 0` signifie que la commande a réussi. On retrouve pc1 avec 192.168.10.50 et pc2 avec 192.168.10.100.

## 9. Difficultés rencontrées

| Problème | Solution |
|---|---|
| Juste après l'installation, Kea n'écoutait sur aucune carte (`NO_SOCKETS_OPEN`). | Déclarer `br-tp` dans `interfaces-config`. |
| `kea-ctrl-agent` ne démarrait pas : son fichier de mot de passe n'existait pas, car le paquet a été installé sans questions. | `dpkg-reconfigure` avec le choix `configured_random_password`, qui génère le mot de passe. |
| Après un redémarrage du serveur, Kea démarrait avant MariaDB, ne trouvait pas la base et s'arrêtait. | Ajout du fichier `/etc/systemd/system/kea-dhcp4-server.service.d/apres-mariadb.conf`, avec `After=mariadb.service` et `Wants=mariadb.service`. Après un nouveau redémarrage, tout est reparti. |

## 10. Conclusion

Les cinq points du TP sont réalisés :
- Kea distribue des adresses sur 192.168.10.0/24 ;
- la configuration est validée avec `kea-dhcp4 -t` ;
- le cycle DORA est observé avec tshark ;
- le poste réservé reçoit toujours 192.168.10.50 ;
- les baux sont enregistrés dans MariaDB et lus par l'API REST avec `lease4-get-all`.

## Fichiers fournis

- [`fichiers/kea-dhcp4.conf`](fichiers/kea-dhcp4.conf) : configuration finale de Kea ;
- [`fichiers/kea-ctrl-agent.conf`](fichiers/kea-ctrl-agent.conf) : configuration de l'agent de l'API ;
- [`fichiers/creation_base_kea.sql`](fichiers/creation_base_kea.sql) : création de la base et du compte ;
- [`fichiers/tp-reseau.sh`](fichiers/tp-reseau.sh) : création du réseau interne (pont et deux postes) ;
- [`fichiers/dora.pcap`](fichiers/dora.pcap) : capture de l'échange DORA.

> `KeaTP2026` est le mot de passe d'une base de test, joignable seulement depuis le serveur. Le mot de passe de l'API n'apparaît ni dans ce rapport ni dans les captures.
