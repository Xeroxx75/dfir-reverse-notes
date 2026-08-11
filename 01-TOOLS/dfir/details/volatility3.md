# Volatility 3

tags: #tool #dfir #memory-forensics

Fiche principale : [Outils DFIR - Choix rapide](../dfir-tools.md).

## Objectif et périmètre

Volatility 3 reconstruit des structures système depuis une capture mémoire. Cette fiche décrit les commandes et plugins ; la démarche d'investigation et la validation des anomalies sont dans [Triage mémoire Windows](../../../03-PRACTICE/forensics/memory-triage.md).

Une sortie Volatility est une observation à interpréter. `malfind`, `psscan` ou un plugin de détection ne classe pas automatiquement un processus comme malveillant.

## Syntaxe

```bash
vol [OPTIONS_GLOBALES] -f <dump> PLUGIN [OPTIONS_DU_PLUGIN]
vol -h
vol PLUGIN -h
```

Selon l'installation, la commande peut être `python3 vol.py`. Les options globales, dont `-f`, se placent avant le plugin.

| Option                                                                  | Rôle                                               |
| ----------------------------------------------------------------------- | -------------------------------------------------- |
| `-f, --file <dump>`                                                     | capture mémoire à analyser                         |
| `-o, --output-dir <dir>`                                                | dossier des fichiers extraits                      |
| `-r pretty`, `-r csv`, `-r json`, `-r jsonl`                            | format de la sortie                                |
| `-v`, `-vv`…                                                            | niveau de verbosité                                |
| `--parallelism processes`, `--parallelism threads`, `--parallelism off` | mode de parallélisation si pris en charge          |
| `--clear-cache`                                                         | réinitialiser le cache Volatility                  |
| `-s, --symbol-dirs <dir>`                                               | ajouter un dossier de symboles                     |
| `-p, --plugin-dirs <dir>`                                               | ajouter des plugins externes                       |
| `--offline`                                                             | empêcher la récupération automatique de ressources |
| `--filters`, `--hide-columns`                                           | réduire les lignes ou colonnes affichées           |

Vérifier `vol -h` : les options et plugins disponibles dépendent de la version et des extensions installées.

## Étape 1 - Identifier et valider le dump

```bash
vol -f memory.raw banners
vol -f memory.raw windows.info
```

- `banners` recherche des bannières de noyau présentes dans la mémoire ; plusieurs résultats sont possibles.
- `windows.info` confirme les informations système et la capacité à utiliser les symboles Windows.
- Pour Linux, `linux.boottime` et `linux.kallsyms` donnent respectivement l'heure de démarrage et les symboles reconstruits lorsqu'ils sont disponibles.

Une bannière seule ne garantit pas que la table de symboles correspond au noyau capturé.

Dans `windows.info`, conserver au minimum `SystemTime`, `Is64Bit`, `NtSystemRoot`,
`NtProductType`, `MachineType` et le chemin des symboles. `SystemTime` est l'heure
du système invité observée dans le dump ; ce n'est pas nécessairement l'heure
d'acquisition. `NtProductType` aide à distinguer un poste d'un serveur, mais ne
remplace pas l'identification de l'image et de sa provenance.

## Étape 2 - Processus

**Objectif :** reconstruire l'arbre, comparer plusieurs méthodes et sélectionner les PID à approfondir.

| Windows                                         | Linux                | Rôle                                                   |
| ----------------------------------------------- | -------------------- | ------------------------------------------------------ |
| `windows.pslist`                                | `linux.pslist`       | liste principale des processus/tâches                  |
| `windows.pstree`                                | `linux.pstree`       | relations parent-enfant                                |
| `windows.psscan`                                | `linux.psscan`       | scan de structures, y compris anciennes ou non listées |
| `windows.psxview` ou `windows.malware.psxview`* | `linux.pidhashtable` | comparaison ou autre source de processus               |

`*` Le nom dépend de la version ou du plugin externe. Le vérifier avec `vol -h`.

```bash
vol -f memory.raw windows.pstree
vol -f memory.raw windows.psscan
```

Une structure retrouvée uniquement par scan peut être terminée, partiellement réutilisée ou cachée : examiner ses timestamps et ses autres relations.

