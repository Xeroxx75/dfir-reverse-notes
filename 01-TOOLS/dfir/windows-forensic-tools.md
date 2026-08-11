# Outils forensic Windows

tags: #tools #dfir #windows #forensics

Fiche principale : [Outils DFIR - Choix rapide](dfir-tools.md). Méthode : [Forensic Windows](../../03-PRACTICE/windows-forensics.md).

## Acquisition et montage

Choisir l'acquisition selon la question et la procédure du cas. KAPE est plus rapide pour un triage ciblé ; une image disque est préférable si les fichiers supprimés, partitions, espaces non alloués ou métadonnées hors Targets peuvent compter.

| Situation | Outil | Procédure minimale | Sortie | Limite principale |
| --- | --- | --- | --- | --- |
| disque Windows ou support depuis une station Windows | FTK Imager | sélectionner la source physique/logique, choisir E01 ou RAW, renseigner le dossier du cas, activer la vérification | segments E01/RAW, journal et hashes | une acquisition logique n'inclut pas tout l'espace physique |
| acquisition Linux avec interface graphique | Guymager | identifier le périphérique par modèle/taille, choisir EWF/RAW, définir hashes et destination, acquérir puis vérifier | image, informations de cas et hashes | exige un accès bloc fiable et assez d'espace de destination |
| acquisition Linux en ligne de commande | `ewfacquire` | identifier le périphérique, lancer l'acquisition EWF vers un volume distinct, conserver les réponses et vérifier | segments E01 et métadonnées EWF | une erreur de périphérique source peut être destructive si l'environnement n'est pas maîtrisé |
| monter E01/VHD sous Windows | Arsenal Image Mounter | ajouter l'image, choisir un montage disque en lecture seule, relever le numéro de disque et les volumes | volumes accessibles aux outils Windows | le système peut néanmoins tenter des accès ; documenter le mode et utiliser une station dédiée |
| monter E01 sous Linux | `ewfmount`, puis outil de partitionnement/montage | exposer l'image EWF, relever l'offset de la partition, monter le volume en lecture seule | fichier bloc virtuel puis volume monté | le montage NTFS dépend du bon offset et des options réellement en lecture seule |

Exemple minimal avec libewf, après avoir identifié explicitement la source :

```bash
ewfacquire /dev/source -t /cases/host01/disk
ewfverify /cases/host01/disk.E01
mkdir -p /mnt/ewf
ewfmount /cases/host01/disk.E01 /mnt/ewf
```

Avant et après l'acquisition, conserver l'identifiant du support, l'heure, l'opérateur, l'outil et sa version, le format, les hashes et les erreurs. Ne jamais deviner `/dev/source` depuis un exemple. Le montage d'une partition doit utiliser l'offset constaté dans la table de partitions, pas une valeur recopiée.

## KAPE - collecte et traitement ciblés

**Objectif :** copier rapidement des artefacts depuis un hôte, une image montée ou une collecte existante, puis exécuter des modules de traitement.

Procédure minimale :

1. choisir la source et une destination distincte ;
2. sélectionner une Target adaptée à la question ou un ensemble de triage documenté ;
3. sélectionner seulement les Modules nécessaires ;
4. conserver console, versions et liste des Targets/Modules.

```powershell
kape.exe --tsource C: --tdest E:\Case\Collected --target TARGET
kape.exe --msource E:\Case\Collected --mdest E:\Case\Parsed --module MODULE
```

Les noms de Targets et Modules changent avec leur dépôt : les vérifier dans KAPE ou avec son aide. Les sorties sont les fichiers collectés, les CSV/JSON produits par les modules et les journaux d'exécution.

**Limites :** KAPE n'acquiert pas toute la sémantique d'une image physique, ne remplace pas l'interprétation et peut manquer une source non prévue par la Target. Pour une flotte ou une collecte distante récurrente, Velociraptor peut être plus adapté.

## Hayabusa - triage EVTX

**Objectif :** créer rapidement une timeline de détection et des métriques depuis un dossier d'EVTX.

```powershell
hayabusa.exe csv-timeline -d E:\Case\EVTX -o E:\Case\hayabusa.csv
hayabusa.exe eid-metrics -d E:\Case\EVTX
```

Sorties : timeline CSV/JSON selon le mode, niveau de règle, ordinateur, canal, Event ID et champs résumés.

**Limites :** une alerte dépend des règles, de leur version et des journaux présents. Retrouver les événements importants dans l'EVTX ou dans une sortie EvtxECmd avant de conclure. Utiliser `--help`, car les options évoluent.

## Parsers Windows - choix et sorties

