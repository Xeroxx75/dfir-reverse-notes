# Mémoire Windows - Concepts pour le reverse et le DFIR

tags: #concept #dfir #memory #windows #reverse

## Objectif

Relier les adresses vues dans un debugger à ce qui peut être retrouvé dans une capture mémoire. Cette fiche traite surtout de la mémoire virtuelle d'un processus Windows ; le workflow d'investigation est dans [memory-triage](../../03-PRACTICE/forensics/memory-triage.md).

## Mémoire virtuelle et mémoire physique

Chaque processus manipule un espace d'adressage **virtuel** privé. Les tables de pages, gérées par le système avec l'aide de la MMU, traduisent ces adresses vers des pages physiques, le fichier d'échange ou aucune page valide.

Conséquences :

- une même adresse virtuelle peut désigner des données différentes dans deux processus ;
- une zone réservée ne consomme pas nécessairement immédiatement de RAM ;
- une page peut être présente, paginée, partagée ou non mappée ;
- une capture mémoire n'est pas une photographie parfaitement atomique du système.

## Espace d'adressage 32 et 64 bits

![Comparaison simplifiée des espaces virtuels 32 et 64 bits](../../05-REFERENCES/images/windows-virtual-address-space.png)

Le schéma illustre une configuration historique simplifiée. Un processus 32 bits dispose d'au plus 4 Gio d'adresses théoriques, traditionnellement partagées entre espace utilisateur et système. La répartition réelle dépend de la version de Windows, du démarrage, du type d'exécutable et de WOW64.

Sur Windows 64 bits, l'espace virtuel théorique est bien plus grand, mais toutes les adresses 64 bits ne sont pas implémentées ou mappables. Les limites ont aussi évolué selon les versions de Windows : les valeurs `128 TB` du schéma ne sont donc pas universelles.

- `increaseuserva` modifie, sur certaines configurations 32 bits, la frontière user/kernel. C'est un mécanisme historique, pas un moyen d'augmenter la RAM physique.
- **AWE** permet à un processus 32 bits autorisé de mapper successivement des fenêtres de mémoire physique dans son espace virtuel. Il ne supprime pas la limite d'adressage virtuel simultané.

## Organisation typique d'un processus

```text
Espace virtuel du processus
├── image PE principale (.text, .data, .rdata, ...)
├── DLL mappées
├── heaps
├── stack du thread principal
├── stacks des autres threads
├── régions allouées dynamiquement
├── fichiers et sections mappés
└── PEB, TEB et structures associées
```

- Le **code** est généralement dans des pages exécutables issues d'une image mappée.
- Les **variables globales** viennent souvent des sections de l'image.
- Le **heap** sert aux allocations dynamiques et peut contenir configuration, buffers et objets.
- Chaque **thread** possède sa propre stack et son TEB, tout en partageant le reste de l'espace du processus.

## État et protections des pages

Une région peut être `MEM_RESERVE`, `MEM_COMMIT` ou libre. Les protections courantes combinent lecture, écriture et exécution : `PAGE_READONLY`, `PAGE_READWRITE`, `PAGE_EXECUTE_READ`, etc.

À investiguer :

- région privée exécutable qui ne correspond à aucun module ;
- page passée de `RW` à `RX` après écriture ;
- zone `RWX` ;
- thread dont l'adresse de départ se trouve dans une région privée ;
- différence entre l'image sur disque et ses pages exécutables en mémoire ;
- module absent des listes normales du loader mais présent dans les mappings.

Aucun indice ne suffit seul. Les JIT, runtimes, logiciels protégés et outils de sécurité créent aussi des zones exécutables dynamiques.

## Ce que la mémoire peut révéler

- processus et threads actifs ou récemment terminés selon les structures restantes ;
- lignes de commande, variables d'environnement et modules chargés ;
- handles, sockets et objets noyau ;
- code décompressé ou déchiffré uniquement à l'exécution ;
- injections, hollowing et hooks potentiels ;
- clés, configurations, chaînes et payloads présents au moment de l'acquisition.

La mémoire ne prouve pas automatiquement l'origine ni l'intention. Il faut corréler avec le disque, les journaux, le réseau et la chronologie.

## VAD et heuristiques d'injection

Un **VAD** (*Virtual Address Descriptor*) décrit une plage de l'espace virtuel
d'un processus : adresse de début et de fin, type de mapping, état des pages et
protections. Dans Volatility, `windows.vadinfo` permet de cartographier ces
plages et `windows.malfind` recherche des combinaisons typiques d'injection,
notamment une mémoire privée exécutable accompagnée d'un aperçu de code.

Une région `PAGE_EXECUTE_READWRITE`, `PrivateMemory = 1` ou sans module associé
est un indice utile pour sélectionner un processus, pas une preuve autonome. Un
JIT, un protector, un outil de sécurité ou une application légitime peuvent
produire le même motif. Pour confirmer l'hypothèse, relier la région à un thread,
à son point de départ, à un module ou fichier sur disque, puis examiner les
octets et le désassemblage. Documenter le PID, l'adresse, la taille, la
protection, la commande Volatility et le hash de tout export.

## Examiner une région suspecte

1. Identifier si elle appartient à une image, un fichier mappé ou une allocation privée avec la carte VAD.
2. Relever protections, taille et contenu ; une région `RWX` est un indice, pas une conclusion.
3. Chercher les threads dont l'adresse de départ ou la pile pointe dans cette région.
4. Comparer le module ou les pages exécutables avec le fichier sur disque.
5. Corréler avec ligne de commande, handles, connexions et télémétrie de l'hôte.

Documenter l'adresse, le PID, l'outil et la commande afin que l'observation soit reproductible.
