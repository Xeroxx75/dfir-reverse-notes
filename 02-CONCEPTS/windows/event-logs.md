# Journaux Windows et Event IDs

tags: #concept #windows #event-logs #dfir

## Principe

Un Event ID n'a de sens qu'avec son fournisseur, son canal, ses champs et la stratégie d'audit. Le même numéro peut exister chez plusieurs providers.

Pour un triage : Hayabusa génère des pistes, EvtxECmd exporte les champs, puis Event Viewer ou le XML source permet de valider un événement important.

## Security

|                 ID | Indication                                    | Champ ou limite à vérifier                                                     |
| -----------------: | --------------------------------------------- | ------------------------------------------------------------------------------ |
|        4624 / 4625 | ouverture de session réussie / échouée        | `LogonType`, compte, source, statut                                            |
|        4634 / 4647 | fin de session / logoff initié                | événements parfois absents ou non appariés                                     |
|               4648 | identifiants explicites                       | processus, compte cible et serveur                                             |
|               4672 | privilèges spéciaux                           | fréquent pour certains comptes privilégiés                                     |
|               4688 | création de processus                         | ligne de commande seulement si audit configuré                                 |
|               4698 | tâche planifiée créée                         | contenu XML et auteur                                                          |
|               4720 | compte créé                                   | domaine ou machine ayant journalisé l'action                                   |
|               4722 | compte activé                                 | sujet ayant effectué l'action et compte cible                                  |
|        4723 / 4724 | changement / réinitialisation de mot de passe | distinguer l'action par le compte lui-même de la réinitialisation par un tiers |
|               4725 | compte désactivé                              | sujet, compte cible et événements voisins                                      |
| 4728 / 4732 / 4756 | ajout à un groupe global / local / universel  | sujet, membre et groupe                                                        |
|               4768 | demande de TGT Kerberos                       | généralement sur le contrôleur de domaine                                      |
|               4769 | demande de ticket de service                  | SPN, compte, IP et chiffrement ; aucun champ seul ne prouve un Kerberoast      |
|               4771 | pré-authentification Kerberos échouée         | code d'échec et répétition                                                     |
|               4776 | validation NTLM                               | résultat, compte et poste source                                               |
|               1102 | journal Security effacé                       | auteur et événements autour de l'heure                                         |

### Logon Types utiles

Le `LogonType` décrit le type de session, pas automatiquement le protocole exact ni une action malveillante.

| Type | Sens courant | Corrélation utile |
| ---: | --- | --- |
| 2 | interactive locale | console, session utilisateur, processus et profil |
| 3 | réseau | SMB, PsExec, accès à un partage, service ou protocole réseau |
| 4 | batch | tâche planifiée ou traitement batch |
| 5 | service | service démarré sous un compte |
| 7 | déverrouillage | session existante déverrouillée |
| 8 | NetworkCleartext | authentification où le package reçoit le secret sous une forme réutilisable ; protocole à identifier |
| 9 | NewCredentials | `runas /netonly` ou équivalent : identité locale inchangée, credentials utilisés à distance |
| 10 | RemoteInteractive | RDP et prise en main distante utilisant ce type de session |
| 11 | CachedInteractive | connexion avec credentials de domaine en cache |

Pour 4624/4625, relever `TargetUserName`, `TargetDomainName`, `LogonType`, `IpAddress`, `WorkstationName`, `AuthenticationPackageName`, `LogonProcessName` et `LogonId`. Les valeurs `-`, loopback ou absentes limitent l'attribution.

## System, Application et PowerShell

| Canal / ID | Indication |
| --- | --- |
| System 6005 / 6006 / 6008 | démarrage/arrêt du service Event Log, arrêt inattendu |
| System 7045 | installation d'un service |
| System 7036 | changement d'état d'un service ; fréquent et à filtrer par service/période |
| Application 1000 | crash d'une application ; relever exécutable et module fautif |
| Application 1001 | rapport Windows Error Reporting associé selon le contexte |
| Application 1026 | erreur du runtime .NET ; corréler avec le processus et la stack disponibles |
| PowerShell 4103 | invocation de modules si journalisation activée |
| PowerShell 4104 | script block logging si activé |

## RDP et Terminal Services

Les journaux RDP doivent être corrélés plutôt que lus comme une suite d'Event IDs isolés.