| Artefact | Outil | Entrée | Sortie utile | Validation/limite |
| --- | --- | --- | --- | --- |
| `$MFT`, USN, `$LogFile` | MFTECmd | fichier NTFS extrait ou accessible dans une image montée | CSV détaillés et timelines | distinguer attributs/timestamps ; vérifier nom réel de l'USN exporté |
| EVTX | EvtxECmd | fichier ou dossier d'EVTX | CSV/JSON avec provider, canal, payload et source | revenir au XML/EVTX pour un événement décisif |
| Prefetch | PECmd | fichier `.pf` ou dossier | exécutions, run count, dernières heures et fichiers référencés | ne fournit pas directement l'utilisateur ou la commande complète |
| Amcache | AmcacheParser | `Amcache.hve` | inventaire, chemins et métadonnées | présence et exécution ne sont pas équivalentes |
| ShimCache | AppCompatCacheParser | ruche `SYSTEM` | entrées AppCompatCache | post-Windows XP, ne pas attribuer automatiquement une exécution |
| registre en masse | RECmd | ruches et batch adapté | CSV des clés/valeurs ciblées | conserver le batch et examiner manuellement les clés importantes |
| ShellBags | SBECmd | `NTUSER.DAT`/`UsrClass.dat` ou dossier de ruches | dossiers, volumes, chemins et timestamps décodés | navigation dans un dossier, pas ouverture d'un fichier précis |
| LNK | LECmd | fichier/dossier de raccourcis | cible, volume, machine, partage et timestamps internes | séparer timestamps du LNK et de sa cible |
| Jump Lists | JLECmd | Automatic/Custom Destinations | AppID, entrées LNK et activité récente | dépend de l'application et du profil |
| Recycle Bin | RBCmd | dossier `$Recycle.Bin` ou fichiers `$I` | SID, chemin original, taille et date de suppression | aucune trace des suppressions directes |
| SRUM | SrumECmd | `SRUDB.dat`, avec ruche SOFTWARE si requise par la version | usage application/réseau et identités | données agrégées et mapping dépendant de la version |
| Windows Timeline | WxTCmd | `ActivitiesCache.db` | activités, applications, documents et périodes | source dépréciée/absente selon Windows |
| CSV produits | Timeline Explorer | CSV homogènes | filtres, groupes, tags et exports ciblés | ne modifie pas le sens de la source ; conserver CSV brut |

Exemples de forme générale :

```powershell
PECmd.exe -d 'E:\Case\Prefetch' --csv 'E:\Case\Parsed\Prefetch'
AmcacheParser.exe -f 'E:\Case\Registry\Amcache.hve' --csv 'E:\Case\Parsed\Amcache'
AppCompatCacheParser.exe -f 'E:\Case\Registry\SYSTEM' --csv 'E:\Case\Parsed\ShimCache'
RECmd.exe -d 'E:\Case\Registry' --bn BATCH_NAME --csv 'E:\Case\Parsed\Registry'

EvtxECmd.exe -d 'E:\Case\EVTX' --csv 'E:\Case\Parsed\EVTX'
MFTECmd.exe -f 'E:\Case\NTFS\$MFT' --csv 'E:\Case\Parsed\MFT'
MFTECmd.exe -f 'E:\Case\NTFS\$UsnJrnl_$J' --csv 'E:\Case\Parsed\USN'

LECmd.exe -d 'E:\Case\LNK' --csv 'E:\Case\Parsed\LNK'
JLECmd.exe -d 'E:\Case\JumpLists' --csv 'E:\Case\Parsed\JumpLists'
RBCmd.exe -d 'E:\Case\$Recycle.Bin' --csv 'E:\Case\Parsed\RecycleBin'
SBECmd.exe -d 'E:\Case\Registry' --csv 'E:\Case\Parsed\ShellBags'

SrumECmd.exe -f 'E:\Case\SRU\SRUDB.dat' --csv 'E:\Case\Parsed\SRUM'
WxTCmd.exe -f 'E:\Case\Timeline\ActivitiesCache.db' --csv 'E:\Case\Parsed\Timeline'
```

Ces formes sont des points de départ. Les options, le nom attendu de l'USN et les dépendances de registre changent selon les versions : vérifier `outil.exe --help`, conserver la version et noter toute erreur. Pour RECmd, choisir un batch correspondant à la question plutôt qu'exécuter tous les batches sans objectif.

### Interpréter MFT, USN et Prefetch

Les chemins natifs sont `C:\$MFT`, `C:\$Extend\$UsnJrnl:$J`, `C:\$LogFile` et `C:\Windows\Prefetch\*.pf`. Une collecte peut renommer les flux NTFS ; utiliser le nom réellement produit.

Dans Timeline Explorer, filtrer d'abord période, extension, nom et chemin. Les `Update Reasons` décrivent les changements, pas leur intention. Comparer la séquence USN au MFT, puis confirmer une exécution avec Prefetch, Security 4688, Sysmon 1 ou une autre source indépendante.

### Transcripts PowerShell

