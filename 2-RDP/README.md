# TP : Configuration et utilisation de Remote Desktop Protocol (RDP)

**DGI-ESP / UCAD · L3 GLSI · Services Réseaux Avancés · Dr. GUEYE · 2026-2027**

**Étudiant :** Serigne Fallou Niang Diouf (L3GLSIA)
**Binôme :** Fabrice Théophile Diedhiou

**Objectif :** configurer et utiliser RDP pour accéder à une machine à distance, depuis un client Windows puis depuis un client Linux, et activer le serveur RDP intégré à VirtualBox.

## Sommaire

1. [Activer le Bureau à distance sur le serveur](#1-activer-le-bureau-à-distance-sur-le-serveur)
2. [Connexion depuis un client Windows](#2-connexion-depuis-un-client-windows)
3. [Connexion depuis un client Linux (Remmina)](#3-connexion-depuis-un-client-linux-remmina)
4. [Serveur RDP de VirtualBox](#4-serveur-rdp-de-virtualbox)
5. [Sécurité : RDP dans un tunnel SSH](#5-sécurité--rdp-dans-un-tunnel-ssh)
6. [Difficultés rencontrées](#6-difficultés-rencontrées)
7. [Conclusion](#7-conclusion)

## Environnement

| Rôle | Machine | Adresse |
|---|---|---|
| Serveur RDP (parties 1 à 3) | VM Debian 13 (bureau GNOME) sous VirtualBox, carte réseau en accès par pont, serveur **xrdp 0.10.1** | 192.168.100.60 |
| Client Windows | PC hôte, Windows 11 Famille, client « Connexion Bureau à distance » (`mstsc`) | 192.168.100.57 |
| Client Linux | Ubuntu 26.04 sous WSL2 sur le même PC, **Remmina 1.4.43** | réseau NAT de WSL |
| Serveur RDP VirtualBox (partie 4) | VirtualBox 7.2.22 avec l'Extension Pack, sur le PC hôte | 192.168.100.57, port 3389 |

Toutes les machines sont sur le même réseau Wi-Fi (192.168.100.0/24).

> **Adaptation du sujet.** Le sujet prévoit un serveur Windows Pro, Entreprise ou Éducation. Mon PC est en **Windows 11 Famille**, qui ne peut pas être serveur RDP (voir 1.1). J'ai donc utilisé la VM Debian comme serveur, avec **xrdp**, un serveur RDP libre qui parle le **même protocole, sur le même port TCP 3389**. Les clients (`mstsc` et Remmina) et les étapes de connexion sont ceux du sujet.

---

## 1. Activer le Bureau à distance sur le serveur

### 1.1 Vérification de la version de Windows

La commande `winver` affiche l'édition du système : **Windows 11 Famille**, version 26H2.

![Édition de Windows : Windows 11 Famille](captures/p1-1-winver.png)

Dans **Paramètres > Système > Bureau à distance**, Windows confirme : *« Votre édition Famille de Windows 11 ne prend pas en charge le Bureau à distance »*. Il n'y a pas d'interrupteur pour l'activer.

![Page Bureau à distance sous Windows Famille](captures/p1-2-bureau-a-distance.png)

C'est exactement la limite annoncée par le sujet : l'édition Famille contient le **client** RDP (`mstsc`), mais pas le **serveur**. Mon PC sert donc de client, et le serveur est la VM Debian.

### 1.2 Installation du serveur xrdp sur la VM Debian

Dans un terminal de la VM, avec le compte administrateur `vboxuser` :

```bash
sudo systemctl stop packagekit     # libère le verrou d'apt (voir partie 6)
sudo apt update
sudo apt install -y xrdp
sudo adduser xrdp ssl-cert
sudo systemctl enable --now xrdp
```

- `xrdp` est le serveur RDP. Il installe aussi `xorgxrdp`, qui crée une session graphique Xorg pour chaque connexion.
- `adduser xrdp ssl-cert` donne au service le droit de lire la clé privée du certificat TLS (`/etc/ssl/private`), utilisée pour chiffrer la connexion.
- `systemctl enable --now` démarre le service tout de suite et à chaque démarrage, comme l'interrupteur « Activer le Bureau à distance » de Windows.

Vérification : le service est **actif** et écoute sur le port **3389** de la VM, qui a bien l'adresse 192.168.100.60.

![xrdp actif et à l'écoute sur le port 3389](captures/p1-3-xrdp-actif.png)

### 1.3 Accès des utilisateurs

Sous Windows, seuls les administrateurs peuvent se connecter par défaut, et on ajoute les autres comptes dans « Utilisateurs du Bureau à distance ». Avec xrdp, l'authentification passe par les comptes Linux du serveur (PAM) : tout compte local qui a un mot de passe peut ouvrir une session.

J'ai utilisé le compte **`etudiant`**, un compte **non administrateur** créé pendant le TP SSH. Pour restreindre l'accès comme sous Windows, on peut, dans `/etc/xrdp/sesman.ini` (section `[Security]`) :

- interdire root avec `AllowRootLogin=false` (la valeur par défaut est `true`) ;
- n'autoriser que les membres d'un groupe avec `AlwaysGroupCheck=true` et `TerminalServerUsers=tsusers`, puis `sudo adduser etudiant tsusers`.

*(Ces deux réglages sont des pistes : je ne les ai pas appliqués pendant le TP.)*

### 1.4 Pare-feu

- **Côté serveur :** Debian 13 n'active pas de pare-feu par défaut, donc le port 3389 de la VM est joignable directement, comme le prouvent les connexions des parties 2 et 3. Sur un serveur protégé par `ufw`, il faudrait ouvrir le port au seul réseau local : `sudo ufw allow from 192.168.100.0/24 to any port 3389 proto tcp`.
- **Côté Windows :** les règles « Bureau à distance (TCP-In) / (UDP-In) » du sujet n'existent pas sur une édition Famille, puisqu'elle n'a pas de serveur RDP.

---

## 2. Connexion depuis un client Windows

### 2.1 Ouvrir l'outil de connexion

On lance **Connexion Bureau à distance** avec la commande `mstsc` (touche Windows + R), et on saisit l'adresse du serveur dans le champ **Ordinateur** : `192.168.100.60`.

![Fenêtre mstsc avec l'adresse du serveur](captures/p2-1-mstsc-general.png)

### 2.2 Les options de connexion

Le bouton **Afficher les options** ouvre plusieurs onglets.

| Onglet | Rôle |
|---|---|
| **Général** | Ordinateur, nom d'utilisateur, et enregistrement des paramètres dans un fichier `.rdp`. |
| **Affichage** | Taille de la fenêtre distante (jusqu'au plein écran) et profondeur des couleurs. |
| **Ressources locales** | Son, combinaisons de touches Windows, et partage du presse-papiers, des imprimantes ou des lecteurs. C'est ce qui permet de transférer des fichiers. |
| **Expérience** | Qualité selon la bande passante : fond d'écran, lissage des polices, animations… Sur une connexion lente, on désactive ces effets. |

| Général | Affichage |
|---|---|
| ![Onglet Général](captures/p2-2-mstsc-options-general.png) | ![Onglet Affichage](captures/p2-2-mstsc-options-affichage.png) |

| Ressources locales | Expérience |
|---|---|
| ![Onglet Ressources locales](captures/p2-2-mstsc-options-ressources-locales.png) | ![Onglet Expérience](captures/p2-2-mstsc-options-experience.png) |

### 2.3 Saisie des informations de connexion

Après **Connexion**, l'écran de connexion de xrdp s'affiche : on choisit la session **Xorg** et on saisit le compte `etudiant` et son mot de passe. Le mot de passe est vérifié par Debian, pas par Windows.

![Écran de connexion xrdp dans mstsc](captures/p2-3-ecran-login-xrdp.png)

### 2.4 Prise de contrôle à distance

Le bureau GNOME de la VM s'affiche dans la fenêtre de Windows.

![Bureau GNOME de la VM dans le client Windows](captures/p2-4-bureau-distant-mstsc.png)

Pour tester l'interaction, j'ai ouvert un terminal **dans la session distante**, avec le clavier et la souris de Windows, et tapé `whoami && hostname -I`. Le résultat, `etudiant` et `192.168.100.60`, montre que les commandes s'exécutent bien sur la VM.

![Terminal ouvert dans la session distante](captures/p2-5-interaction-terminal.png)

> **Différence avec Windows.** Le sujet (page 6) montre le message « *Un autre utilisateur est actuellement connecté…* » : sous Windows client, une connexion RDP **prend la place** de la session ouverte devant l'écran. xrdp, au contraire, crée une **nouvelle session graphique séparée** (l'affichage `:10`). L'écran physique de la VM reste sur sa page de connexion pendant ce temps.

---

## 3. Connexion depuis un client Linux (Remmina)

### 3.1 Installation de Remmina

Sur Ubuntu 26.04 (WSL2), avec la commande du sujet :

```bash
sudo apt update
sudo apt install remmina remmina-plugin-rdp
```

![Remmina et son plugin RDP installés](captures/p3-1-remmina-installe.png)

> WSL2 affiche les applications graphiques Linux sous Windows grâce à WSLg… qui utilise lui-même RDP, à travers le processus Windows `msrdc`.

### 3.2 Configuration de la connexion

Dans Remmina, on crée un nouveau profil de connexion :
- **Protocole :** *RDP – Remote Desktop Protocol* ;
- **Serveur :** `192.168.100.60` ;
- **Nom d'utilisateur :** `etudiant`.

Puis on clique sur **Save and Connect** (« Enregistrer et se connecter »).

![Profil de connexion Remmina](captures/p3-2-remmina-profil.png)

### 3.3 Identifiants et certificat

Remmina demande le mot de passe du compte, puis affiche le **certificat du serveur**.

| Identifiants | Certificat du serveur |
|---|---|
| ![Saisie des identifiants](captures/p3-3-remmina-identifiants.png) | ![Certificat présenté par xrdp](captures/p3-4-remmina-certificat.png) |

Dans le certificat, le **sujet** et l'**émetteur** sont identiques (`CN = Debian.myguest.virtualbox.org`) : c'est un **certificat auto-signé**. Il s'agit du certificat « snakeoil » créé automatiquement par Debian (paquet `ssl-cert`), vers lequel pointe `/etc/xrdp/cert.pem`. Aucune autorité de confiance ne le garantit, donc Remmina demande de l'accepter. En entreprise, on compare l'**empreinte** (*fingerprint*) avec celle du serveur avant de répondre « Yes ».

### 3.4 Test de la connexion

La session ouverte en partie 2 était toujours active, mais verrouillée par GNOME. Remmina s'y est **reconnecté** : xrdp rattache l'utilisateur à sa session existante au lieu d'en créer une nouvelle. Après déverrouillage, on retrouve le même terminal, et `whoami && hostname -I` donne le même résultat.

| Session retrouvée (verrouillée) | Terminal dans la session |
|---|---|
| ![Déverrouillage de la session](captures/p3-5-remmina-deverrouillage.png) | ![Terminal dans Remmina](captures/p3-6-remmina-bureau-distant.png) |

---

## 4. Serveur RDP de VirtualBox

VirtualBox peut lui-même servir l'écran d'une machine virtuelle en RDP : c'est le **VRDE** (*VirtualBox Remote Desktop Extension*). Ce serveur est fourni par l'**Oracle VirtualBox Extension Pack**. Je l'ai installé en version 7.2.22, la même que VirtualBox, sous licence PUEL (usage personnel et éducatif).

### 4.1 Configuration

Dans **Configuration > Affichage > Bureau à distance** :
- **Activer le serveur** ;
- **port 3389** ;
- **méthode d'authentification : Aucune** (*Null*), comme dans le sujet ;
- sécurité **TLS**.

![Paramètres Bureau à distance de la VM](captures/p4-1-virtualbox-bureau-a-distance.png)

La VM étant déjà démarrée, j'ai appliqué ces réglages à chaud en ligne de commande, puis je les ai vérifiés dans la fenêtre ci-dessus :

```powershell
VBoxManage controlvm Debian vrde on
VBoxManage controlvm Debian vrdeport 3389
```

### 4.2 Adresse de la machine physique

Le serveur VRDE tourne **dans VirtualBox, sur le PC hôte**, et non dans Debian. Pour se connecter, il faut donc l'adresse de la **machine physique** : 192.168.100.57.

`netstat` montre que c'est bien le processus `VirtualBoxVM.exe` qui écoute sur le port 3389 du PC :

![IP du PC, port 3389 ouvert par VirtualBox](captures/p4-2-ip-hote-port-3389.png)

### 4.3 Test de bon fonctionnement

Depuis `mstsc`, on se connecte à `192.168.100.57`. Windows avertit d'abord que l'identité du serveur ne peut pas être vérifiée. Le nom du certificat (`Debian`) ne correspond pas à l'adresse demandée, et le certificat est auto-signé. On répond **Oui**.

![Avertissement sur le certificat](captures/p4-3-avertissement-certificat.png)

On voit alors **l'écran de la VM**, ici sa page de connexion GDM, exactement comme dans la fenêtre VirtualBox. Aucun mot de passe RDP n'est demandé, puisque l'authentification est sur *Null*.

![Écran de la VM vu par RDP](captures/p4-4-connexion-vrde-vm.png)

### 4.4 xrdp ou VRDE : quelle différence ?

| | xrdp (parties 1 à 3) | VRDE de VirtualBox (partie 4) |
|---|---|---|
| Où tourne le serveur | Dans le système invité (Debian) | Dans VirtualBox, sur l'hôte |
| Adresse à utiliser | IP de la VM (192.168.100.60) | IP du PC physique (192.168.100.57) |
| Ce qu'on voit | Une nouvelle session graphique | L'écran « physique » de la VM |
| Authentification | Compte Linux de la VM | Aucune (*Null*), ou compte de l'hôte en mode *External* |
| Fonctionne si l'invité n'a pas de réseau, ou pendant le démarrage | Non | Oui (on voit même le BIOS) |

---

## 5. Sécurité : RDP dans un tunnel SSH

RDP chiffre la connexion avec TLS, mais l'exposer reste risqué : le port 3389 est très attaqué sur Internet, par force brute sur les mots de passe, et par des failles comme *BlueKeep* (CVE-2019-0708) sur les anciennes versions de Windows. Une bonne pratique est de ne pas ouvrir 3389 au réseau, et de faire passer RDP **dans un tunnel SSH**, ce qui fait le lien avec le TP précédent.

Sur le client Windows, on ouvre le tunnel : le port local 13389 est relié au port 3389 de la VM.

```powershell
ssh -N -L 13389:127.0.0.1:3389 etudiant@192.168.100.60
```

![Tunnel SSH ouvert](captures/p5-1-tunnel-ssh.png)

Puis on connecte `mstsc` à **`127.0.0.1:13389`**. On arrive bien sur l'écran de connexion xrdp de la VM : le trafic RDP passe dans la connexion SSH, authentifiée par clé.

![Connexion RDP à travers le tunnel SSH](captures/p5-2-rdp-dans-tunnel-ssh.png)

Avec ce montage, on pourrait n'autoriser le port 3389 qu'en local sur la VM : seuls les utilisateurs SSH y auraient accès. Remmina propose aussi un onglet **SSH Tunnel**, visible dans la capture 3.2.

**Autres mesures retenues :**

- **Ne pas laisser le VRDE en authentification *Null*.** N'importe qui sur le Wi-Fi pouvait voir et piloter l'écran de la VM. On peut :
  - vérifier le compte Windows de l'hôte avec `VBoxManage modifyvm Debian --vrde-auth-type=external` ;
  - limiter l'écoute au PC lui-même avec `--vrde-address=127.0.0.1` ;
  - ou désactiver le serveur après usage. **C'est ce que j'ai fait à la fin du TP** (`VBoxManage controlvm Debian vrde off`).
- **Se connecter avec un compte non administrateur** (`etudiant`) et des mots de passe solides, et interdire root dans xrdp.
- **Utiliser en entreprise un certificat signé par une autorité interne**, pour supprimer les avertissements et détecter un faux serveur (attaque de l'homme du milieu).

---

## 6. Difficultés rencontrées

| Problème | Cause | Solution |
|---|---|---|
| Impossible d'activer le Bureau à distance sous Windows | Édition **Famille**, qui n'a pas de serveur RDP | Serveur **xrdp** sur la VM Debian (même protocole, même port) |
| `Could not get lock /var/lib/apt/lists/lock` | Le service de mises à jour automatiques `packagekitd` utilisait apt | `sudo systemctl stop packagekit`, puis relancer `apt` |
| VM figée et injoignable après l'installation | PC hôte presque sans mémoire libre (0,9 Go sur 7,7 Go) | Redémarrage de la VM, arrêt de WSL pendant ce temps, pas de session locale ouverte en plus de la session RDP |
| Écran noir dans `mstsc` (partie 4) | L'écran de connexion de la VM se met en veille | Appui sur une touche pour le réveiller |
| Le fichier `.rdp` ne se connectait pas | Avertissement « connexion distante inconnue » (fichier `.rdp` non signé) resté en arrière-plan | Valider l'avertissement avec **Connexion** |

---

## 7. Conclusion

Ce TP m'a permis de :
- mettre en place un serveur RDP ;
- m'y connecter depuis Windows avec `mstsc`, et depuis Linux avec Remmina ;
- utiliser le serveur RDP intégré à VirtualBox.

Mon PC étant en Windows Famille, j'ai remplacé le serveur Windows Pro par **xrdp**. Cela montre que RDP est un **protocole standard**, que des clients et des serveurs de systèmes différents peuvent parler entre eux.

J'ai surtout retenu trois points :
- la différence entre un serveur RDP **dans le système** (xrdp, ou Windows Pro) et un serveur RDP **dans l'hyperviseur** (VRDE) ;
- le rôle des **certificats auto-signés** et de leurs avertissements ;
- les risques d'un accès sans authentification. RDP s'utilise de façon sûre avec des comptes non administrateurs, sans exposer le port 3389, de préférence **dans un tunnel SSH ou un VPN**.
