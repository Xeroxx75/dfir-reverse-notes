# Artefacts Windows - Guide d'investigation

tags: #practice #dfir #windows #artifacts

Fiche principale : [Forensic Windows - Méthodologie](../windows-forensics.md). Outils et commandes : [Outils forensic Windows](../../01-TOOLS/dfir/windows-forensic-tools.md).

## Utilisation

Cette fiche est la carte canonique des artefacts Windows du vault. Partir de la question d'investigation, sélectionner les sources capables d'y répondre, puis confirmer une conclusion importante avec une source indépendante.

```text
question → emplacement/source → parser → champs utiles
         → observation → interprétation → limite → confirmation
```

Les chemins varient selon la version, le rôle de l'hôte et les profils présents. Un serveur Windows n'est pas automatiquement un contrôleur de domaine ; identifier d'abord version, hostname, timezone, utilisateurs et rôle du système.

## Exécution de programmes

| Artefact | Emplacement ou source | Apport | Outil de départ | Limite et confirmation |
| --- | --- | --- | --- | --- |
| Prefetch | `C:\Windows\Prefetch\*.pf` | nom du programme, compteur et dernières exécutions, volumes et fichiers référencés | PECmd | désactivable et variable sur Windows Server ; aucune attribution directe à un utilisateur ; confirmer avec EVTX, Amcache ou MFT |
| Amcache | `C:\Windows\AppCompat\Programs\Amcache.hve` | présence, chemin, taille, métadonnées PE et parfois SHA-1 selon l'entrée/version | AmcacheParser | une entrée ne prouve pas toujours l'exécution ; comparer Prefetch, 4688/Sysmon 1 et UserAssist |
| ShimCache | ruche `SYSTEM`, `CurrentControlSet\Control\Session Manager\AppCompatCache` | présence et chemin d'exécutables connus du mécanisme de compatibilité | AppCompatCacheParser | post-Windows XP, ne pas traiter toute entrée comme une exécution ; vérifier autres artefacts |
| UserAssist | `NTUSER.DAT\Software\Microsoft\Windows\CurrentVersion\Explorer\UserAssist\{GUID}\Count` | applications lancées via l'interface, run count, focus et dernière exécution selon version | RECmd ou parser UserAssist | propre au profil et aux lancements GUI ; `Focus Time` n'est pas une durée exacte de processus/session ; valeurs ROT13 ; confirmer Prefetch/LNK/Jump Lists |
| BAM/DAM | ruche `SYSTEM`, chemins `CurrentControlSet\Services\bam\State\UserSettings\{SID}` et `dam\State\UserSettings\{SID}` | chemin et activité récente associés à un SID | RECmd/Registry Explorer | rétention courte et dépendante de la version ; ne couvre pas tous les processus |
| SRUM | `C:\Windows\System32\sru\SRUDB.dat` avec ruche `SOFTWARE` utile au mapping | usage applicatif, réseau et énergie associé à des identités sur une période | SrumECmd | données agrégées, ESE et rétention limitée ; confirmer avec EVTX, Prefetch et réseau |
| Windows Timeline | `%LocalAppData%\ConnectedDevicesPlatform\*\ActivitiesCache.db` | applications, documents, URL et périodes d'activité selon version | WxTCmd ou SQLite | fonctionnalité dépréciée sur certaines versions ; données synchronisées ou expirées possibles |

```powershell
PECmd.exe -d 'E:\Case\Windows\Prefetch' --csv 'E:\Case\Parsed\Prefetch'
AmcacheParser.exe -f 'E:\Case\Registry\Amcache.hve' --csv 'E:\Case\Parsed\Amcache'
AppCompatCacheParser.exe -f 'E:\Case\Registry\SYSTEM' --csv 'E:\Case\Parsed\ShimCache'
```

La sortie détaillée PECmd fournit les compteurs, derniers lancements et fichiers référencés. Sa timeline facilite la corrélation temporelle, mais ne remplace pas les champs propres au Prefetch. Pour attribuer une exécution, rapprocher compte/session, processus parent, ligne de commande et traces utilisateur.