Rechercher les transcripts dans les profils, plutôt que de supposer que l'historique PSReadLine contient toute l'activité :

```powershell
Get-ChildItem C:\ -Filter 'PowerShell_transcript*' -Recurse -ErrorAction SilentlyContinue |
  Select-Object FullName,Length,LastWriteTime
```

Les fichiers se trouvent souvent sous `C:\Users\<user>\Documents\<date>\`. `ConsoleHost_history.txt` (`%APPDATA%\Microsoft\Windows\PowerShell\PSReadLine`) est une source distincte. Un transcript peut préserver une expression Base64 qui décode vers une commande externe.
### Minidump LSASS - Pypykatz

**Objectif :** extraire les artefacts d'authentification d'un minidump LSASS déjà acquis. Cette procédure ne remplace pas une acquisition mémoire et ne doit pas être utilisée pour dumper un processus sur un système réel sans autorisation.

```bash
python3 -m pip install --user pypykatz
pypykatz lsa minidump lsass.dmp --grep | grep -i '<account>'
```

Une ligne `msv:DOMAIN:user:NTLM:...` contient notamment le champ NTLM. Conserver le dump, son hash, la provenance et les permissions ; traiter le résultat comme un secret et ne pas l'envoyer à un service externe.

Ne pas confondre les sources : les hashes de comptes locaux proviennent généralement des ruches `SAM` et `SYSTEM`, tandis que `C:\Windows\NTDS\ntds.dit` concerne un contrôleur de domaine. Un serveur Windows n'est pas nécessairement un contrôleur de domaine. La présence d'un hash dans un minidump dépend des sessions, des fournisseurs d'authentification et de l'état du processus au moment de l'acquisition.

## Registry Explorer et RECmd

Utiliser RECmd pour appliquer rapidement des batches à plusieurs ruches. Utiliser Registry Explorer pour examiner une clé, ses valeurs, le `LastWrite`, les données décodées, les bookmarks et les transaction logs.

Procédure manuelle minimale : charger une copie de la ruche avec ses logs associés si disponibles, rejoindre la clé issue du triage, vérifier type et données de la valeur, puis exporter ou capturer la localisation exacte.

**Limite :** le `LastWrite` appartient à la clé, pas automatiquement à chaque valeur, et ne donne pas l'auteur de la modification.

## Navigateurs

- **Hindsight** : triage des profils Chromium et création d'une timeline.
- **SQLECmd/SQLite** : extraction ciblée et validation des bases.
- **Firefox** : examiner notamment `places.sqlite` avec un outil spécialisé ou SQLite.

Copier le profil avec les fichiers `-wal` et `-shm`. Travailler sur une copie ; ouvrir directement une base active ou incomplète peut masquer des lignes récentes.

Procédure Hindsight minimale :

1. pointer `-i` vers le profil Chromium copié, ou vers `User Data` si plusieurs profils doivent être traités ;
2. choisir un nom de sortie hors du dossier de preuve ;
3. préciser le format si nécessaire et conserver la console ainsi que la version ;
4. filtrer la sortie par période, profil, URL, téléchargement ou extension, puis revenir à la base SQLite pour une entrée décisive.

```powershell
hindsight.exe -i 'E:\Case\Browsers\Chrome\User Data' -o 'E:\Case\Parsed\chrome' -f xlsx
```

Selon la version ou le paquet, l'exécutable peut être `hindsight.py` et les formats disponibles peuvent différer : vérifier `--help`. Les sorties regroupent notamment historique, téléchargements, cookies, recherches, sessions et extensions lorsque ces données existent.

**Limites :** Hindsight vise Chromium, dépend des bases collectées et de leur schéma, et ne récupère pas automatiquement une activité privée, supprimée ou jamais écrite. Pour Firefox, un besoin très ciblé ou un résultat incohérent, examiner la base concernée avec SQLite ou un parser spécialisé en conservant ses journaux WAL/SHM.

## Timelines

Timeline Explorer est adapté aux CSV homogènes des parsers Windows. Plaso est préférable lorsqu'il faut normaliser de nombreuses sources dans une super-timeline :

```bash
log2timeline.py case.plaso source.E01
psort.py -o l2tcsv -w timeline.csv case.plaso
```

Timesketch apporte recherche, vues et collaboration sur les timelines volumineuses. Ces solutions demandent davantage de temps et de stockage ; ne les lancer que si la question nécessite cette largeur.

## Analyse manuelle ou outil spécialisé

Passer à Autopsy/Sleuth Kit pour parcourir tout le système de fichiers, au carving pour des fichiers supprimés, à Volatility 3 pour la mémoire, ou à un parser applicatif lorsqu'un format métier n'est pas couvert. Toujours conserver la sortie brute et expliquer pourquoi l'outil spécialisé était nécessaire.
