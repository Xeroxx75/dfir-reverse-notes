# Windows Internals

tags: #concept #windows #internals

## Objectif

Construire une carte mentale minimale de Windows utile au reverse et au DFIR. Cette note n'est pas un cours complet d'internals : elle sert à relier processus, threads, mémoire, objets, registre, loader et traces.

## Processus et threads

Un processus regroupe les ressources. Un thread porte l'exécution.

Un processus regroupe notamment :

| Composant | Rôle |
| --- | --- |
| Espace d'adressage virtuel privé | Adresses utilisables par le processus |
| Image exécutable et DLL | Code et données mappés |
| Handles | Références vers des objets Windows |
| Token d'accès | Identité, groupes et privilèges |
| PID | Identifiant du processus, réutilisable après sa terminaison |
| Threads | Unités réellement planifiées |

Chaque thread possède ses registres, son instruction courante, sa pile et son TEB, mais partage le code, les heaps et les handles du processus. Le debugger affiche toujours l'état du thread sélectionné : changer de thread change `RIP/EIP`, la pile et la call stack.

Le thread initial traverse le loader et le runtime avant la fonction utilisateur. Des threads secondaires peuvent venir du programme, d'une DLL, d'un pool ou du runtime. Pour attribuer leur rôle, examiner leur adresse de départ, leur call stack et leurs interactions plutôt que leur simple présence.

Dans un programme C/C++, `_beginthreadex` initialise les données attendues par le runtime C, alors que `CreateThread` appelle directement l'API Windows. Ce choix compte surtout lorsque la fonction utilise le CRT.

Le PEB (*Process Environment Block*) expose en user mode des informations sur le processus, le loader, les modules et les paramètres du processus. Le TEB (*Thread Environment Block*) contient des informations propres à chaque thread, dont l'accès au TLS. Un malware peut les parcourir ou en altérer certains champs ; les valeurs visibles doivent donc être corrélées avec d'autres sources.

## Espace mémoire virtuel

Chaque processus voit son propre espace d'adressage virtuel. Windows mappe dans cet espace :

- l'image principale ;
- les DLL ;
- les heaps ;
- les stacks des threads ;
- des zones allouées dynamiquement ;
- des fichiers mappés.

En reverse, les adresses vues dans Ghidra et les adresses vues à l'exécution doivent être corrélées avec l'ImageBase, l'ASLR et les RVA.

Voir [memory-forensics-concepts](../dfir/memory-forensics-concepts.md) pour les pages, protections, heaps, stacks et limites 32/64 bits.

## User mode, kernel mode et appels système

