# Imports, IAT et EAT

tags: #concept #binaries #pe #imports

Fiche principale : [Format PE](../pe-format.md).

## Objectif

Comprendre comment un PE appelle des fonctions externes, pourquoi les imports aident au triage, et comment les imports dynamiques peuvent masquer une partie du comportement.

## Imports

Les imports statiques déclarent les DLL et fonctions dont le programme a besoin.

Exemples :

- `KERNEL32.dll` : fichiers, processus, threads, mémoire ;
- `ADVAPI32.dll` : registre, services, sécurité ;
- `USER32.dll` : interface graphique ;
- `WS2_32.dll` : sockets ;
- `WININET.dll` / `WINHTTP.dll` : HTTP et réseau haut niveau.

Les imports ne prouvent pas un comportement, mais ils orientent les hypothèses.

## IAT

L'**Import Address Table** est remplie par le loader avec les adresses réelles des fonctions importées.

Vue simplifiée :

```text
PE annonce : KERNEL32!CreateFileW
Loader charge KERNEL32.dll
Loader résout l'adresse
IAT contient l'adresse réelle
Le programme appelle via l'IAT
```

En reverse, un appel indirect via l'IAT correspond souvent à une API Windows.

## EAT

L'**Export Address Table** appartient au module qui expose des fonctions, typiquement une DLL.

Elle permet à d'autres programmes de résoudre :

- des fonctions par nom ;
- des fonctions par ordinal.

Point d'analyse :

- une DLL suspecte peut exporter peu de fonctions ;
- des exports par ordinal seuls peuvent compliquer la lecture ;
- un nom exporté peut être trompeur.

## Imports dynamiques

Un programme peut charger des fonctions à l'exécution avec :

- `LoadLibraryA/W` ;
- `GetProcAddress` ;
- `LdrLoadDll` ;
- `LdrGetProcedureAddress`.

Usages légitimes :

- charger une fonctionnalité optionnelle ;
- compatibilité entre versions Windows ;
- plugins.

Usages suspects :

- masquer les API sensibles ;
- réduire les imports visibles ;
- résoudre des fonctions après déchiffrement de chaînes ;
- contourner un triage trop rapide.

## API à repérer au triage

- Processus : `CreateProcessW`, `OpenProcess`, `TerminateProcess`.
- Threads : `CreateThread`, `QueueUserAPC`, `WaitForSingleObject`.
- Mémoire : `VirtualAlloc`, `VirtualProtect`, `WriteProcessMemory`.
- Fichiers : `CreateFileW`, `ReadFile`, `WriteFile`, `DeleteFileW`.
- Registre : `RegOpenKeyExW`, `RegSetValueExW`, `RegCreateKeyExW`.
- DLL : `LoadLibraryW`, `GetProcAddress`.
- Réseau : `connect`, `send`, `recv`, `InternetOpenW`, `WinHttpOpen`.

## Test reproductible

1. Compiler un programme qui appelle directement `CreateFileW`.
2. Relever l'import et son appel indirect dans Ghidra.
3. Compiler une variante utilisant `LoadLibraryW` et `GetProcAddress`.
4. Comparer imports, strings et pseudo-code.
5. Poser un breakpoint sur `GetProcAddress` et relever le nom résolu puis l'adresse retournée.

Résultat attendu : distinguer une API déclarée dans l'IAT d'une API obtenue à l'exécution.
