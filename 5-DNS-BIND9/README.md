# TP : Service DNS avec BIND9 (serveurs primaire et secondaire, DHCP Kea, sécurisation)

**DGI-ESP / UCAD · L3 GLSI · Services Réseaux Avancés · Dr. GUEYE · 2026-2027**

**Étudiant :** Serigne Falou Niang Diouf (L3GLSIA)
**Binôme :** Fabrice Théophile Diedhiou

**Objectif :** mettre en place un service DNS avec BIND9 : un cache récursif, un serveur primaire (ns1) et un serveur secondaire (ns2) qui font autorité sur la zone `tp.lab` et sa zone inverse, un serveur DHCP Kea qui distribue les adresses et les DNS, puis sécuriser le transfert de zone (clé TSIG), masquer la version de BIND et filtrer le port 53.

## Sommaire

1. [Environnement](#1-environnement)
2. [Cache récursif (ns1)](#2-cache-récursif-ns1)
3. [Zone directe tp.lab](#3-zone-directe-tplab)
4. [Zone inverse](#4-zone-inverse)
5. [DHCP avec Kea](#5-dhcp-avec-kea)
6. [Serveur secondaire (ns2)](#6-serveur-secondaire-ns2)
7. [Sécurisation](#7-sécurisation)
8. [Difficultés rencontrées](#8-difficultés-rencontrées)
9. [Conclusion](#9-conclusion)

## 1. Environnement

| Rôle | Machine | Adresse |
|---|---|---|
| DNS primaire et cache récursif | ns1 | 192.168.10.10 |
| DNS secondaire | ns2 | 192.168.10.11 |
| Serveur DHCP (Kea) | dhcp | 192.168.10.5 |
| Serveur SSH (cibles `ssh` et `novnc`) | srv-web | 192.168.10.20 |
| Client de test | client1 | DHCP, réservation 192.168.10.100 |

- Toutes les machines sont des VM **Debian 13** sous VirtualBox, clonées depuis une VM de départ. Utilisateur : `vboxuser`.
- Chaque VM a deux cartes : une en **NAT** (`enp0s3`, accès à Internet pour `apt`) et une sur le **réseau interne `labtp`** (`enp0s8`, réseau du TP). client1 n'a que la carte du réseau interne.
- Domaine : `tp.lab`. Réseau : `192.168.10.0/24`. Zone inverse : `10.168.192.in-addr.arpa`.

![Debian 13 (trixie)](captures/01_debian13.png)

L'adresse fixe de chaque VM est posée avec NetworkManager (exemple pour ns2) :

```bash
sudo hostnamectl set-hostname ns2
sudo nmcli con modify labtp ipv4.addresses 192.168.10.11/24
sudo nmcli con up labtp
```

![ns1 : 192.168.10.10/24 sur enp0s8](captures/02_ip_ns1.png)

ns1 a servi de modèle : un snapshot a été pris, puis les autres VM ont été clonées avec `VBoxManage clonevm`, et la carte du réseau interne a été ajoutée avec `modifyvm --nic2 intnet --intnet2 "labtp"`.

![Snapshot de ns1 et clonage de la VM dhcp](captures/03_snapshot_clonage_dhcp.png)

![Clonage de ns2 et srv-web](captures/04_clonage_ns2_srv-web.png)

![ns2 : 192.168.10.11/24](captures/05_ip_ns2.png)

![srv-web : 192.168.10.20/24](captures/06_ip_srv-web.png)

## 2. Cache récursif (ns1)

```bash
sudo apt install bind9 bind9utils dnsutils
sudo nano /etc/bind/named.conf.options
```

![named.conf.options de ns1](captures/07_options_ns1.png)

- `listen-on` : ns1 écoute sur son adresse du réseau interne et sur localhost ;
- `allow-query` et `allow-recursion` : seuls le réseau `192.168.10.0/24` et la machine elle-même peuvent interroger le serveur et utiliser son cache ;
- `forwarders` : les noms extérieurs sont envoyés à 8.8.8.8 et 1.1.1.1 ;
- `dnssec-validation auto` : validation DNSSEC.

Vérification de la configuration, redémarrage et état du service :

```bash
sudo named-checkconf
sudo systemctl restart bind9
sudo systemctl status bind9
```

![named-checkconf sans erreur, service named actif](captures/08_named_actif.png)

Les messages `network unreachable` sont des essais en IPv6, que les VM n'ont pas : ils sont sans gravité.

Résolution d'un nom extérieur par ns1 :

```bash
dig @192.168.10.10 www.debian.org
```

![dig sur un nom extérieur : SERVER 192.168.10.10](captures/09_dig_nom_exterieur.png)

La réponse vient bien de ns1. Elle arrive en `0 msec` avec un TTL déjà entamé (152) : le nom était déjà dans le cache de ns1.

## 3. Zone directe tp.lab

La zone est déclarée dans `/etc/bind/named.conf.local`, puis ses enregistrements sont écrits dans `/etc/bind/zones/db.tp.lab` (voir [`fichiers/ns1/`](fichiers/ns1/)) :

```text
@       IN      NS      ns1.tp.lab.
@       IN      NS      ns2.tp.lab.
ns1     IN      A       192.168.10.10
ns2     IN      A       192.168.10.11
dhcp    IN      A       192.168.10.5
srv-web IN      A       192.168.10.20
client1 IN      A       192.168.10.100
ssh     IN      CNAME   srv-web
novnc   IN      CNAME   srv-web
@       IN      MX  10  srv-web.tp.lab.
@       IN      TXT     "v=spf1 mx -all"
```

- un nom complet finit par un **point** (`ns1.tp.lab.`), sinon BIND ajoute la zone derrière ;
- un CNAME pointe vers un nom qui a un enregistrement A ;
- le serial (`2026121501`) est augmenté à chaque modification de la zone.

Validation, rechargement et tests :

```bash
sudo named-checkzone tp.lab /etc/bind/zones/db.tp.lab
sudo systemctl reload bind9
dig @192.168.10.10 tp.lab SOA     # puis NS, A, CNAME, MX, TXT
```

![named-checkzone : OK, puis les dig](captures/10_checkzone_dig.png)

![Réponse TXT avec le drapeau aa : ns1 fait autorité](captures/11_dig_txt.png)

Le drapeau `aa` (*authoritative answer*) dans `flags: qr aa rd ra` prouve que la réponse vient du serveur qui détient la zone.

## 4. Zone inverse

```text
zone "10.168.192.in-addr.arpa" {
    type master;
    file "/etc/bind/zones/db.192.168.10";
};
```

![Fichier de la zone inverse](captures/12_zone_inverse.png)

Dans un PTR, on n'écrit que le **dernier octet** de l'adresse : `10 IN PTR ns1.tp.lab.` donne `192.168.10.10 → ns1.tp.lab`. La zone passe `named-checkzone 10.168.192.in-addr.arpa /etc/bind/zones/db.192.168.10` (OK). `dig @192.168.10.10 -x 192.168.10.10` (et `.20`, `.5`) renvoie les noms attendus avec le drapeau `aa`.

## 5. DHCP avec Kea

Sur la VM `dhcp` (192.168.10.5), Kea écoute sur `enp0s8`, la carte du réseau interne :

```bash
sudo apt install kea-dhcp4-server
sudo nano /etc/kea/kea-dhcp4.conf
```

![dhcp : 192.168.10.5 sur enp0s8 et installation de Kea](captures/13_dhcp_ip_installation_kea.png)

Configuration (fichier complet : [`fichiers/dhcp/kea-dhcp4.conf`](fichiers/dhcp/kea-dhcp4.conf)) :

- `interfaces` : Kea écoute sur `enp0s8` ;
- `pools` : adresses de 192.168.10.101 à 192.168.10.150 ;
- `option-data` : les DNS envoyés sont ns1 et ns2 (`192.168.10.10, 192.168.10.11`), avec le domaine et le domaine de recherche `tp.lab` ;
- `reservations` : la MAC de client1 reçoit toujours 192.168.10.100, une adresse hors du pool.

```bash
sudo systemctl restart kea-dhcp4-server
sudo systemctl status kea-dhcp4-server --no-pager
```

Sur client1, la carte passe en DHCP. Elle reçoit l'adresse réservée, les deux DNS et le domaine de recherche :

![client1 : 192.168.10.100 en DHCP, DNS 192.168.10.10 et .11, domaine tp.lab](captures/14_client1_bail_dhcp.png)

client1 interroge ensuite ns1 sans qu'on lui indique le serveur :

![client1 : résolution directe et inverse par ns1](captures/15_client1_dig.png)

## 6. Serveur secondaire (ns2)

Sur **ns1**, le transfert est annoncé et autorisé vers ns2 (dans `options`) :

```text
notify yes;
allow-transfer { 192.168.10.11; };     // remplacé ensuite par la clé TSIG (partie 7.1)
also-notify { 192.168.10.11; };
```

Sur **ns2**, les deux zones sont déclarées en `secondary`. Les fichiers copiés sont rangés dans `/var/cache/bind` (BIND n'écrit pas dans `/etc/bind`) :

```text
zone "tp.lab" {
    type secondary;
    primaries { 192.168.10.10; };
    file "/var/cache/bind/db.tp.lab";
};
```

(même déclaration pour `10.168.192.in-addr.arpa`, fichier `db.192.168.10`).

**Test de propagation.** Sur ns1, un enregistrement `test` est ajouté et le serial passe de `2026121501` à `2026121502`, puis `rndc reload` :

![ns1 : enregistrement test ajouté, serial 2026121502](captures/16_serial_ns1.png)

Sur ns2, le journal montre le transfert des deux zones (`Transfer status: success`) et `dig @192.168.10.11 test.tp.lab` renvoie `192.168.10.99` :

![ns2 : transfert de zone et réponse pour test.tp.lab](captures/17_transfert_ns2.png)

## 7. Sécurisation

### 7.1 Clé TSIG pour le transfert de zone

La clé TSIG (hmac-sha256) est partagée entre ns1 et ns2 dans `/etc/bind/transfer-key.conf` (droits `root:bind`, `640`). Elle est incluse dans `named.conf.local` de chaque serveur, et chacun déclare un bloc `server` qui indique de signer les messages vers l'autre :

```text
include "/etc/bind/transfer-key.conf";
server 192.168.10.11 { keys { transfer-key; }; };    # sur ns1
server 192.168.10.10 { keys { transfer-key; }; };    # sur ns2
```

Sur ns1, `allow-transfer` devient `{ key transfer-key; };` : seul celui qui signe avec la clé peut copier les zones.

![Clé TSIG sur ns2 (secret masqué)](captures/18_cle_tsig_ns2.png)

La clé du TP a été fabriquée à partir d'une phrase fixe pour obtenir le même secret sur les deux VM sans copier-coller entre machines. En production, on la génère avec `tsig-keygen`, qui produit un secret aléatoire. Le secret n'est pas publié : [`fichiers/transfer-key.conf.exemple`](fichiers/transfer-key.conf.exemple) donne seulement le modèle.

Transfert complet de la zone avec la clé :

```bash
dig @192.168.10.10 tp.lab AXFR -y hmac-sha256:transfer-key:<secret>
```

![AXFR accepté avec la clé : la zone est renvoyée et signée (TSIG)](captures/19_axfr_signe_tsig.png)

La réponse se termine par l'enregistrement `TSIG` et `NOERROR`. Côté ns2, le journal confirme que la notification de ns1 est authentifiée par la clé :

![Journal de ns2 : received notify ... TSIG 'transfer-key'](captures/20_journal_tsig.png)

### 7.2 Masquer la version de BIND

Sans protection, `dig @192.168.10.10 version.bind chaos txt` révèle la version exacte du serveur. La directive suivante est ajoutée dans `options` de ns1 et de ns2 :

```text
version "Not disclosed";
```

![ns1 : directive ajoutée, named-checkconf OK](captures/21_version_ns1.png)

![ns2 : même modification](captures/22_version_ns2.png)

### 7.3 Pare-feu UFW

UFW est installé sur ns2. SSH est autorisé **avant** l'activation, puis le port 53 n'est ouvert qu'au réseau local, en UDP (requêtes) et en TCP (transferts de zone) :

```bash
sudo apt install ufw
sudo ufw allow 22/tcp
sudo ufw allow from 192.168.10.0/24 to any port 53 proto udp
sudo ufw allow from 192.168.10.0/24 to any port 53 proto tcp
sudo ufw enable
sudo ufw status verbose
```

![ns2 : installation d'UFW et règles du port 53](captures/23_ufw_ns2.png)

## 8. Difficultés rencontrées

| Problème | Solution |
|---|---|
| `sudo` refusé pour l'utilisateur `etudiant`. | Utiliser `vboxuser`, qui a les droits sudo. |
| `VBoxManage clonevm` échouait avec `VBOX_E_INVALID_OBJECT_STATE` : ns1 était allumée. | Éteindre la VM source avant de la cloner. |
| Les clones gardent l'IP et le nom de ns1. | Allumer les clones un par un et changer le nom et l'adresse (`hostnamectl`, `nmcli`) pour éviter un conflit d'adresse. |
| `VBoxManage startvm` donnait une erreur générique (mémoire insuffisante avec cinq VM). | Mettre des VM en veille (`controlvm savestate`) et lancer ns1 sans fenêtre (`--type headless`). |
| Kea refusait la configuration : `unexpected keyword "ip-adress"`, puis `unexpected floating point` (faute de frappe et guillemets). | Réécrire le fichier en entier avec `tee` plutôt que de le retoucher dans nano. |
| `client1`, cloné depuis `dhcp`, avait Kea d'installé et échouait (`interface enp0s8 doesn't exist`). | `systemctl disable --now kea-dhcp4-server` sur client1 : ce n'est pas un serveur DHCP. |
| ns1 répondait `connection refused` : le bloc de configuration de ns2 (zones en `secondary`) avait été collé sur ns1. | Réécrire les fichiers de ns1 en `master` et recréer les fichiers de zone. |
| Des commandes `sudo` collées dans nano ont cassé `named.conf.options` (`unknown option 'sudo'`). | Réécrire le fichier en entier avec `tee`, puis `named-checkconf`. |
| `transfer-key.conf` contenait encore le texte d'exemple (`unknown option 'COLLE_ICI'`) et named ne démarrait plus. | Recréer la clé avec la même commande sur ns1 et ns2, puis redémarrer named. |

## 9. Conclusion

Points réalisés :
- ns1 sert de cache récursif au réseau local, avec des redirecteurs ;
- ns1 fait autorité sur `tp.lab` et sa zone inverse (drapeau `aa`) ;
- Kea distribue les adresses, les DNS et le domaine, et réserve 192.168.10.100 à client1 ;
- ns2 récupère les zones de ns1 et suit leurs modifications (serial) ;
- le transfert est signé par une clé TSIG, la version de BIND est masquée et UFW limite le port 53 au réseau local.

Non réalisé dans ce rapport : la connexion par nom à srv-web (`ssh.tp.lab`, `novnc.tp.lab`), l'arrêt de ns1 pour vérifier que ns2 répond seul, et l'analyse des journaux avec `rndc querylog`. Les enregistrements `ssh` et `novnc` existent dans la zone et se résolvent, mais aucun test de connexion n'est montré.

## Fichiers fournis

- [`fichiers/ns1/named.conf.options`](fichiers/ns1/named.conf.options) et [`named.conf.local`](fichiers/ns1/named.conf.local) : configuration du primaire ;
- [`fichiers/ns1/db.tp.lab`](fichiers/ns1/db.tp.lab) et [`db.192.168.10`](fichiers/ns1/db.192.168.10) : zone directe et zone inverse ;
- [`fichiers/ns2/named.conf.options`](fichiers/ns2/named.conf.options) et [`named.conf.local`](fichiers/ns2/named.conf.local) : configuration du secondaire ;
- [`fichiers/dhcp/kea-dhcp4.conf`](fichiers/dhcp/kea-dhcp4.conf) : configuration de Kea ;
- [`fichiers/transfer-key.conf.exemple`](fichiers/transfer-key.conf.exemple) : modèle du fichier de clé TSIG, sans le secret.

> Le secret TSIG n'apparaît ni dans ce rapport ni dans les fichiers fournis, et il est masqué sur les captures.
