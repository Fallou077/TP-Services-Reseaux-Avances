# TP : Configuration et utilisation de VNC et noVNC

**DGI-ESP / UCAD · L3 GLSI · Services Réseaux Avancés · Dr. GUEYE · 2026-2027**

**Étudiant :** Serigne Fallou Niang Diouf (L3GLSIA)
**Binôme :** Fabrice Théophile Diedhiou

**Objectif :** installer un serveur VNC sur une machine Linux, s'y connecter depuis une machine cliente, sécuriser la connexion avec un tunnel SSH, puis donner accès au même bureau depuis un simple navigateur web avec noVNC.

## Sommaire

**Partie A – VNC**
1. [Installation et configuration du serveur VNC](#1-installation-et-configuration-du-serveur-vnc)
2. [Connexion depuis une machine cliente](#2-connexion-depuis-une-machine-cliente)
3. [Sécurisation avec un tunnel SSH](#3-sécurisation-avec-un-tunnel-ssh)

**Partie B – noVNC**

4. [Installation de noVNC et de Websockify](#4-installation-de-novnc-et-de-websockify)
5. [Lancer noVNC et y accéder depuis le navigateur](#5-lancer-novnc-et-y-accéder-depuis-le-navigateur)
6. [Sécuriser noVNC avec un tunnel SSH](#6-sécuriser-novnc-avec-un-tunnel-ssh)
7. [Tests : démarrage automatique après un redémarrage](#7-tests--démarrage-automatique-après-un-redémarrage)
8. [Questions de réflexion](#8-questions-de-réflexion)
9. [Difficultés rencontrées](#9-difficultés-rencontrées)
10. [Conclusion](#10-conclusion)

## Environnement

| Rôle | Machine | Adresse |
|---|---|---|
| Serveur VNC et noVNC | VM Debian 13 sous VirtualBox (accès par pont), **TigerVNC 1.15.0**, bureau **XFCE 4.20**, **noVNC 1.7.0**, **websockify 0.12.0** | 192.168.100.60 |
| Client VNC (Linux) | Ubuntu 26.04 sous WSL2, **TigerVNC Viewer 1.15.0** | sort par le PC 192.168.100.57 |
| Client web | Microsoft Edge sur le PC Windows 11 | 192.168.100.57 |

Le compte utilisé sur le serveur est **`etudiant`**, un compte non administrateur. Les commandes d'installation ont été lancées avec `sudo` depuis le compte administrateur `vboxuser`.

> Le mot de passe VNC du TP n'apparaît ni dans ce rapport ni dans les captures.

---

# Partie A – VNC

## 1. Installation et configuration du serveur VNC

### 1.1 à 1.3 Mise à jour, TigerVNC et XFCE

```bash
sudo apt update && sudo apt upgrade -y
sudo apt install tigervnc-standalone-server tigervnc-tools -y
sudo apt install xfce4 xfce4-goodies dbus-x11 -y
```

- `tigervnc-tools` fournit la commande `vncpasswd`. Sur Debian 13, elle est dans un paquet séparé.
- `dbus-x11` permet à XFCE de démarrer son propre bus de session dans le bureau VNC.

Toutes les commandes administrateur du TP ont été regroupées dans un script, `installation_root.sh`, dont la sortie a été enregistrée dans `installation.log`. Résultat :
- **16 paquets mis à jour** ;
- TigerVNC installé (4 paquets) ;
- XFCE installé (99 paquets) ;
- websockify installé ;
- noVNC cloné dans `/opt/noVNC`.

![Résumé de l'installation](captures/p1-1-installation.png)

### 1.4 et 1.5 Premier démarrage, puis arrêt

Le mot de passe VNC a été défini avec `vncpasswd`, puis le serveur a été démarré sur l'affichage **:1**, qui correspond au **port 5901** (5900 + 1), avant d'être arrêté.

```bash
vncserver :1
vncserver -list
vncserver -kill :1
```

![Premier démarrage et arrêt du serveur](captures/p1-2-vncserver-premier-demarrage.png)

Deux différences avec le sujet, dues à la version 1.15 de TigerVNC :

1. **Dossier de configuration.** Les fichiers ne sont plus dans `~/.vnc`, mais dans **`~/.config/tigervnc`** (`passwd`, `xstartup`, fichier journal). Pour garder les chemins du sujet, j'ai créé un lien `~/.vnc → ~/.config/tigervnc`.
2. **Écoute sur `localhost` par défaut.** Par sécurité, TigerVNC n'accepte par défaut que les connexions venant de la machine elle-même. Pour la connexion directe de la partie 2, j'ai créé `~/.vnc/config.pl` :

```perl
$localhost = "no";       # accepter les connexions du réseau
$geometry  = "1280x800"; # taille du bureau virtuel
1;
```

Le serveur propose alors les sécurités **`VncAuth,TLSVnc`**, comme l'indique sa sortie : « *Use xtigervncviewer -SecurityTypes VncAuth,TLSVnc …* ».

### 1.6 Le fichier `xstartup` du sujet… et son problème

J'ai d'abord écrit le fichier **exactement comme dans le sujet** :

```bash
#!/bin/bash
xrdb $HOME/.Xresources
startxfce4 &
```

Après `chmod +x ~/.vnc/xstartup` et `vncserver :1`, le serveur **s'arrête tout seul** :

![Le xstartup du sujet : la session s'arrête aussitôt](captures/p1-3-xstartup-du-sujet.png)

**Explication :**
- Avec `startxfce4 &`, XFCE est lancé en arrière-plan, et le script `xstartup` se termine **immédiatement**.
- Or TigerVNC 1.15 a l'option **`autokill`** activée par défaut : quand le script de session se termine, il considère que la session est finie et **tue le serveur**. C'est le message « *cleanly exited too early (< 3 seconds)* ».
- Le tutoriel du sujet a été écrit pour une version plus ancienne (Ubuntu 20.04), sans ce comportement.
- On voit aussi l'erreur `xrdb: can't open file '~/.Xresources'` : ce fichier n'existait pas.

### 1.7 Correction et relance

```bash
#!/bin/bash
# Bureau XFCE pour la session VNC
unset SESSION_MANAGER
unset DBUS_SESSION_BUS_ADDRESS
xrdb $HOME/.Xresources
exec startxfce4
```

- `exec startxfce4`, **sans `&`** : le script est remplacé par XFCE et reste en vie tant que le bureau tourne.
- Les deux `unset` évitent que XFCE réutilise le gestionnaire de session ou le bus D-Bus d'une autre session.
- `touch ~/.Xresources` crée le fichier attendu par `xrdb`.

Cette fois, le serveur reste actif et **écoute sur le port 5901 de toutes les interfaces** (`0.0.0.0:5901`) :

![xstartup corrigé, serveur actif sur 5901](captures/p1-4-xstartup-corrige.png)

---

## 2. Connexion depuis une machine cliente

### 2.1 Le client VNC

J'ai utilisé **TigerVNC Viewer**, un des clients cités par le sujet, installé dans Ubuntu (WSL2) avec `sudo apt install tigervnc-viewer`. TigerVNC Viewer existe aussi pour Windows (`vncviewer64.exe`), avec la même fenêtre de connexion.

### 2.2 Connexion au serveur

On saisit l'adresse du serveur suivie du numéro d'affichage, **`192.168.100.60:1`**, ce qui équivaut au port 5901. Le client demande ensuite le mot de passe VNC.

| Adresse du serveur | Mot de passe VNC |
|---|---|
| ![Adresse du serveur](captures/p2-1-tigervnc-adresse.png) | ![Demande du mot de passe](captures/p2-2-tigervnc-mot-de-passe.png) |

Le bandeau rouge **« This connection is not secure »** est important. Avec l'authentification `VncAuth` :
- le mot de passe est protégé par un défi-réponse ;
- en revanche, **l'image de l'écran, le clavier et la souris circulent en clair** sur le réseau.

C'est la raison d'être de la partie 3.

### 2.3 Test de la connexion

Le bureau XFCE du serveur s'affiche :

![Bureau XFCE dans TigerVNC](captures/p2-3-bureau-xfce-vnc.png)

Pour tester l'interaction, j'ai ouvert le terminal **depuis le dock de la session VNC** et tapé `whoami && hostname -I && ls /opt/noVNC`. Les commandes s'exécutent bien sur le serveur : compte `etudiant`, adresse 192.168.100.60.

![Terminal ouvert à travers VNC](captures/p2-4-interaction-terminal.png)

> Contrairement à xrdp (TP RDP), le bureau VNC est une **session virtuelle** (`Xtigervnc`, affichage :1), distincte de l'écran physique de la VM, qui reste sur sa page de connexion.

---

## 3. Sécurisation avec un tunnel SSH

### 3.1 Création du tunnel

Sur le client, la commande du sujet relie le port **5901 local** au port **5901 du serveur**, à travers une connexion SSH chiffrée :

```bash
ssh -L 5901:localhost:5901 etudiant@192.168.100.60
```

![Tunnel SSH ouvert](captures/p3-1-tunnel-ssh-vnc.png)

### 3.2 Connexion à travers le tunnel

Dans le client VNC, on se connecte à **`localhost:1`** (port 5901 local) au lieu de l'adresse du serveur. Le client affiche toujours « *not secure* », comme RealVNC dans le sujet (« *Unencrypted connection* »). C'est normal : **le client ne sait pas** que SSH chiffre le trafic autour de lui.

![Connexion à localhost:1](captures/p3-2-tigervnc-localhost.png)

### 3.3 Vérification que le trafic passe par SSH

**Côté serveur**, dans la session VNC elle-même, deux preuves :
- `ss` montre que la connexion VNC en cours vient de **`[::1]`**, c'est-à-dire du serveur lui-même via `sshd`, et non plus du PC client ;
- le journal de TigerVNC montre les connexions directes de la partie 2 (**192.168.100.57**), puis la connexion par le tunnel (**[::1]**).

![La connexion VNC arrive par le tunnel](captures/p3-3-vnc-via-tunnel.png)

**Côté réseau**, j'ai capturé le trafic avec `tcpdump` sur le client pendant que je tapais une commande dans la session VNC. **Tous les paquets échangés avec le serveur utilisent le port 22 (SSH)**, et aucun le port 5901. Le contenu VNC est donc entièrement chiffré par SSH.

![Analyse du trafic : uniquement du port 22](captures/p3-4-analyse-trafic.png)

---

# Partie B – noVNC

noVNC est un client VNC écrit en HTML5 et JavaScript : il fonctionne **dans un navigateur**, sans rien installer sur le poste client.

## 4. Installation de noVNC et de Websockify

Le serveur VNC (TigerVNC) et le bureau XFCE sont déjà installés et configurés (partie A).

```bash
sudo apt install git -y
cd /opt
sudo git clone https://github.com/novnc/noVNC.git
```

Pour Websockify, le sujet propose `sudo pip3 install websockify`. Sur Debian 13, l'installation de paquets Python système avec `pip` est **bloquée par défaut** : c'est la règle PEP 668 (« *externally-managed-environment* »), qui évite de casser les paquets Python du système. J'ai donc installé **le paquet Debian** :

```bash
sudo apt install websockify -y
```

Ce paquet reçoit les mises à jour de sécurité de Debian, et `novnc_proxy` le détecte automatiquement : « *Using installed websockify at /usr/bin/websockify* ».

Le contenu de `/opt/noVNC` est visible dans la capture 1.1.

## 5. Lancer noVNC et y accéder depuis le navigateur

### 5.1 Lancer Websockify

```bash
cd /opt/noVNC
./utils/novnc_proxy --vnc localhost:5901
```

![novnc_proxy en écoute sur 6080](captures/n3-1-novnc-proxy.png)

`novnc_proxy` lance websockify, qui joue deux rôles :
- **serveur web** : il sert les fichiers de noVNC (`/opt/noVNC`) sur le **port 6080** ;
- **proxy** : il traduit les connexions **WebSocket** du navigateur en connexion **TCP** vers le serveur VNC `localhost:5901`.

La ligne « *No SSL/TLS support (no cert file)* » indique que tout circule **en HTTP, sans chiffrement**, faute de certificat (`self.pem`).

### 5.2 Accès depuis le navigateur

On ouvre **`http://192.168.100.60:6080/vnc.html`**, on clique sur **Connecter**, puis on saisit le mot de passe VNC.

| Page noVNC | Mot de passe |
|---|---|
| ![Page de connexion noVNC](captures/n3-2-novnc-page-connexion.png) | ![Mot de passe dans noVNC](captures/n3-3-novnc-mot-de-passe.png) |

La version 1.7.0 de noVNC affiche un avertissement rouge : « *Lancer sans HTTPS n'est pas recommandé* ». Le navigateur affiche aussi « *Non sécurisé* ».

Le bureau XFCE s'affiche **dans l'onglet du navigateur**. Le terminal ouvert à l'intérieur exécute `cd /opt/noVNC && ls` sur le serveur, comme dans le sujet :

![Bureau distant dans le navigateur](captures/n3-4-novnc-bureau.png)

## 6. Sécuriser noVNC avec un tunnel SSH

Sur le client, avec la commande du sujet :

```bash
ssh -L 6080:localhost:6080 etudiant@192.168.100.60
```

L'authentification s'est faite par **clé SSH**, configurée dans le TP SSH : aucun mot de passe n'a été demandé.

![Tunnel SSH pour noVNC](captures/n5-1-tunnel-ssh-novnc.png)

Puis on ouvre **`http://localhost:6080/vnc.html`**. L'avertissement « *sans HTTPS* » a disparu : les navigateurs considèrent `localhost` comme un contexte sûr. Ici, c'est justifié, puisque le trafic quitte le PC à l'intérieur du tunnel SSH.

![noVNC sur localhost:6080](captures/n5-2-novnc-localhost.png)

Après connexion, le bureau du serveur est accessible à travers le tunnel :

![Bureau distant via le tunnel SSH](captures/n5-3-novnc-via-tunnel.png)

## 7. Tests : démarrage automatique après un redémarrage

**Étape 6.1 du sujet :** la connexion noVNC et les fonctionnalités ont été testées ci-dessus (terminal, commandes, bureau).

**Étape 6.2 du sujet :** lancés à la main, `vncserver` et `novnc_proxy` **ne redémarrent pas** avec la machine. Je les ai transformés en **services systemd de l'utilisateur `etudiant`**.

`~/.config/systemd/user/vncserver.service` :

```ini
[Unit]
Description=Serveur TigerVNC :1 (bureau XFCE) - TP VNC

[Service]
Type=forking
ExecStartPre=-/usr/bin/vncserver -kill :1
ExecStart=/usr/bin/vncserver :1
ExecStop=/usr/bin/vncserver -kill :1
Restart=on-failure
RestartSec=5

[Install]
WantedBy=default.target
```

`~/.config/systemd/user/novnc.service` :

```ini
[Unit]
Description=noVNC (websockify) : port 6080 vers le VNC :1 - TP VNC
After=vncserver.service
Wants=vncserver.service

[Service]
ExecStart=/opt/noVNC/utils/novnc_proxy --vnc localhost:5901 --listen 6080
Restart=on-failure
RestartSec=3

[Install]
WantedBy=default.target
```

```bash
systemctl --user daemon-reload
systemctl --user enable --now vncserver.service novnc.service
sudo loginctl enable-linger etudiant
```

La dernière commande est essentielle. Sans le ***linger***, les services d'un utilisateur ne démarrent que lorsqu'il ouvre une session. Avec le *linger*, systemd les démarre **dès le boot**.

**Vérification :**
1. J'ai redémarré la VM avec le bouton d'alimentation ACPI.
2. **Sans ouvrir aucune session**, j'ai testé les ports depuis Windows. Le port 5901 s'est ouvert 70 s après le démarrage, et le port 6080 au bout de 78 s. La page `http://192.168.100.60:6080/vnc.html` répondait **HTTP 200**.
3. Ce n'est qu'ensuite que je me suis connecté pour faire la capture ci-dessous. Les deux services sont `enabled` et `active (running)` depuis 13:00:47, avant ma connexion.

![Services actifs après redémarrage](captures/n6-1-services-apres-redemarrage.png)

---

## 8. Questions de réflexion

### Quelle est l'utilité de Websockify dans l'architecture de noVNC ?

Un navigateur **ne peut pas ouvrir une connexion TCP brute** : le JavaScript d'une page web ne parle que HTTP et **WebSocket**. Or un serveur VNC parle le protocole **RFB** directement sur TCP (port 5901). Websockify est la **passerelle** entre les deux :

```
Navigateur (noVNC, JavaScript) ──WebSocket──► websockify :6080 ──TCP (RFB)──► serveur VNC :5901
```

Websockify :
- accepte les connexions WebSocket du navigateur ;
- retire l'« emballage » WebSocket et transmet les données au serveur VNC, puis fait l'inverse au retour ;
- **sert aussi les pages de noVNC** : il fait office de petit serveur web ;
- peut chiffrer la connexion en **HTTPS / WSS** si on lui donne un certificat (`--cert`).

Sans websockify, ou sans un serveur VNC qui parle lui-même WebSocket, noVNC ne peut pas joindre le serveur.

### Quelles sont les différences entre noVNC et les autres clients VNC standards ?

| | noVNC | Clients natifs (TigerVNC Viewer, RealVNC Viewer, Remmina) |
|---|---|---|
| Installation | Aucune : un navigateur suffit | Logiciel à installer sur chaque poste |
| Transport | WebSocket, via websockify (port 6080) | TCP direct vers le serveur (port 5900 + n) |
| Côté serveur | Il faut en plus websockify et un serveur web | Rien de plus que le serveur VNC |
| Sécurité | HTTPS/WSS si certificat ; sinon HTTP en clair | Types de sécurité VNC : VncAuth, TLSVnc, X509… |
| Performances | Décodage en JavaScript, un peu moins fluide | Code natif, plus rapide, plus d'encodages |
| Intégration | Facile à intégrer dans une page web ou un portail | Application séparée |

### Avantages et inconvénients de noVNC par rapport à une application VNC native

**Avantages :**
- **Rien à installer** sur le client : pratique sur un poste qu'on ne gère pas, une tablette ou un Chromebook ;
- **multiplateforme** : tout navigateur moderne convient ;
- **un seul port web** (HTTP/HTTPS) : il passe plus facilement les pare-feu et les proxys d'entreprise ;
- **s'intègre dans des interfaces web** : c'est la console des machines virtuelles de Proxmox ou d'OpenStack, par exemple ;
- peut être **protégé comme un site web** (HTTPS, reverse proxy, authentification).

**Inconvénients :**
- un **composant de plus** à installer, sécuriser et maintenir (websockify et le serveur web) ;
- **sans certificat, tout circule en HTTP** : il faut HTTPS ou un tunnel SSH, comme dans ce TP ;
- **performances** un peu inférieures, et fonctions plus limitées (presse-papiers, transfert de fichiers, encodages) ;
- le **navigateur capture certains raccourcis**, comme Ctrl+W ou Ctrl+T, qui n'arrivent pas au bureau distant ;
- la **surface d'attaque** est plus grande, puisque le service est exposé comme un site web.

---

## 9. Difficultés rencontrées

| Problème | Cause | Solution |
|---|---|---|
| Fichiers de configuration absents de `~/.vnc` | TigerVNC 1.15 utilise `~/.config/tigervnc` | Lien `~/.vnc → ~/.config/tigervnc` |
| Connexion refusée depuis le réseau | TigerVNC n'écoute que sur `localhost` par défaut | `$localhost = "no"` dans `config.pl` |
| La session s'arrête aussitôt (« *exited too early* ») | `startxfce4 &` termine `xstartup`, et `autokill` arrête le serveur | `exec startxfce4`, sans `&` |
| `xrdb: can't open file .Xresources` | Fichier absent | `touch ~/.Xresources` |
| `sudo pip3 install websockify` non utilisable | Règle PEP 668 de Debian 13 | Paquet Debian `websockify` |
| « Authentication failed » au premier essai | Le fichier `passwd` avait été créé avec une mauvaise valeur, à cause d'un problème de guillemets dans ma commande | Mot de passe recréé avec `vncpasswd -f`, puis vérifié |
| Les caractères `\|` et `~` ne passaient pas dans la session VNC | Clavier AZERTY : ces caractères demandent AltGr | Commandes placées dans un petit script, lancé sans ces caractères |

---

## 10. Conclusion

Ce TP m'a permis de mettre en place une prise de contrôle à distance sous Linux de trois façons :
- **un client VNC natif**, directement sur le port 5901 ;
- le même client **à travers un tunnel SSH** ;
- un **simple navigateur**, grâce à noVNC et websockify, lui aussi protégé par un tunnel SSH.

**Ce que j'ai retenu :**

- **VNC seul ne chiffre pas** l'écran ni le clavier avec `VncAuth`. Le client l'affiche d'ailleurs en rouge. Le **tunnel SSH** corrige ce défaut, et la capture `tcpdump` le prouve : seul le port 22 circule sur le réseau.
- **noVNC** rend le bureau distant accessible sans installation. Il repose sur **websockify**, qui traduit WebSocket en TCP, et doit lui aussi être protégé, par HTTPS ou par un tunnel SSH.
- Les tutoriels vieillissent. Sur Debian 13 et TigerVNC 1.15, plusieurs commandes du sujet ont dû être adaptées : `~/.config/tigervnc`, `localhost`, `autokill`, PEP 668. Lire les messages d'erreur et les journaux a été indispensable.
- Pour un service fiable, il faut le faire **démarrer automatiquement** : services systemd et *linger*, vérifiés par un vrai redémarrage.

**Pour un usage réel, il faudrait encore :**
- remettre `localhost = yes` et lancer noVNC avec `--listen localhost:6080`, pour n'autoriser l'accès **que par le tunnel SSH** ;
- ou ajouter un certificat pour servir noVNC en **HTTPS** ;
- choisir un mot de passe fort, en sachant que VNC ne garde que les 8 premiers caractères.
