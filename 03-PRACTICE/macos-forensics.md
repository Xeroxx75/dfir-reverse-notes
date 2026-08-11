# Forensic macOS - Méthodologie

tags: #practice #dfir #macos #forensics

Cette fiche décrit un triage macOS orienté par une question d'investigation.
Les chemins et schémas dépendent de la version de macOS et de l'outil utilisé.
Voir aussi [Forensic disque](../02-CONCEPTS/dfir/disk-forensics-cheatsheet.md) et
le [write-up macOS du CTF](https://github.com/Xeroxx75/dfir-reverse-labs/blob/main/dfir/honeynet-collapse/06-the-last-trial-macos.md).

## Cadrer la source

Noter version macOS, architecture Intel/Apple Silicon, timezone, hostname,
comptes, type d'acquisition, état FileVault et structure APFS. Distinguer image
physique, conteneur APFS, volume monté, collecte logique et `.logarchive`.

APFS peut contenir plusieurs volumes liés, snapshots et clones. Un outil qui
n'expose qu'un volume peut manquer `Data`, `Preboot`, `Recovery` ou des snapshots
utiles. Travailler sur une copie et monter sans écriture lorsque l'outil le
permet ; noter les volumes réellement exposés.

## Sources principales

| Question | Emplacement/source | Apport | Limite |
| --- | --- | --- | --- |
| événements système | Unified Logs sous `/private/var/db/diagnostics` et `/private/var/db/uuidtext`, ou `.logarchive` | processus, services et événements structurés selon subsystem/category | messages privés ou données manquantes, rétention et version |
| changements de fichiers | `.fseventsd` à la racine des volumes | chemins et types de changements par lot | ne donne ni contenu, ni auteur/processus garanti |
| téléchargement/quarantaine | `~/Library/Preferences/com.apple.LaunchServices.QuarantineEventsV2` et attribut `com.apple.quarantine` | origine, application et temps selon l'enregistrement/xattr | entrée absente, supprimée ou fichier déplacé possible |
| persistance launchd | `/Library/LaunchAgents`, `/Library/LaunchDaemons`, `~/Library/LaunchAgents`, répertoires système | label, programme, arguments, compte et déclenchement configuré | plist présent ne prouve pas son chargement/exécution |
| autorisations TCC | `/Library/Application Support/com.apple.TCC/TCC.db`, `~/Library/Application Support/com.apple.TCC/TCC.db` | autorisations accordées aux applications | bases protégées et schéma dépendant de la version |
| comptes locaux | `/var/db/dslocal/nodes/Default/users/` | propriétés des comptes locaux | valeurs plist à décoder ; SecureToken/FileVault distincts |
| préférences/applications | `/Library/Preferences`, `~/Library/Preferences`, `~/Library/Application Support` | configuration et état propres aux applications | formats/version et synchronisation possibles |
| shell | `~/.zsh_history`, `~/.bash_history` et configurations shell | commandes et persistance utilisateur selon shell | historique modifiable, sans timestamp fiable selon configuration |

## Procédures minimales

Unified Logs depuis une archive :

```bash
log show --archive case.logarchive \
  --start 'YYYY-MM-DD HH:MM:SS' \
  --end 'YYYY-MM-DD HH:MM:SS' \
  --style json
```

Inspecter une plist et les attributs d'un fichier sur une copie ou un montage :

```bash
plutil -p suspicious.plist
xattr -l downloaded_file
shasum -a 256 downloaded_file
```

Sur un hôte vivant autorisé, `launchctl print system` et
`launchctl print gui/UID` montrent l'état courant, pas l'historique. Pour une
image, parser les plists, Unified Logs et métadonnées APFS.

## Navigateurs

| Navigateur | Sources fréquentes |
| --- | --- |
| Safari | `~/Library/Safari/History.db`, `Downloads.plist`, sessions et caches selon version |
| Chrome | `~/Library/Application Support/Google/Chrome/<profil>/` |
| Firefox | `~/Library/Application Support/Firefox/Profiles/<profil>/` |

Collecter les bases avec leurs fichiers WAL/SHM. Corréler téléchargements avec
quarantine, FSEvents, fichier présent et processus/application.

## TCC

La base TCC contient les décisions d'autorisation par service et client. Pour
une application précise, relever `service`, `client`, `auth_value` et
`last_modified`, puis trier chronologiquement. Une première ligne indique la
première décision conservée, pas nécessairement le premier accès réel au dossier.

```sql
SELECT service, client, auth_value,
       datetime(last_modified, 'unixepoch') AS modified
FROM access
WHERE client = 'BUNDLE_IDENTIFIER'
ORDER BY last_modified ASC;
```

Les bases peuvent être protégées, absentes ou avoir un schéma différent. Ne pas
modifier la base originale et conserver le fuseau utilisé pour convertir les
timestamps. Dans la base observée par le CTF, `auth_value = 2` correspondait à
une autorisation accordée ; vérifier la signification dans le schéma de la
version analysée avant de généraliser cette valeur.

## Snapshots et outils

Les snapshots APFS peuvent conserver un état antérieur. Sur un système vivant,
`diskutil apfs listSnapshots <volume>` inventorie l'état courant ; sur image,
utiliser un outil compatible APFS et documenter les volumes/snapshots réellement
exposés.

Outils possibles selon la source : `mac_apt`, APOLLO, parsers Unified Logs,
SQLite et outils APFS commerciaux/libres. Leur prise en charge dépend fortement
de la version de macOS ; vérifier aide, version et artefact brut avant de conclure.

## Cas pratiqué - application, TCC et LaunchAgent

Pour une image APFS fournie par un lab, le montage utilisé était :

```bash
sudo apfs-fuse -v 4 /home/ubuntu/Lucas_Disk.img /home/ubuntu/mac_mount
sudo su
```

`plistutil -p` a permis de lire les plists lorsque `plutil` n'était pas
disponible dans l'environnement d'analyse :

```bash
plistutil -p \
  '/home/ubuntu/mac_mount/root/Users/lucasrivera/Library/Safari/Downloads.plist'
plistutil -p \
  '/home/ubuntu/mac_mount/root/Library/Receipts/InstallHistory.plist'
```

Pour inspecter une application :

```bash
find '/home/ubuntu/mac_mount/root/Applications/DevelopAI.app/Contents/Resources' \
  -maxdepth 1 -type f -print
grep -Eo 'https?://[^"[:space:]]+' \
  '/home/ubuntu/mac_mount/root/Applications/DevelopAI.app/Contents/Resources/script'
```

Dans ce cas, le script a révélé les dossiers collectés, les extensions ciblées,
le ZIP temporaire, la requête `curl` et l'URL C2. La présence de
`~/Library/LaunchAgents/com.developai.agent.plist` avec `DevelopAI.sh` a
identifié une persistance utilisateur par LaunchAgent. Vérifier le contenu du
plist et les Unified Logs avant d'affirmer qu'il a été chargé.

## Sortie attendue

- volumes, snapshots et état du chiffrement documentés ;
- période et modèle temporel séparant téléchargement, installation et exécution ;
- sources disponibles et absentes ;
- observation, interprétation et limite séparées ;
- fichier, plist, service TCC ou événement décisif avec chemin et identifiant ;
- exports hashés et pivots transmis aux autres volets.
