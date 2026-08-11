# Sysmon

tags: #tool #detection #sysmon #windows

Fiche principale : [Outils de détection](../detection-tools.md).

Sysmon est un service et driver Sysinternals qui journalise une télémétrie Windows détaillée dans `Microsoft-Windows-Sysmon/Operational`. Le fichier EVTX correspondant se trouve généralement sous `C:\Windows\System32\winevt\Logs\Microsoft-Windows-Sysmon%4Operational.evtx`. Il ne produit pas seul un verdict et sa couverture dépend entièrement de la configuration.

| ID | Événement fréquent |
| ---: | --- |
| 1 | création de processus |
| 3 | connexion réseau |
| 7 | chargement d'image/DLL |
| 8 / 10 | thread distant / accès processus |
| 11 | création de fichier |
| 12-14 | registre |
| 17-18 | named pipes |
| 19-21 | WMI permanent |
| 22 | DNS |
| 23 / 26 | suppression de fichier |
| 25 | altération de processus |

## Vérifier une observation

1. Conserver l'événement complet et son `RecordID`.
2. Lire `ProcessGuid`, parent, commande, utilisateur, hashes et signature disponibles.
3. Vérifier que la configuration incluait cette catégorie.
4. Corréler les événements grâce aux GUID et à la période.
5. Confirmer avec EVTX natifs, EDR ou artefacts disque.

Afficher la configuration active sans la modifier :

```powershell
Sysmon64.exe -c
```

Exporter le journal pour analyse hors ligne :

```powershell
wevtutil epl Microsoft-Windows-Sysmon/Operational E:\Case\EVTX\Sysmon.evtx
```

`ProcessGuid` permet de suivre un même processus malgré la réutilisation possible des PID. Pour une relation parent-enfant, comparer aussi `ParentProcessGuid`, les heures, le chemin et la commande ; un GUID absent ou un événement perdu limite la chaîne.

L'Event ID 7 et certaines catégories réseau peuvent être très volumineux. Une configuration trop large augmente le bruit ; une configuration trop restrictive crée des angles morts. Conserver la configuration active avec les journaux.
