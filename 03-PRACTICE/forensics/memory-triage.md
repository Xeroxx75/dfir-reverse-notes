# Triage mémoire Windows

tags: #practice #dfir #memory #windows

Fiche principale : [Forensic Windows - Méthodologie](../windows-forensics.md).

## Quand utiliser la mémoire

La mémoire est prioritaire pour rechercher un processus actif, une injection, une connexion, du code déchiffré, des identifiants ou une configuration absente du disque. Elle est moins adaptée si l'incident est ancien et que la machine a redémarré.

Cette fiche décrit la méthode. Les commandes, plugins Windows/Linux, options et symboles sont détaillés dans [Volatility 3](../../01-TOOLS/dfir/details/volatility3.md).

## Préserver

1. Acquérir avant l'arrêt si la situation le justifie.
2. Noter outil, version, heure, compte et état de la machine.
3. Calculer le SHA-256 du dump et analyser une copie.
4. Conserver les erreurs d'acquisition ; un dump peut être incomplet.

WinPmem, Magnet RAM Capture ou DumpIt produisent des acquisitions différentes selon version et privilèges. Un crash dump, `hiberfil.sys` ou minidump de processus n'offre pas la même couverture qu'une capture physique complète : noter le type exact de source et les conversions effectuées.

## Workflow principal - Volatility 3

Pour un cas ciblé, Volatility 3 peut servir de fil directeur sans remplacer la
méthode : partir d'une hypothèse, conserver les observations, puis confirmer
avec le disque, les journaux ou le réseau. La séquence ci-dessous constitue la
première passe. Les variantes Linux, le registre, l'extraction et les plugins
avancés sont détaillés dans la [fiche Volatility 3](../../01-TOOLS/dfir/details/volatility3.md).

```bash
vol -f memory.raw windows.info
vol -f memory.raw windows.pslist
vol -f memory.raw windows.pstree
vol -f memory.raw windows.psscan
vol -f memory.raw windows.cmdline
vol -f memory.raw windows.cmdscan
vol -f memory.raw windows.consoles
vol -f memory.raw windows.netscan
```

Comparer ensuite les processus visibles et scannés, puis cibler un PID. Si le
plugin est disponible, ajouter `windows.psxview` pour comparer plusieurs vues :

```bash
vol -f memory.raw windows.psxview
```

Pour un PID sélectionné :

```bash
vol -f memory.raw windows.dlllist --pid PID
vol -f memory.raw windows.handles --pid PID
vol -f memory.raw windows.vadinfo --pid PID
vol -f memory.raw windows.malfind --pid PID
```

Les noms et options disponibles évoluent. Vérifier `vol -h` et `vol <plugin> -h` avant de conclure qu'un plugin manque ou a échoué.

Dans une chaîne de processus suspecte, `pstree` sert à remonter le parent et la
ligne de commande, `consoles` à exploiter un `conhost.exe` associé et `netscan` à
relier les connexions au PID. `cmdscan` peut ne récupérer aucune commande alors
que le screen buffer de `consoles` conserve encore une sortie. Ces résultats
restent des traces en mémoire et doivent être datés et corroborés.

## Parcours par hypothèse

| Hypothèse | Première passe | Approfondissement | Confirmation externe |
| --- | --- | --- | --- |
| processus caché ou terminé | `pstree`, `pslist`, `psscan`, `psxview` si disponible | timestamps, parent, `cmdline`, handles et modules | EVTX/EDR, Prefetch, MFT/USN |
| injection ou région privée exécutable | `malfind`, `vadinfo`, `dlllist`, `ldrmodules` | threads/adresse de départ, protections, extraction et désassemblage | Sysmon/EDR, fichier disque, debugger |
| connexion suspecte | `netscan` puis PID/processus | commande, modules, handles et heure de connexion | firewall, DNS, proxy, PCAP et hôte distant |
| fichier seulement présent en mémoire/cache | `filescan`, `dumpfiles` | hash, type réel, strings et analyse statique | MFT/USN, antivirus/EDR et autres hôtes |
| service, registre ou tâche | `svcscan`, `hivelist`/`printkey`, plugin de tâches si disponible | binaire, compte, configuration et processus | ruches disque, EVTX et fichiers de tâches |
| activité utilisateur ou commande | `cmdline`, `consoles`/`cmdscan`, sessions et variables selon plugins | profil, compte, processus parent et buffers | transcripts, PSReadLine, shell history, LNK/Jump Lists |

Un parcours est un ordre de recherche, pas une preuve. Une structure trouvée uniquement par scan peut être terminée ou réutilisée ; une région `RWX` peut appartenir à un JIT ; une socket peut survivre brièvement à la connexion.

## Valider une anomalie

Une région privée exécutable, une protection `RWX`, un processus sans parent visible ou une sortie `malfind` sont des indices. Vérifier :

- adresse de départ et call stack des threads si disponibles ;
- correspondance entre VAD, module et fichier sur disque ;
- contenu désassemblé ou extrait ;
- ligne de commande, handles et connexions ;
- télémétrie disque, EVTX, EDR ou réseau.

Passer à MemProcFS lorsqu'une exploration interactive du système de fichiers virtuel accélère le triage. Revenir à Volatility ou à une extraction documentée pour produire des résultats reproductibles.

## Sortie attendue

- hash et qualité du dump ;
- processus et PID ciblés avec justification ;
- régions, modules, handles ou connexions pertinentes ;
- fichiers extraits avec hashes ;
- observation, interprétation, confiance et limites séparées.

Pour chaque élément important, conserver la commande exacte, la version de Volatility, le PID/adresse ou offset, puis le SHA-256 de tout export. Si deux plugins se contredisent, ne choisir aucun résultat par défaut : examiner la structure, les timestamps et la qualité du dump.