![Chemin simplifié d'une application vers le noyau](../../05-REFERENCES/images/windows-user-kernel-syscall.png)

Une application s'exécute normalement en **user mode**, isolée du noyau et des autres processus. Le **kernel mode** peut accéder au matériel et à l'espace système partagé ; un défaut dans ce mode peut affecter toute la machine.

```text
Application
→ API de haut niveau éventuelle
→ API Win32 / Native API
→ appel système si une opération noyau est nécessaire
→ noyau et drivers
```

Une API Windows ne provoque pas systématiquement un changement de mode : certaines fonctions restent entièrement en user mode. Lorsqu'un service du noyau est requis, le chemin passe habituellement par une fonction de `ntdll.dll`, puis une instruction de transition système.

Les programmes .NET, Java, Python ou JavaScript ajoutent un runtime, une VM ou un interpréteur. Cette couche ne les isole pas complètement de Windows : elle finit elle aussi par appeler des bibliothèques et services du système.

## Token et niveaux d'intégrité

Le token d'accès porte l'identité, les groupes, les privilèges et un niveau d'intégrité. Le contrôle d'intégrité obligatoire empêche notamment un processus de faible intégrité d'écrire vers certains objets d'intégrité supérieure.

| Niveau courant | Exemple typique |
| --- | --- |
| Low | processus sandboxé |
| Medium | application utilisateur standard |
| High | processus élevé après validation UAC |
| System | services exécutés sous `LocalSystem` |

`SYSTEM` désigne ici un contexte de sécurité user mode très privilégié, pas « le noyau ». Les droits réels dépendent aussi des ACL, privilèges, groupes, jetons restreints et mécanismes de protection du processus.

## Handles et objets

Windows expose beaucoup de ressources via des handles :

- fichiers ;
- clés registre ;
- processus ;
- threads ;
- events ;
- mutex ;
- pipes ;
- sockets selon les couches utilisées.

En DFIR, les handles aident à comprendre ce qu'un processus manipule. En reverse, les API qui créent ou ouvrent ces handles donnent des indices de comportement.

## DLL et liaison dynamique

Une DLL contient du code et des données partageables par plusieurs programmes. Elle peut exporter des fonctions et posséder un point d'entrée `DllMain`, mais ce dernier n'est pas l'équivalent général de `main` : il est appelé par le loader pour certains événements et son usage est fortement contraint par le loader lock.

- **Liaison au chargement** : les imports sont déclarés dans le PE et résolus par le loader. Un fichier `.lib` d'import et des déclarations sont souvent utilisés à la compilation ; le header seul n'est pas une obligation du format.
- **Liaison à l'exécution** : le programme appelle typiquement `LoadLibrary` puis `GetProcAddress` et doit gérer les erreurs.

Voir [imports-iat-eat](../binaries/pe/imports-iat-eat.md).

## Séquences d'API à interpréter

Une API n'est pas malveillante seule. Le contexte, les paramètres et l'enchaînement donnent du sens.

| Hypothèse | API fréquemment corrélées |
| --- | --- |
| Injection de thread distant | `OpenProcess` → `VirtualAllocEx` → `WriteProcessMemory` → `CreateRemoteThread` |
| Keylogging | `SetWindowsHookEx`, `GetAsyncKeyState`, `GetKeyboardState` |
| Téléchargement HTTP | famille WinHTTP ou WinINet, puis écriture/exécution éventuelle |
| Résolution dynamique | `LoadLibrary` → `GetProcAddress` |
| Anti-debug | `IsDebuggerPresent`, `CheckRemoteDebuggerPresent`, certaines classes de `NtQueryInformationProcess` |

Une allocation RWX ou un appel à `WriteProcessMemory` est un indice, pas une preuve. Pour l'injection, vérifier le processus cible, les droits demandés, les octets écrits, l'adresse de départ du thread et les traces mémoire.

## Registre

Le registre stocke de la configuration système, utilisateur et applicative.

`HKLM` expose principalement la configuration machine et `HKCU` la vue de l'utilisateur courant. Les données persistantes résident dans des ruches comme SYSTEM, SOFTWARE, SAM, SECURITY et `NTUSER.DAT`.

En reverse, relever la ruche, le chemin, le nom et le type de la valeur passée aux API `Reg*`. En forensic, le `LastWrite` appartient à la clé et ne désigne ni automatiquement une valeur précise ni l'auteur de la modification. Voir [windows-artifacts](../../03-PRACTICE/forensics/windows-artifacts.md).

## Loader

Le loader Windows transforme un PE sur disque en image exécutable en mémoire.

Il gère notamment :

- mapping des sections ;
- chargement des DLL ;
- résolution des imports ;
- relocations ;
- TLS ;
- transfert vers l'entry point.

Voir [loader-overview](internals/loader-overview.md), [pe-format](../binaries/pe-format.md), [entrypoint-crt-main](../binaries/pe/entrypoint-crt-main.md) et [tls-callbacks](../binaries/pe/tls-callbacks.md).

## Traces utiles en DFIR

À relier selon les cas :

- Event Logs ;
- Sysmon ;
- Prefetch ;
- Amcache ;
- ShimCache ;
- SRUM ;
- USN Journal ;
- MFT ;
- registre utilisateur ;
- artefacts navigateur.

La logique reverse aide à expliquer ce qu'un binaire peut faire. Les traces DFIR aident à prouver ce qu'il a probablement fait sur une machine.

## Techniques d'abus à distinguer

- **DLL search-order hijacking** : une DLL portant le nom attendu est placée dans un emplacement recherché avant la DLL légitime.
- **DLL side-loading** : un exécutable légitime, souvent signé, charge une DLL contrôlée par l'attaquant placée à proximité.
- **DLL injection** : un processus force le chargement d'une DLL dans un autre processus.
- **Process hollowing** : une image légitime est créée suspendue puis son contenu exécutable est remplacé ou redirigé avant la reprise.
- **Process argument spoofing** : les arguments observés sont rendus incohérents avec ceux réellement utilisés. Cette technique ne se confond pas avec toute altération du PEB ni avec le process masquerading au sens large.

Ces noms décrivent des familles de comportements. L'implémentation exacte varie et doit être confirmée par la mémoire, la télémétrie et le flux d'exécution.
