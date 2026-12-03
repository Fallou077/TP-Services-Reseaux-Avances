# TP : Mise en place du protocole SSH

**DGI-ESP / UCAD · L3 GLSI · Services Réseaux Avancés · Dr. GUEYE · 2026-2027**

**Étudiant :** Serigne Fallou Niang Diouf (L3GLSIA)
**Binôme :** Fabrice Théophile Diedhiou

**Objectif :** utiliser SSH pour sécuriser l'accès à une machine distante : connexion, authentification par clé et tunnel.

## Sommaire

1. [Installation de SSH](#1-installation-de-ssh)
2. [Connexion SSH depuis le client Windows](#2-connexion-ssh-depuis-le-client-windows)
3. [Configuration des clés SSH](#3-configuration-des-clés-ssh)
4. [Tunnel SSH](#4-tunnel-ssh)
5. [Conclusion](#conclusion)

## Environnement

| Rôle | Machine | Adresse IP |
|---|---|---|
| Serveur | VM Debian 13 sous VirtualBox, carte réseau en accès par pont | 192.168.100.60 |
| Client | PC Windows 11, client OpenSSH intégré | 192.168.100.57 |
| Serveur du binôme (étape 4) | Ubuntu 24.04, machine *theo05* | – |

Le client et le serveur sont sur le même réseau Wi-Fi. Une partie de l'étape 4 (serveur web et base de données) a aussi été réalisée par mon binôme sur son serveur Ubuntu.

---

## 1. Installation de SSH

Le paquet `openssh-server` est installé avec `apt`. Le service est ensuite activé au démarrage et lancé :

```bash
sudo apt update
sudo apt install openssh-server
sudo systemctl enable ssh
sudo systemctl start ssh
service ssh status
```

`service ssh status` montre que le service est actif (*active (running)*) et qu'il écoute sur le port 22, en IPv4 (`0.0.0.0`) et en IPv6 (`::`).

![Activation, démarrage et état du service SSH](captures/01_installation_ssh.png)
*Figure 1 – Activation, démarrage et état du service SSH*

Le port 22 est bien ouvert : `netstat -anp | grep -w 22` montre le processus `sshd` (PID 2917) à l'écoute (*LISTEN*).

![Le port 22 en écoute](captures/02_port22.png)
*Figure 2 – Le port 22 en écoute*

---

## 2. Connexion SSH depuis le client Windows

### 2.1 Adresse du serveur : du mode NAT à l'accès par pont

Au départ, la carte réseau de la VM était en mode **NAT**, le mode par défaut de VirtualBox. La VM avait alors l'adresse privée `10.0.2.15`, invisible depuis le réseau :

![Adresse de la VM en mode NAT](captures/03_ip_nat.png)
*Figure 3 – Adresse de la VM en mode NAT*

La connexion depuis Windows échouait donc :

```text
C:\Windows\System32>ssh root@10.0.2.15
ssh: connect to host 10.0.2.15 port 22: Connection timed out
```

**Solution :** nous avons passé la carte réseau en **accès par pont** (VirtualBox, puis Configuration, Réseau, Carte 1). La VM obtient alors une adresse du réseau Wi-Fi, joignable par le client :

![Adresse de la VM en accès par pont](captures/04_ip_pont.png)
*Figure 4 – Adresse de la VM en accès par pont : 192.168.100.60*

### 2.2 Première connexion : empreinte du serveur et refus de root

```text
C:\Windows\System32>ssh root@192.168.100.60
The authenticity of host '192.168.100.60 (192.168.100.60)' can't be established.
ED25519 key fingerprint is SHA256:r3aY+FIXyH10q53EvDcPItt3rMcwHRq56K6knAOxwHo.
This key is not known by any other names.
Are you sure you want to continue connecting (yes/no/[fingerprint])? yes
Warning: Permanently added '192.168.100.60' (ED25519) to the list of known hosts.
root@192.168.100.60's password:
Permission denied, please try again.
...
root@192.168.100.60: Permission denied (publickey,password).
```

À la première connexion, le client affiche l'**empreinte** de la clé du serveur et demande de la confirmer. Une fois acceptée, elle est enregistrée dans `known_hosts`. Aux connexions suivantes, le client vérifie que c'est bien le même serveur, ce qui protège contre une usurpation (attaque de l'homme du milieu).

La connexion en **root** est refusée : par défaut, OpenSSH interdit à root de se connecter avec un mot de passe (`PermitRootLogin prohibit-password`). Plutôt que d'affaiblir cette protection, nous avons créé un compte normal.

### 2.3 Création d'un compte et connexion

![Création du compte etudiant](captures/05_adduser.png)
*Figure 5 – Création du compte etudiant sur le serveur*

`adduser etudiant` crée le compte, son répertoire personnel et son mot de passe. La saisie des informations facultatives a été interrompue (Ctrl+C), et la seconde commande confirme que le compte existe. Depuis Windows, la connexion réussit :

```text
C:\Windows\System32>ssh etudiant@192.168.100.60
etudiant@192.168.100.60's password:
Linux Debian 6.12.117+deb13-amd64 #1 SMP PREEMPT_DYNAMIC Debian 6.12.117-1 (2026-11-12) x86_64
...
etudiant@Debian:~$
```

---

## 3. Configuration des clés SSH

### 3.1 Génération d'une paire de clés sur le serveur

`ssh-keygen -t rsa` génère une paire de clés RSA de 3072 bits dans `/root/.ssh/` :

![Génération de la paire de clés RSA sur le serveur](captures/06_keygen_serveur.png)
*Figure 6 – Génération de la paire de clés RSA sur le serveur*

![Contenu du répertoire .ssh](captures/07_ls_ssh.png)
*Figure 7 – Contenu du répertoire .ssh*

- `id_rsa` est la **clé privée** : elle reste secrète sur la machine.
- `id_rsa.pub` est la **clé publique** : on peut la distribuer.

### 3.2 Authentification par clé depuis le client Windows

Dans l'énoncé, la clé publique du serveur est copiée sur un second client Linux. Notre client étant Windows, nous avons appliqué le même principe dans le sens client vers serveur. La paire de clés est générée sur la **machine qui se connecte**, et sa clé publique est placée dans `~/.ssh/authorized_keys` du compte, sur la **machine à laquelle on se connecte**.

![Paire de clés ED25519 générée sur Windows](captures/08_keygen_windows.png)
*Figure 8 – Paire de clés ED25519 générée sur Windows*

La clé publique est envoyée sur le serveur, et le mot de passe est demandé une dernière fois :

```bat
type %USERPROFILE%\.ssh\id_ed25519.pub | ssh etudiant@192.168.100.60 "mkdir -p ~/.ssh && cat >> ~/.ssh/authorized_keys && chmod 700 ~/.ssh && chmod 600 ~/.ssh/authorized_keys"
```

![Copie de la clé publique dans authorized_keys](captures/09a_copie_cle.png)
*Figure 9 – Copie de la clé publique dans authorized_keys*

Les droits 700 sur `~/.ssh` et 600 sur `authorized_keys` sont obligatoires : le serveur SSH ignore une clé que d'autres utilisateurs pourraient modifier. Au test, **la connexion s'ouvre sans mot de passe** :

![Connexion par clé, sans mot de passe](captures/09b_connexion_sans_mdp.png)
*Figure 10 – Connexion par clé, sans mot de passe*

---

## 4. Tunnel SSH

```text
ssh -L port_local:127.0.0.1:port_distant utilisateur@serveur
```

Cette commande ouvre un port sur le client. Tout ce qui entre dans ce port passe **chiffré** dans la connexion SSH (port 22), puis le serveur le transmet à son propre `port_distant`. On accède ainsi à un service qui n'est pas exposé sur le réseau, sans ouvrir d'autre port que le 22.

### 4.1 Serveur web

Apache est installé et actif sur notre serveur Debian. La page d'accueil a été remplacée par un message de test :

![Apache actif sur le serveur Debian](captures/10_apache_debian.png)
*Figure 11 – Apache actif sur le serveur Debian*

Mon binôme a fait la même installation sur son serveur Ubuntu, et l'a vérifiée localement avec `curl` et un navigateur :

![Apache sur le serveur Ubuntu du binôme](captures/11_apache_binome.jpg)
*Figure 12 – Apache sur le serveur Ubuntu du binôme, vérifié avec curl*

![Page servie par Apache, test local](captures/12_navigateur_binome.jpg)
*Figure 13 – Page servie par Apache, test local sur le serveur du binôme (port 80)*

Le texte « rÃ©ussie » vient de la page : elle ne déclare pas son encodage, et le navigateur lit l'UTF-8 comme du Latin-1. Ajouter `<meta charset="utf-8">` dans la page corrige l'affichage.

**Test du tunnel web depuis le client Windows.** Le tunnel relie le port local 1024 de Windows au port 80 du serveur Debian. Aucun mot de passe n'est demandé, grâce à la clé de l'étape 3 :

```bat
ssh -L 1024:127.0.0.1:80 etudiant@192.168.100.60
```

![Ouverture du tunnel 1024 vers 80 depuis Windows](captures/12b_tunnel_1024.png)
*Figure 14 – Ouverture du tunnel 1024 vers 80 depuis Windows*

Tant que cette fenêtre reste ouverte, le navigateur de Windows, sur `http://127.0.0.1:1024`, affiche la page du serveur Debian. La requête HTTP est passée chiffrée dans la connexion SSH, puis le serveur l'a transmise à son port 80 :

![Page du serveur Debian obtenue par le tunnel](captures/12c_navigateur_1024.png)
*Figure 15 – Page du serveur Debian obtenue par le tunnel (http://127.0.0.1:1024)*

### 4.2 Base de données MariaDB

MariaDB est installé sur notre serveur Debian :

![Installation de MariaDB sur le serveur Debian](captures/13_mariadb_install.png)
*Figure 16 – Installation de MariaDB sur le serveur Debian*

Sur le serveur de mon binôme, l'état du service montre que MariaDB n'écoute que sur **127.0.0.1** (« Server socket created on IP: '127.0.0.1' »). La base ne peut donc pas être jointe directement depuis le réseau. Mon binôme y a créé une base de test :

![Service MariaDB actif (binôme)](captures/14_mariadb_status_binome.jpg)
*Figure 17 – Service MariaDB actif, à l'écoute sur 127.0.0.1 (binôme)*

![Création de la base tp_ssh (binôme)](captures/15_mariadb_create_binome.jpg)
*Figure 18 – Création de la base tp_ssh et de la table etudiants (binôme)*

![Insertion et lecture d'un enregistrement (binôme)](captures/16_mariadb_insert_binome.jpg)
*Figure 19 – Insertion et lecture d'un enregistrement (binôme)*

### 4.3 Accès à la base par le tunnel

Depuis Windows, un tunnel relie le port local 3307 au port 3306 (MariaDB) du serveur. Aucun mot de passe n'est demandé, grâce à la clé de l'étape 3 :

```bat
ssh -L 3307:127.0.0.1:3306 etudiant@192.168.100.60
```

![Ouverture du tunnel 3307 vers 3306](captures/17_tunnel_3307.png)
*Figure 20 – Ouverture du tunnel 3307 vers 3306*

`Test-NetConnection` compare l'accès direct et l'accès par le tunnel :

```powershell
Test-NetConnection 192.168.100.60 -Port 3306
Test-NetConnection 127.0.0.1 -Port 3307
```

![Accès direct refusé, accès par le tunnel réussi](captures/18_test_netconnection.png)
*Figure 21 – Accès direct (3306) refusé, accès par le tunnel (3307) réussi*

Le serveur répond au ping, mais son port 3306 est fermé depuis le réseau (`TcpTestSucceeded : False`), car MariaDB n'écoute que sur 127.0.0.1. Par le tunnel, le port local 3307 répond (`True`) : la connexion arrive au serveur par SSH, qui la remet à `127.0.0.1:3306`. Le tunnel donne donc accès, de façon chiffrée, à un service volontairement fermé au réseau.

---

## Conclusion

Ce TP a permis d'installer un serveur OpenSSH et de s'y connecter depuis Windows. Nous avons ensuite remplacé le mot de passe par une authentification par clé, puis fait passer des connexions HTTP et MySQL dans un tunnel chiffré.

Les difficultés rencontrées illustrent deux bonnes pratiques :

- **Une VM en NAT n'est pas joignable** depuis le réseau : il faut un accès par pont, ou une redirection de port.
- **On ne se connecte pas en root à distance** : on utilise un compte normal, et si possible une clé.