`pslist` parcourt la liste principale des processus, `pstree` ajoute la relation
parent-enfant et affiche souvent davantage de contexte (`Cmd`, `Path`, dates),
`psscan` recherche des structures de processus dans la mémoire et peut retrouver
des processus terminés. `psxview`, lorsqu'il est disponible, compare plusieurs
vues et aide à repérer les divergences (e.g des process présent dans `psscan` mais pas dans `pslist`). U

## Étape 3 - Commandes et activité utilisateur

| Plugin             | Apport                                                      |
| ------------------ | ----------------------------------------------------------- |
| `windows.cmdline`  | ligne de commande associée aux processus                    |
| `windows.cmdscan`  | structures d'historique de console selon la version Windows |
| `windows.consoles` | buffers et historique de consoles lorsque récupérables      |
| `linux.psaux`      | processus et arguments                                      |
| `linux.bash`       | artefacts d'historique Bash présents en mémoire             |

Les commandes effacées, tronquées ou absentes de la mémoire ne sont pas recréées. Corréler avec EVTX, historique shell et télémétrie endpoint.

`windows.consoles` peut récupérer l'historique, les processus associés et le
contenu du screen buffer d'une session `conhost.exe`, même lorsque
`windows.cmdscan` ne retrouve aucune commande (`CommandCount = 0`). Le PID de
`conhost.exe` sert alors de pivot vers les processus clients (`cmd.exe`,
PowerShell, ou un binaire lancé depuis la console). Le contenu du buffer est une
trace mémoire : il peut être tronqué, réutilisé ou dépourvu d'un horodatage fiable.

## Étape 4 - Réseau

**Objectif :** relier sockets, adresses et PID.

| Windows | Linux |
| --- | --- |
| `windows.netscan` | `linux.sockstat` |
| `windows.netstat`* | `linux.netstat`* |
|  | `linux.ip.Link` / `linux.ip.Addr`* |

Certains noms marqués `*` dépendent de la version ou d'extensions. Une structure réseau peut survivre brièvement à une connexion ; vérifier état, PID, heure et autres traces réseau.

Dans `netscan`, relever l'adresse locale, l'adresse distante, le port, l'état et
le PID/processus. La présence d'une socket dans le dump ne donne pas à elle
seule l'heure exacte de connexion ni la réussite de l'action distante ; corréler
avec les journaux réseau, les événements système et les autres hôtes.

## Étape 5 - Modules, bibliothèques et handles

```bash
vol -f memory.raw windows.dlllist --pid PID
vol -f memory.raw windows.handles --pid PID
```

| Windows | Linux | Rôle |
| --- | --- | --- |
| `windows.dlllist` | `linux.library_list` | modules/bibliothèques d'un processus |
| `windows.ldrmodules` | `linux.proc.Maps` | mappings et vues du loader |
| `windows.modules` | `linux.lsmod` | modules noyau |
| `windows.handles` | `linux.lsof` | objets ou fichiers ouverts |

Un module absent d'une liste du loader mais présent dans les mappings est un indice à valider, pas une preuve d'injection.

`windows.handles` liste les objets noyau encore référencés par un processus
(fichiers, clés, processus, threads, sections, sockets selon les plugins). Une
sortie vide pour un processus retrouvé par `psscan` peut simplement indiquer
qu'il était déjà terminé au moment de l'acquisition ; ce n'est pas une preuve
qu'il n'a rien ouvert.

## Étape 6 - Injections, régions et rootkits

```bash
vol -f memory.raw windows.vadinfo --pid PID
vol -f memory.raw windows.malfind --pid PID
```

Plugins utiles selon la version :

- Windows : `windows.malfind`, `windows.vadinfo`, `windows.memmap`, `windows.ssdt` ;
- extensions Windows : `windows.malware.suspicious_threads`, `windows.malware.processghosting`, variantes de `psxview` ;
- Linux : `linux.malfind`, `linux.check_modules`, `linux.hidden_modules`, `linux.malware.check_syscall` et plugins de tracing/hook lorsqu'ils sont installés.

