# Forensic Linux - Méthodologie

tags: #practice #dfir #linux #forensics

## Principe

Une investigation Linux part d'une question et d'une période. Sur un hôte vivant, les commandes modifient inévitablement une partie de l'état : noter heure, compte, commande et source avant d'interpréter les résultats.

```text
objectif → contexte système/temps → sources ciblées → collecte
         → chronologie → confirmation → finding et limites
```

## Cadrer l'hôte

Identifier distribution, kernel, hostname, timezone, rôle du serveur, fichiers/images reçus et dernière acquisition ou redémarrage.

```bash
date -u
hostnamectl
uname -a
uptime -s
findmnt
```

`hostnamectl` ou `uptime` décrivent l'état actuel. Une image montée n'exécute pas ces commandes : retrouver alors `/etc/os-release`, hostname, timezone et logs dans la copie.

## Choisir les sources

| Question | Première passe | Confirmation |
| --- | --- | --- |
| authentification/session | journald SSH, `/var/log/auth.log` ou `/var/log/secure`, `last`, `lastlog` | auditd, clés SSH, source réseau et processus |
| processus actif | `ps`, `/proc`, `ss`, `lsof` | mémoire, auditd, journald, binaire disque |
| commande exécutée | auditd `EXECVE`, journald/service, historique shell | processus, fichier modifié, logs applicatifs |
| persistance | systemd, cron, shell, autostart, clés SSH, loader | journal, processus, cible et timestamps |
| fichier créé/modifié/supprimé | métadonnées, auditd, journal FS/image | logs applicatifs, processus, package manager, backup/snapshot |
| application web compromise | access/error logs, configuration, webroot | auditd, processus, base applicative et réseau |
| paquet ou binaire remplacé | base package manager, hash, ELF, timestamps | vérification package, auditd, processus et réseau |
| connexion réseau | `ss`, journald/service, firewall | capture, proxy/DNS, processus et hôte distant |

Les chemins diffèrent selon distribution et configuration. Vérifier `/etc/rsyslog.conf`, `/etc/rsyslog.d`, journald et la configuration de l'application plutôt que supposer qu'un log existe.

## Authentification et sessions

Sources fréquentes :

- Debian/Ubuntu : `/var/log/auth.log` ;
- RHEL/Fedora : `/var/log/secure` ;
- systemd : `journalctl -u ssh` ou `journalctl -u sshd` ;
- sessions : `/var/log/wtmp`, `/var/log/btmp`, `/var/log/lastlog` via `last`, `lastb`, `lastlog`.

```bash
last -Fai
sudo lastb -Fai
sudo journalctl -u ssh --since 'YYYY-MM-DD HH:MM:SS UTC' --until 'YYYY-MM-DD HH:MM:SS UTC'
```

Une tentative SSH, une authentification acceptée et une session ouverte sont des faits distincts. Relever compte, source, méthode, PID/session et résultat ; les bases `wtmp/btmp` peuvent être nettoyées ou rotées.

## Processus, réseau et `/proc`

```bash
ps -eo pid,ppid,user,lstart,cmd --forest
ss -plant
sudo lsof -nP -p PID
sudo lsof +L1
```

`lsof +L1` recherche les fichiers ouverts dont le nombre de liens est inférieur à 1, utile pour un exécutable ou log supprimé mais encore ouvert. Cela ne prouve pas une suppression malveillante.

Pour un PID, comparer exécutable, commande, parent, cwd, environnement, descripteurs, mappings, namespaces et cgroups avec [procfs - Triage d'un processus](../02-CONCEPTS/linux/procfs-basics.md).

Une socket observée indique un état au moment de la commande. Conserver adresses, ports, PID, utilisateur et heure, puis confirmer avec logs réseau, application ou capture.

## Journald, logs et auditd

```bash
sudo journalctl --since 'YYYY-MM-DD HH:MM:SS UTC' --until 'YYYY-MM-DD HH:MM:SS UTC' --output=short-iso
sudo journalctl -u suspicious.service --no-pager
sudo ausearch -ts 'MM/DD/YYYY HH:MM:SS' -te 'MM/DD/YYYY HH:MM:SS' -m EXECVE,LOGIN,USER_LOGIN,USER_AUTH -i
```

Avec auditd, rapprocher les enregistrements portant le même numéro de série : `SYSCALL`, `EXECVE`, `CWD`, `PATH`, `PROCTITLE`, `LOGIN` et `USER_LOGIN` décrivent des aspects différents de l'action.

```bash
sudo ausearch -a SERIAL -i
```

L'absence d'un événement dépend des règles d'audit, de la rétention et de la rotation. Conserver `/etc/audit/audit.rules`, `/etc/audit/rules.d` et la configuration du service si la couverture compte pour la conclusion.

## Fichiers et packages

```bash
stat fichier
sha256sum fichier
file fichier
getfacl fichier
getfattr -d fichier
```

Chercher dans une période et un système de fichiers précis :

```bash
sudo find /var/www -xdev -type f \
  -newermt 'YYYY-MM-DD HH:MM:SS UTC' \
  ! -newermt 'YYYY-MM-DD HH:MM:SS UTC' \
  -printf '%TY-%Tm-%Td %TH:%TM:%TS %u %g %m %s %p\n'
```

Une date, un UID ou un propriétaire n'attribue pas seul l'action. Corréler audit, processus, authentification et logs applicatifs.

Pour un fichier géré par un package, utiliser la base de la distribution :

```bash
dpkg -S /chemin/fichier
dpkg -V paquet
rpm -qf /chemin/fichier
rpm -V paquet
```

La vérification signale des différences avec les métadonnées du package, pas leur intention ni l'auteur. Les fichiers de configuration peuvent être légitimement modifiés.

## Persistance

Examiner systemd système/utilisateur, cron, fichiers de shell, autostart graphique, `authorized_keys` et `/etc/ld.so.preload`. Les chemins et vérifications sont regroupés dans [Persistance - Points d'entrée principaux](../02-CONCEPTS/binaries/persistence-techniques.md).

```bash
systemctl list-unit-files --state=enabled
systemctl cat suspicious.service
systemctl show suspicious.service -p FragmentPath -p ExecStart -p User -p Restart
sudo journalctl -u suspicious.service --no-pager
```

Séparer `enabled`, `active` et `Restart=` : ils décrivent respectivement démarrage configuré, état courant et politique de relance.

## Applications web

| Source | Exemples de chemin | Apport |
| --- | --- | --- |
| Apache access/error | `/var/log/apache2/` ou `/var/log/httpd/` | client, URI, méthode, statut, user-agent et erreurs selon format |
| Nginx | `/var/log/nginx/` | requêtes et erreurs selon configuration |
| webroot/configuration | `/var/www`, vhost, répertoire applicatif | code modifié, secrets, plugins et configuration |
| base applicative | MySQL/PostgreSQL/SQLite ou format propre | comptes, contenu et actions selon schéma/logs |

Vérifier format et timezone du log. Un statut HTTP ou une modification de fichier doit être relié à la session, au processus et au contenu réellement observé.

## Sortie attendue

- question, période et rôle de l'hôte ;
- sources disponibles/absentes et couverture de logs ;
- commandes et heure de live triage ;
- observations exactes avec fichier, ligne, PID ou serial ;
- interprétations, hypothèses et limites séparées ;
- exports hashés et chronologie utile au finding.
