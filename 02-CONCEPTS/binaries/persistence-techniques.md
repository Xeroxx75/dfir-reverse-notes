# Persistance - Points d'entrée principaux

tags: #concept #persistence #windows #linux #dfir

## Principe

La persistance permet à un programme de retrouver une exécution après une ouverture de session, un redémarrage ou un événement système. La présence d'un mécanisme d'autorun n'est pas malveillante : il faut attribuer sa création et analyser la cible.

## Windows

| Mécanisme | Emplacements principaux | Confirmation |
| --- | --- | --- |
| Run / RunOnce | `HKCU`/`HKLM\Software\Microsoft\Windows\CurrentVersion\Run*`, avec vue 32 bits éventuelle | valeur, profil, fichier cible, MFT/USN et exécution |
| service | `SYSTEM\CurrentControlSet\Services`, System 7045/7036, Security 4697 | `ImagePath`, compte, start type, binaire, signature et Prefetch/4688 |
| tâche planifiée | `C:\Windows\System32\Tasks`, `SOFTWARE\...\Schedule\TaskCache`, Security 4698, TaskScheduler Operational | XML/action, auteur, déclencheur, événements et processus enfant |
| WMI permanent | `C:\Windows\System32\wbem\Repository`, WMI-Activity, Sysmon 19-21 | filter, consumer, binding, commande et fichier ciblé |
| Startup utilisateur | `%AppData%\Microsoft\Windows\Start Menu\Programs\Startup` | profil/SID, fichier ou LNK et preuve de logon/exécution |
| Startup commun | `C:\ProgramData\Microsoft\Windows\Start Menu\Programs\StartUp` | droits, cible, tous les profils concernés et exécution |
| Winlogon / IFEO | clés `Winlogon`, `Image File Execution Options` et `SilentProcessExit` sous SOFTWARE | valeur, processus ciblé, signature, timestamps et contexte administratif |

## Linux

| Mécanisme | Emplacements principaux | Confirmation |
| --- | --- | --- |
| systemd système | `/etc/systemd/system`, `/usr/lib/systemd/system` ou `/lib/systemd/system` selon distribution | unité, liens `*.wants`, `ExecStart`, compte, journal et processus |
| systemd utilisateur | `~/.config/systemd/user`, `/etc/systemd/user` | utilisateur, lingering, session et journal `--user` |
| cron/anacron | `/etc/crontab`, `/etc/cron.d`, `/etc/cron.*`, `/var/spool/cron*` | propriétaire, commande, logs cron/journald et exécution |
| shell | `~/.bashrc`, `~/.profile`, `~/.zshrc`, `/etc/profile`, `/etc/profile.d`, `/etc/bash.bashrc` selon shell/distribution | shell réellement utilisé, login interactif et commande cible |
| loader | `/etc/ld.so.preload`, `/etc/ld.so.conf*`, bibliothèques référencées | propriétaire, hash, dépendances et processus affectés |
| autostart desktop | `~/.config/autostart`, `/etc/xdg/autostart` | fichier `.desktop`, utilisateur, session graphique et cible |
| clés SSH | `~/.ssh/authorized_keys`, configuration `sshd` et logs d'authentification | permissions, empreinte de clé et session réellement ouverte |

## Méthode

1. Identifier le déclencheur, le compte et la commande complète.
2. Retrouver la cible et calculer son hash.
3. Établir quand le mécanisme a été créé ou modifié.
4. Vérifier s'il a réellement été déclenché.
5. Comparer avec le rôle normal du logiciel et les changements autorisés.

Séparer l'observation « entrée autorun présente » de l'hypothèse « persistance créée par l'attaquant ».

### Vérifier rapidement Windows

```powershell
Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run*'
Get-CimInstance Win32_Service | Select-Object Name,State,StartMode,StartName,PathName
schtasks /query /fo LIST /v
```

Ces commandes décrivent l'état actuel d'un hôte vivant et le modifient par leur simple exécution/logging éventuel. Pour une conclusion historique, parser les ruches, fichiers de tâches et EVTX acquis, puis confirmer la cible et son exécution. Voir [Artefacts Windows](../../03-PRACTICE/forensics/windows-artifacts.md).

### Vérifier une unité systemd

Rechercher les unités apparues dans la fenêtre d'investigation, puis examiner à la fois leur définition, leur état et leur journal :

```bash
sudo find /etc/systemd/system /usr/lib/systemd/system \
  -type f -name '*.service' \
  -newermt 'YYYY-MM-DD 00:00:00 UTC' \
  ! -newermt 'YYYY-MM-DD 00:00:00 UTC' -ls

sudo systemctl cat suspicious.service
sudo systemctl is-enabled suspicious.service
sudo systemctl status suspicious.service
sudo systemctl show suspicious.service \
  -p FragmentPath -p ExecStart -p User -p Restart -p ActiveEnterTimestamp
sudo journalctl -u suspicious.service --no-pager
```

Interpréter séparément :

- `enabled` ou un lien dans `*.target.wants/` indique un démarrage automatique configuré ;
- `active (running)` décrit l'état au moment de l'examen ;
- `Restart=always` relance le processus après sa terminaison, mais n'active pas à lui seul le démarrage au boot ;
- `ExecStart`, `User`, le chemin du binaire et les permissions permettent de caractériser la cible.

Une date de fichier ou un état actuel ne suffit pas à attribuer l'installation. Corréler l'unité avec auditd, journald, les logs d'authentification, les métadonnées du binaire et ses connexions réseau.