Pour chaque résultat, relever PID, adresse, type de mapping, protections, premiers octets et thread associé. Les JIT, protectors et outils de sécurité produisent aussi des régions privées exécutables.

## Étape 7 - Registre et état système

| Windows                             | Usage                                        |
| ----------------------------------- | -------------------------------------------- |
| `windows.registry.hivelist`         | ruches connues                               |
| `windows.registry.hivescan`         | scan de structures de ruches                 |
| `windows.registry.printkey`         | lire une clé ou une valeur                   |
| `windows.registry.userassist`*      | activité UserAssist                          |
| `windows.registry.scheduled_tasks`* | tâches planifiées si plugin disponible       |
| `windows.svcscan`                   | services reconstruits                        |
| `windows.shimcachemem`*             | ShimCache en mémoire selon extension/version |

Linux n'a pas de registre. Les sources mémoire proches sont notamment `linux.envars`, `linux.mountinfo` et les plugins `linux.pagecache.*`.

## Étape 8 - Fichiers et extraction

```bash
vol -f memory.raw windows.filescan
vol -o extracted -f memory.raw windows.dumpfiles --physaddr ADRESSE
```

| Windows | Linux | Usage |
| --- | --- | --- |
| `windows.filescan` / `windows.dumpfiles` | `linux.pagecache.Files` / `linux.pagecache.RecoverFs`* | fichiers présents dans le cache |
| `windows.pedump`* | `linux.elfs`* | images PE/ELF en mémoire |
| `windows.memmap` | `linux.proc.Maps` | mappings d'un processus |
| `windows.modules` / `driverscan` | `linux.module_extract`* | modules noyau |

L'adresse exigée par `dumpfiles` varie avec le plugin et sa version. Utiliser son `-h`, stocker les exports dans un dossier dédié et calculer leur SHA-256.

## Étape 9 - Analyse avancée

À utiliser lorsqu'une hypothèse précise le justifie :

- `windows.vadwalk`, `vadinfo`, `vadregexscan`* : régions virtuelles ;
- `windows.poolscanner` : objets noyau par pool tags ;
- `windows.memmap` : traduction et pages d'un processus ;
- `linux.vmcoreinfo`, `linux.pscallstack`, `linux.vmaregexscan`* : informations noyau, piles ou recherche dans les VMA.

Ces plugins sont plus coûteux et parfois externes. Conserver la version et la provenance de l'extension avec le résultat.

## Symboles Linux - Procédure pratiquée

Volatility a besoin d'une table de symboles correspondant exactement au noyau capturé. La procédure suivante reprend le workflow utilisé dans le lab, sans imposer un chemin interne de `pipx` :

1. Identifier la version avec `banners` et les informations disponibles dans le dump.
2. Récupérer le paquet de debug correspondant à la distribution, la version et le build exacts.
3. Extraire l'image noyau avec symboles.
4. La convertir au format ISF avec `dwarf2json`.

Exemple pour un paquet Debian/Ubuntu déjà téléchargé :

```bash
mkdir symbols-work
cd symbols-work
ar x ../linux-image-debug.deb
tar -xf data.tar.xz

../dwarf2json-linux-amd64 linux \
  --elf usr/lib/debug/boot/vmlinux-VERSION \
  > kernel-VERSION.json
xz kernel-VERSION.json
```

Utiliser ensuite un dossier de symboles explicite :

```bash
mkdir -p ../vol-symbols/linux
mv kernel-VERSION.json.xz ../vol-symbols/linux/
vol -s ../vol-symbols -f ../memory.raw linux.pslist
```

Le nom du paquet, le format de `data.tar.*` et le chemin de `vmlinux` varient. Une image seulement proche peut produire des erreurs ou, pire, des résultats incohérents.

## Limites générales

- une capture n'est pas parfaitement atomique ;
- les pages absentes ou paginées limitent la reconstruction ;
- les plugins changent entre versions et dépôts externes ;
- une absence dans un plugin ne prouve pas l'absence de l'objet ;
- chaque fichier extrait doit être hashé et relié à sa commande d'origine.

Concepts associés : [Mémoire Windows](../../../02-CONCEPTS/dfir/memory-forensics-concepts.md).