| Provider / canal | ID | Indication | Limite |
| --- | ---: | --- | --- |
| `Microsoft-Windows-TerminalServices-RemoteConnectionManager/Operational` | 1149 | connexion réseau RDP établie ; le payload peut contenir l'utilisateur et l'hôte source | ne prouve pas seul que l'authentification et la session interactive ont abouti |
| `Microsoft-Windows-TerminalServices-LocalSessionManager/Operational` | 21, 22, 23, 24, 25 | états de session : ouverture, reconnexion, déconnexion ou changement de session selon la version | rétention et description du provider variables |
| `Security` | 4624 (`LogonType=10`) | ouverture de session interactive distante (RDP) | dépend de la stratégie d'audit ; rapprocher compte, source et horaire |
| `Security` | 4625 / 4648 | échec RDP / tentative avec identifiants explicites | peut être légitime ou généré par un service ; corréler le processus et la cible |
| `RemoteDesktopServices-RdpCoreTS/Operational` | plusieurs IDs | détails de bas niveau sur l'écoute et l'arbitrage de connexion | canal souvent bruyant, moins adapté à l'attribution |

Procédure minimale : filtrer d'abord le canal RemoteConnectionManager sur `1149` et la période de l'hypothèse, relever `UserData`/`Remote Host`, puis chercher le même compte, hôte source et horaire dans Security et LocalSessionManager. EvtxECmd facilite l'extraction des champs du provider ; Hayabusa est utile pour le triage de masse, mais une alerte doit être vérifiée dans l'EVTX/XML original.

## Exécution distante et mouvement latéral

| Hypothèse | Événements/sources à corréler | Ce qui reste à confirmer |
| --- | --- | --- |
| PsExec ou service distant | 4624 type 3, 4648, System 7045/7036, Security 4697, 4688/Sysmon 1 et `PSEXESVC` Prefetch | machine source, partage/service utilisé, commande et réussite sur la cible |
| WinRM / PowerShell Remoting | WinRM Operational, PowerShell 4103/4104, 4624/4648, processus `wsmprovhost.exe` | contenu exécuté, compte et hôte client |
| WMI distant | WMI-Activity Operational, 4624/4648, Sysmon 1 et éventuellement 19-21 | distinction entre exécution ponctuelle et persistance WMI |
| tâche planifiée distante | Security 4698, TaskScheduler Operational, fichier de tâche/TaskCache et processus enfant | auteur réel, déclenchement et action exécutée |
| RDP | 1149, LocalSessionManager, 4624 type 10, `rdpclip.exe`/processus de session | authentification complète et actions dans la session |

Une séquence cohérente vaut plus qu'un ID isolé. Rechercher les mêmes compte, source, cible, `LogonId`, processus et fenêtre temporelle sur les deux hôtes lorsque les preuves existent.

## Création de processus - sources complémentaires

| Source | Valeur | Limite |
| --- | --- | --- |
| Security 4688 | sujet, nouveau processus, parent et commande si activée | audit et ligne de commande configurables |
| Sysmon 1 | `ProcessGuid`, utilisateur, parent, commande, hashes/signature | dépend de la configuration Sysmon |
| PowerShell 4103/4104/transcript | contenu de script, commandes et sorties selon politique | journalisation/transcription parfois absente |
| Prefetch | exécutable lancé et derniers lancements | pas de commande complète, parent ou utilisateur direct |
| MFT/USN/Amcache | présence et changements du binaire | présence ou modification ne prouve pas seule l'exécution |

Commencer par la source la plus précise disponible, puis utiliser les autres pour combler l'audit manquant. Si 4688 commence après la période étudiée, Prefetch et les transcripts restent des sources indépendantes possibles ; cette absence doit être documentée.

## Sysmon

Sysmon ne détecte pas seul et ne journalise que ce que sa configuration inclut.

| ID | Télémétrie utile |
| ---: | --- |
| 1 | création de processus |
| 2 | modification de l'heure de création d'un fichier ; peut aussi être légitime |
| 3 | connexion réseau |
| 6 | chargement d'un driver avec hash et signature selon la configuration |
| 7 | chargement d'image/DLL, souvent très volumineux |
| 8 / 10 | thread distant / accès à un processus |
| 9 | lecture brute d'un périphérique ou volume |
| 11 | création de fichier |
| 12-14 | opérations registre |
| 15 | création d'un flux nommé avec son hash, utile notamment pour les ADS |
| 17-18 | named pipes |
| 19-21 | persistance WMI |
| 22 | requête DNS |
| 23 / 26 | suppression de fichier selon archivage configuré |
| 25 | altération de processus détectée par Sysmon |

## Procédure minimale

1. Identifier provider, canal, ordinateur et période.
2. Lire les champs, pas seulement le message rendu.
3. Vérifier si l'audit ou la configuration Sysmon couvrait l'action.
4. Corréler avec un autre événement ou un artefact disque.
5. Documenter les gaps, la rétention et les journaux effacés ou absents.