### Création de processus

| Source | Emplacement/canal | Champs utiles | Limite |
| --- | --- | --- | --- |
| Security 4688 | `C:\Windows\System32\winevt\Logs\Security.evtx` | nouveau processus, parent, sujet et ligne de commande si configurée | dépend de la stratégie d'audit et de l'option de ligne de commande |
| Sysmon 1 | `Microsoft-Windows-Sysmon/Operational` | `ProcessGuid`, parent, utilisateur, commande, hashes et signature selon configuration | Sysmon et la catégorie doivent avoir été actifs |
| PowerShell 4103/4104 | `Microsoft-Windows-PowerShell/Operational` | modules, scripts et contenu journalisé | absent si la journalisation n'était pas activée ; contenu parfois fragmenté |
| Prefetch | `C:\Windows\Prefetch` | preuve indépendante qu'un exécutable a été lancé lorsque Prefetch était actif | pas de parent, commande complète ou utilisateur direct |

## NTFS, fichiers et suppressions

| Artefact | Emplacement ou source | Apport | Outil de départ | Limite et confirmation |
| --- | --- | --- | --- | --- |
| `$MFT` | `C:\$MFT` | noms, chemins reconstruits, tailles, attributs et timestamps NTFS | MFTECmd | timestamps modifiables et enregistrements réutilisables ; préciser `$STANDARD_INFORMATION` ou `$FILE_NAME` |
| USN Journal | `C:\$Extend\$UsnJrnl:$J` | créations, écritures, renommages, suppressions et raisons de changement récentes | MFTECmd | journal circulaire ; aucune intention ni contenu du fichier |
| `$LogFile` | `C:\$LogFile` | transactions NTFS récentes et opérations parfois absentes du journal USN courant | MFTECmd ou parser spécialisé | couverture courte, transactions complexes et reconstruction dépendante du parser |
| `$I30` | attribut d'index des répertoires NTFS | anciennes entrées ou noms dans les index de répertoire | MFTECmd/Autopsy ou parser spécialisé | données partielles et réutilisées ; ne prouve pas la présence actuelle |
| ADS | flux `fichier:nom_du_flux` et attributs MFT | contenu caché dans un flux nommé et changements associés | MFTECmd, `Get-Item -Stream *`, parser fichier | flux légitimes fréquents comme `Zone.Identifier` ; analyser contenu et origine |
| `Zone.Identifier` | ADS `fichier:Zone.Identifier` | zone de sécurité, `ReferrerUrl` et `HostUrl` d'un téléchargement conservés par Windows | MFTECmd, export ADS ou analyse manuelle | peut être supprimé, absent après copie ou modifié ; associe une origine au fichier, pas son exécution ni l'intention |
| Recycle Bin | `C:\$Recycle.Bin\<SID>\$I*` et `$R*` | chemin original, taille, date de mise à la corbeille et contenu récupérable | RBCmd | ne couvre pas les suppressions directes, TRIM ou nettoyage de la corbeille |
| LNK | `%AppData%\Microsoft\Windows\Recent\`, `%AppData%\Microsoft\Office\Recent\` et autres emplacements | cible, volume, partage, timestamps de la cible et métadonnées de l'hôte | LECmd | le LNK peut survivre à sa cible ; ses timestamps ne sont pas tous ceux du fichier ciblé |
| Jump Lists | `%AppData%\Microsoft\Windows\Recent\AutomaticDestinations\` et `CustomDestinations\` | fichiers utilisés par application, AppID, ordre récent et métadonnées LNK | JLECmd | couverture propre à l'application ; une entrée ne prouve pas le contenu lu |
| ShellBags | `NTUSER.DAT` et `%LocalAppData%\Microsoft\Windows\UsrClass.dat` | dossiers parcourus, y compris supports et partages qui ne sont plus accessibles | SBECmd/Registry Explorer | indique la navigation dans un dossier, pas l'ouverture d'un fichier précis |

### Parser MFT et USN

```powershell
MFTECmd.exe -f 'E:\Case\NTFS\$MFT' --csv 'E:\Case\Parsed\MFT'
MFTECmd.exe -f 'E:\Case\NTFS\$Extend\$UsnJrnl_$J' --csv 'E:\Case\Parsed\USN'
```

Une collecte transforme parfois le nom du flux USN pour le rendre stockable. Utiliser le chemin réel de l'export KAPE ou de l'image montée et vérifier `MFTECmd.exe --help`. Filtrer d'abord période, extension, nom et chemin, puis retrouver le même `Entry Number`/parent dans le MFT.

| USN reason                           | Changement indiqué                        | Prudence                                                      |
| ------------------------------------ | ----------------------------------------- | ------------------------------------------------------------- |
| `FileCreate`                         | création ou apparition d'une entrée       | peut correspondre à une copie ou extraction légitime          |
| `DataExtend`                         | extension du contenu                      | fréquent pendant une écriture par blocs                       |
| `DataOverwrite`                      | écriture dans des données existantes      | ne prouve pas un remplacement malveillant                     |
| `BasicInfoChange`                    | attributs ou timestamps modifiés          | action applicative ou système possible                        |
| `RenameOldName` / `RenameNewName`    | ancien et nouveau nom d'un renommage      | rapprocher les deux enregistrements et le parent              |
| `FileDelete`                         | suppression de l'entrée                   | contenu éventuellement présent ailleurs, en VSC ou non alloué |
| `Close`                              | fermeture du handle après changement      | à lire avec les raisons accumulées du même enregistrement     |
| `StreamChange` / `NamedDataExtend`   | changement ou écriture dans un flux nommé | vérifier nom et contenu du flux                               |
| `SecurityChange` / `IndexableChange` | sécurité ou indexation modifiée           | souvent secondaire à une autre opération                      |

Une séquence `FileCreate` → `DataExtend`/`DataOverwrite` → `Close` décrit aussi bien une copie qu'une mise à jour. Pour conclure à un remplacement ou à une persistance, ajouter chemin, hash/signature, tâche/service/registre et preuve d'exécution.

Pour un fichier récupéré sur un volume Windows, rechercher l'ADS d'origine et
conserver son contenu avant d'interpréter le téléchargement :

```powershell
Get-Item -LiteralPath 'E:\Case\Downloads\sample.zip' -Stream *
Get-Content -LiteralPath 'E:\Case\Downloads\sample.zip' -Stream Zone.Identifier
```

Les champs `HostUrl` et `ReferrerUrl` sont des pivots de provenance. Ils ne
remplacent pas l'historique du navigateur, la quarantaine ou une preuve de
lancement.

## Activité utilisateur et fichiers consultés

| Artefact | Emplacement ou source | Apport | Outil de départ | Limite et confirmation |
| --- | --- | --- | --- | --- |
| RecentDocs | `NTUSER.DAT\Software\Microsoft\Windows\CurrentVersion\Explorer\RecentDocs` | ordre récent de fichiers/dossiers connus par extension | RECmd/Registry Explorer | MRU borné ; LastWrite appartient à la clé, pas à chaque valeur |
| OpenSave PIDL MRU | `NTUSER.DAT\...\Explorer\ComDlg32\OpenSavePidlMRU` | fichiers sélectionnés dans une boîte Ouvrir/Enregistrer | RECmd/Registry Explorer | reflète l'interaction avec la boîte de dialogue, pas nécessairement une lecture complète |
| LastVisited PIDL MRU | `NTUSER.DAT\...\Explorer\ComDlg32\LastVisitedPidlMRU` | application et dossier récemment utilisés dans un dialogue | RECmd/Registry Explorer | ordre MRU et couverture dépendante des applications |
| RunMRU | `NTUSER.DAT\...\Explorer\RunMRU` | commandes saisies dans la boîte Exécuter | RECmd/Registry Explorer | ne couvre ni console, ni PowerShell, ni exécution automatisée |
| TypedPaths | `NTUSER.DAT\...\Explorer\TypedPaths` | chemins saisis dans la barre de l'Explorateur | RECmd/Registry Explorer | indique la connaissance/navigation, pas une ouverture de fichier |
| WordWheelQuery | `NTUSER.DAT\...\Explorer\WordWheelQuery` | termes saisis dans la recherche Explorer | RECmd/Registry Explorer | MRU modifiable et propre au profil |
| Office MRU/Trust | `NTUSER.DAT\Software\Microsoft\Office\<version>\...` | documents récents et confiance accordée selon application/version | RECmd/Registry Explorer | chemins de clés variables ; confirmer par LNK, Jump List et document |
| PSReadLine | `%AppData%\Microsoft\Windows\PowerShell\PSReadLine\ConsoleHost_history.txt` | commandes de consoles PowerShell compatibles | lecture d'une copie | modifiable, profil par profil, écriture et couverture dépendantes de la session |
| PowerShell transcripts | chemin défini par la politique ; souvent `Documents\<date>\PowerShell_transcript.*.txt` | commandes, sorties et contexte de session lorsque transcription active | recherche ciblée/éditeur texte | emplacement configurable ; secrets possibles ; transcript absent si non activé |
| Thumbcache/IconCache | `%LocalAppData%\Microsoft\Windows\Explorer\thumbcache_*.db` et `iconcache_*.db` | miniature ou icône d'un contenu rendu/référencé | parser Thumbcache spécialisé | ne prouve pas l'ouverture complète, l'auteur ou la présence actuelle du fichier |
| Windows Search | `C:\ProgramData\Microsoft\Search\Data\Applications\Windows\Windows.edb` ou bases modernes associées | métadonnées, chemins et parfois contenu indexé | parser Windows Search adapté à la version | schéma et emplacement évoluent ; seulement les emplacements indexés |

```powershell
Get-ChildItem C:\ -Filter 'PowerShell_transcript*' -Recurse -ErrorAction SilentlyContinue |
  Select-Object FullName,Length,LastWriteTime
