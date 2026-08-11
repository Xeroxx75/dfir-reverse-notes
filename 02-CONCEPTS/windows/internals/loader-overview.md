# Loader Windows - Vue d'ensemble

tags: #concept #windows #loader #reverse

## Rôle

Le loader transforme un PE sur disque en image exécutable dans un processus. Il intervient avant le runtime C/C++ et la fonction utilisateur.

```text
création processus/thread initial
→ mapping de l'image et des DLL
→ relocations et imports
→ initialisations et callbacks TLS
→ entry point PE
→ CRT éventuel
→ main / WinMain
```

## Étapes utiles en reverse

| Étape | Ce qu'il faut relier |
| --- | --- |
| création | parent, commande, environnement, token et thread initial |
| mapping | `ImageBase`, sections, permissions et ASLR |
| DLL/imports | modules chargés et adresses écrites dans l'IAT |
| relocations | base préférée, base réelle et fixups disponibles |
| TLS | callbacks pouvant s'exécuter avant l'entry point |
| transfert | entry point PE, wrappers du CRT, puis code utilisateur |

Les offsets fichier, RVA et adresses virtuelles ne sont pas interchangeables. Voir [pe-format](../../binaries/pe-format.md).

## Création du processus et du thread initial

Windows crée l'objet processus, son espace virtuel et un premier thread. Pour comprendre le contexte d'exécution, relever le parent, la ligne de commande, l'environnement, le répertoire courant, le token et le thread initial.

Le processus porte les ressources ; le thread porte l'état immédiatement exécuté. Cette distinction est développée dans [Windows Internals](../windows-internals.md).

## Mapping de l'image

Le loader utilise les en-têtes PE pour réserver l'espace, mapper les sections et appliquer leurs protections. `ImageBase`, `SizeOfImage`, alignements et caractéristiques des sections influencent le résultat.

Les octets sur disque et la représentation mémoire peuvent différer : zones non initialisées, alignement, relocations, pages modifiées ou code restauré par un packer.

## DLL, imports et relocations

Le loader mappe les DLL requises et écrit dans l'IAT les adresses des imports résolus. Les appels ultérieurs à `LoadLibrary` et `GetProcAddress` appartiennent au programme et peuvent révéler des capacités absentes de la table d'imports statique.

Si l'image n'est pas chargée à sa base préférée, le loader applique les fixups disponibles. Vérifier la présence des relocations, l'ASLR déclaré et la différence entre base préférée et base réelle. Voir [Imports, IAT et EAT](../../binaries/pe/imports-iat-eat.md).

## Observation minimale

Dans un parser PE ou Ghidra, relever l'entry point, les imports, relocations et le TLS Directory. Dans x64dbg :

1. noter les modules au system breakpoint ;
2. atteindre l'entry point du module principal ;
3. vérifier si un callback TLS a déjà exécuté du code ;
4. suivre les appels jusqu'à une fonction reconnaissable du source ;
5. classer le code rencontré : loader système, CRT ou programme.

Un packer remplace souvent le chemin visible par un stub qui restaure code et imports avant de transférer l'exécution. Voir [packing-and-anti-analysis](../../binaries/pe/packing-and-anti-analysis.md).

## Limites

Le schéma est volontairement simplifié : l'ordre détaillé dépend du type de module, de la version de Windows et du mode de création. Le debugger montre les effets dans le processus, pas nécessairement toutes les opérations internes du noyau.