```

Conserver le chemin du profil et son SID. Une activité utilisateur exige généralement de corréler registre utilisateur, LNK/Jump Lists, session de connexion et artefact d'exécution.

## Registre

| Ruche          | Emplacement                                                    | Informations fréquentes                                      |
| -------------- | -------------------------------------------------------------- | ------------------------------------------------------------ |
| `SYSTEM`       | `C:\Windows\System32\config\SYSTEM`                            | services, timezone, USB, réseau, ShimCache, BAM/DAM          |
| `SOFTWARE`     | `C:\Windows\System32\config\SOFTWARE`                          | version Windows, logiciels, profils et configuration machine |
| `SAM`          | `C:\Windows\System32\config\SAM`                               | comptes et groupes locaux                                    |
| `SECURITY`     | `C:\Windows\System32\config\SECURITY`                          | politiques et secrets protégés selon contexte                |
| `DEFAULT`      | `C:\Windows\System32\config\DEFAULT`                           | profil système par défaut, pas profil de chaque utilisateur  |
| `NTUSER.DAT`   | `C:\Users\<user>\NTUSER.DAT`                                   | MRU, UserAssist, Run keys et préférences du profil           |
| `UsrClass.dat` | `C:\Users\<user>\AppData\Local\Microsoft\Windows\UsrClass.dat` | ShellBags et classes propres au profil                       |
| `Amcache.hve`  | `C:\Windows\AppCompat\Programs\Amcache.hve`                    | inventaire applicatif Amcache                                |

Collecter avec chaque ruche ses fichiers `.LOG1`, `.LOG2` et autres transaction logs disponibles. Registry Explorer peut rejouer les transactions ; le résultat doit indiquer si les logs ont été appliqués. Le `LastWrite` appartient à la clé et n'attribue ni une valeur précise ni son auteur.

Utiliser RECmd pour appliquer un batch documenté à plusieurs ruches et Registry Explorer pour valider manuellement chemin, type, données et `LastWrite` d'une clé décisive.

## Persistance et exécution différée

| Mécanisme | Emplacement ou source | Vérification minimale | Limite |
| --- | --- | --- | --- |
| Run / RunOnce | `HKCU` ou `HKLM\Software\Microsoft\Windows\CurrentVersion\Run*` et vues 32 bits | relever valeur, compte, cible, hash et preuve d'exécution | entrée orpheline ou logiciel légitime possible |
| Services | `SYSTEM\CurrentControlSet\Services`, System 7045/7036, Security 4697 selon audit | vérifier `ImagePath`, compte, start type, binaire et événements | une définition ne prouve pas que le service a démarré |
| Tâches planifiées | `C:\Windows\System32\Tasks`, `SOFTWARE\Microsoft\Windows NT\CurrentVersion\Schedule\TaskCache`, TaskScheduler EVTX, Security 4698 | comparer XML/fichier, TaskCache, action, auteur et événements d'exécution | tâche présente mais jamais déclenchée possible |
| Startup utilisateur | `%AppData%\Microsoft\Windows\Start Menu\Programs\Startup` | analyser fichier/LNK, profil, MFT/USN et exécution | déclenché seulement dans le contexte d'une ouverture de session applicable |
| Startup commun | `C:\ProgramData\Microsoft\Windows\Start Menu\Programs\StartUp` | même corrélation pour tous les profils | droits et stratégie peuvent empêcher l'exécution |
| WMI permanent | `C:\Windows\System32\wbem\Repository`, WMI-Activity, Sysmon 19-21 | relier filter, consumer et binding, puis commande/fichier | dépôt complexe ; parser spécialisé préférable |
| BITS | `C:\ProgramData\Microsoft\Network\Downloader\qmgr.db` ou `qmgr*.dat` selon version | parser job, URL, fichier local, propriétaire et état | rétention et format variables ; job présent ne prouve pas le succès du transfert |
| Winlogon / IFEO | clés `Winlogon`, `Image File Execution Options` et `SilentProcessExit` sous SOFTWARE | comparer valeur, cible, signature et date | mécanismes aussi utilisés pour administration/debug légitimes |

Une persistance exige trois questions distinctes : le mécanisme existe-t-il, a-t-il été créé/modifié dans la période, et s'est-il réellement déclenché ? Confirmer l'exécution avec EVTX, Prefetch, Amcache, MFT/USN, mémoire ou EDR.

Parser le registre avec RECmd/Registry Explorer, les EVTX avec Hayabusa/EvtxECmd et les fichiers/timestamps avec les outils NTFS adaptés. Passer à l'examen manuel du XML de tâche, du binaire ou des objets WMI lorsqu'ils portent la conclusion.

## Journaux, accès distant et administration

Les EVTX se trouvent généralement sous `C:\Windows\System32\winevt\Logs\`. Les canaux `Admin`, `Operational`, `Analytic` et `Debug` n'ont pas la même granularité ; commencer par les canaux opérationnels liés à la question.

Hayabusa sert au triage de masse et aux pistes de détection ; EvtxECmd extrait les champs détaillés. Retrouver un événement décisif dans l'EVTX/XML original.

| Besoin                    | Sources principales                                                                        | Apport                                                                  | Limite/confirmation                                                                               |
| ------------------------- | ------------------------------------------------------------------------------------------ | ----------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------- |
| authentification          | Security 4624/4625, 4648, 4672, 4776 et Kerberos selon rôle                                | compte, type de logon, source, statut et privilèges                     | audit/rétention ; interpréter provider, canal et champs                                           |
| RDP                       | RemoteConnectionManager 1149, LocalSessionManager, Security 4624 `LogonType=10`, RdpCoreTS | connexion, compte/source et cycle de session                            | 1149 seul ne prouve pas toute la session authentifiée                                             |
| PsExec/service distant    | Security 4624 type 3, 4648, System 7045/7036, Security 4697, processus/Prefetch `PSEXESVC` | authentification réseau, installation/démarrage du service et exécution | confirmer aussi sur la cible distante et par le partage/service utilisés                          |
| WinRM/PowerShell Remoting | WinRM Operational, PowerShell Operational, Security 4624/4648 et processus                 | session distante et contenu journalisé selon politique                  | Script Block Logging/transcription parfois absents                                                |
| WMI distant               | WMI-Activity Operational, Security, Sysmon 19-21/1 selon action                            | appel, persistance WMI ou processus déclenché                           | couverture incomplète sans Sysmon/audit adapté                                                    |
| SMB                       | Security, SMBClient/SMBServer Operational/Connectivity, objets/fichiers manipulés          | connexion, partage et erreurs de protocole selon journalisation         | les journaux ne remplacent pas une capture réseau ou l'audit objet                                |
| prise en main tierce      | services, fichiers/configuration et journaux du produit, processus, réseau et Prefetch     | installation, session ou exécution selon le logiciel                    | format/rétention propres à AnyDesk, TeamViewer ou autre produit ; parser spécialisé si disponible |
| DNS                       | DNS Client Operational si actif, Sysmon 22, EDR, cache/mémoire et capture                  | nom interrogé, processus selon source, réponse et période               | absence fréquente sans télémétrie configurée ; une résolution ne prouve pas une connexion         |

Voir [Journaux Windows et Event IDs](../../02-CONCEPTS/windows/event-logs.md) pour les Logon Types et recettes de corrélation.

## Navigateurs

| Navigateur | Profil et fichiers principaux | Outil de départ | Limite |
| --- | --- | --- | --- |
| Chrome | `%LocalAppData%\Google\Chrome\User Data\<profil>\` : `History`, `Cookies`, `Login Data`, `Web Data`, `Bookmarks`, `Sessions` | Hindsight, SQLECmd/SQLite pour validation | données privées/supprimées ou synchronisées incomplètes ; chiffrement de certaines valeurs |
| Edge Chromium | `%LocalAppData%\Microsoft\Edge\User Data\<profil>\` avec bases équivalentes | Hindsight, SQLECmd/SQLite | même famille de limites que Chromium, schéma dépendant de la version |
| Firefox | `%AppData%\Mozilla\Firefox\Profiles\<profil>\` : `places.sqlite`, `cookies.sqlite`, `formhistory.sqlite`, `sessionstore*`, `downloads.json` selon version | SQLite ou parser Firefox spécialisé | schémas et artefacts évoluent ; navigation privée/nettoyage possibles |

Collecter le profil complet pertinent avec les fichiers `-wal` et `-shm`. Travailler sur une copie cohérente ; une base ouverte sans son WAL peut masquer des entrées récentes. Une URL présente dans un cache ou une base ne prouve pas automatiquement que son contenu a été affiché à l'utilisateur.

## Sécurité, erreurs et applications serveur

| Source | Emplacement ou canal | Apport | Limite |
| --- | --- | --- | --- |
| Windows Defender | `Microsoft-Windows-Windows Defender/Operational`, quarantaine sous `C:\ProgramData\Microsoft\Windows Defender\Quarantine` | détection, action, configuration et objet concerné selon événements | suppression de journaux, exclusions et politique possibles ; confirmer fichier/hash |
| WER | `C:\ProgramData\Microsoft\Windows\WER\ReportArchive` et `ReportQueue`, plus `%LocalAppData%\Microsoft\Windows\WER` | crash, processus, modules et rapports/dumps éventuels | prouve un incident applicatif, pas sa cause |
| IIS | `C:\inetpub\logs\LogFiles\W3SVC*\` et configuration IIS | requête, client, méthode, URI, statut et temps selon champs W3C | timezone/champs configurables et rotation |
| Firewall Windows | `%SystemRoot%\System32\LogFiles\Firewall\pfirewall.log` si activé, Security et WFP EVTX selon audit | connexions autorisées/bloquées selon configuration | fichier souvent désactivé ou limité ; pas de contenu applicatif |
| WLAN | `Microsoft-Windows-WLAN-AutoConfig/Operational`, profils sous `C:\ProgramData\Microsoft\Wlansvc\Profiles\Interfaces\` | réseaux connus, connexions et configuration Wi-Fi | profils supprimés ou événements expirés possibles |
| SUM | données Server Usage Metering sur versions Windows Server compatibles | usage de rôles et identités | absent de nombreux hôtes ; utiliser SumECmd selon version |

## USB et volumes amovibles

| Source | Emplacement | Apport | Limite |
| --- | --- | --- | --- |
| USBSTOR | `SYSTEM\CurrentControlSet\Enum\USBSTOR` | modèle, instance, numéro de série et propriétés du périphérique | numéro interne pas toujours égal à celui imprimé |
| MountedDevices | `SYSTEM\MountedDevices` | association volume/GUID/lettre selon données conservées | historique des lettres incomplet |
| MountPoints2 | `NTUSER.DAT\Software\Microsoft\Windows\CurrentVersion\Explorer\MountPoints2` | volume ou partage connu par un profil | présence ne prouve pas une copie de fichier |
| setupapi.dev.log | `C:\Windows\INF\setupapi.dev.log` | installation de périphérique et période | format textuel volumineux, pas d'activité fichier |
| Partition/Diagnostic | `Microsoft-Windows-Partition/Diagnostic` | informations de connexion/volume selon version | rétention et champs variables |
| LNK/Jump Lists/ShellBags | profil utilisateur | fichiers et dossiers liés au volume | corrélation nécessaire avec numéro de série/volume |

Rapprocher numéro de série, volume, SID et période entre USBSTOR, MountedDevices, Partition/Diagnostic, setupapi et artefacts utilisateur. Aucun ne prouve seul qu'un fichier précis a été copié.

RECmd/Registry Explorer couvrent les clés, EvtxECmd les canaux, LECmd/JLECmd les fichiers utilisateur et une lecture ciblée suffit pour `setupapi.dev.log`. Conserver la valeur brute du numéro de série ou du volume utilisée pour la corrélation.

## VSC, mémoire auxiliaire et cloud

| Source | Quand l'utiliser | Procédure ou outil | Limite |
| --- | --- | --- | --- |
| Volume Shadow Copies | retrouver un état antérieur d'un fichier, registre ou journal | lister/monter en lecture seule avec un outil compatible, puis parser comme une source datée | snapshots discontinus, doublons et timestamps à contextualiser |
| `pagefile.sys` / `hiberfil.sys` | chercher des fragments absents du disque courant ou compléter une piste mémoire | outil mémoire compatible, strings/carving ciblé | fragments anciens ou sans contexte, nombreux faux positifs |
| OneDrive et autres clients cloud | établir synchronisation, compte, fichiers ou erreurs | journaux/configuration propres au client et artefacts locaux | cloud non acquis, synchronisation et placeholders modifient l'interprétation |
| rclone et clients de transfert | `%APPDATA%\rclone\rclone.conf` ou chemin passé par `--config`, parfois sous `%ProgramData%` | remotes, fournisseur, compte, endpoint et paramètres de transfert | chemin configurable, secrets présents et configuration seule sans preuve d'upload ; confirmer par historique, processus et réseau |
| bases applicatives | répondre à une question métier précise | parser du format, SQLite/ESE ou examen manuel d'une copie | schéma propre à la version ; valider l'enregistrement décisif |

N'extraire les sources spécialisées que si l'objectif le justifie. Quand un parser produit une conclusion importante, revenir à l'enregistrement, au XML, à la clé ou au fichier source et conserver la version de l'outil.
