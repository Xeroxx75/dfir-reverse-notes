# Format PE

tags: #concept #windows #pe

## Objectif

Avoir une carte mentale d'un exécutable Windows avant de lire le pseudo-code dans Ghidra. Le but est de comprendre ce que le fichier annonce : architecture, sections, imports, entry point, ressources, relocations, TLS et indices de packing.

## Vue d'ensemble

PE signifie **Portable Executable**. C'est le format utilisé par Windows pour les exécutables, DLL, drivers et certains objets liés.

Un PE contient :

- des en-têtes qui décrivent le fichier ;
- des sections contenant code, données, ressources et métadonnées ;
- des répertoires de données utilisés par le loader ;
- des informations nécessaires au mapping mémoire.

Vue simplifiée :

![Organisation simplifiée d'un fichier PE](../../05-REFERENCES/images/pe-file-layout.png)

```text
DOS Header
DOS Stub
PE Header / COFF Header
Optional Header
Section Headers
Sections brutes sur disque
```

## DOS Header

Le DOS Header commence par la signature `MZ`.

Champ important :

- `e_lfanew` : offset vers la signature PE moderne (`PE\0\0`).

Le DOS Header (`IMAGE_DOS_HEADER`) fait 64 octets dans le format standard. Il est généralement suivi d'un DOS stub, souvent associé au message `This program cannot be run in DOS mode`. Le stub est historique et n'est pas exécuté par le loader PE Windows moderne.

Point d'analyse :

- si `MZ` ou `PE\0\0` manque, le fichier n'est peut-être pas un PE valide ;
- certains packers ou corruptions jouent avec les en-têtes pour perturber les outils.

## PE Header

Le PE Header contient notamment le **COFF File Header**.

Champs utiles :

- machine cible : x86, x64, ARM ;
- nombre de sections ;
- timestamp de compilation déclaré ;
- caractéristiques : exécutable, DLL, stripped, etc.

Attention : le timestamp peut être faux ou modifié.

La signature `PE\0\0` identifie le format PE. Elle ne se trouve pas dans le COFF Header lui-même et ne sert pas à distinguer PE, ELF et Mach-O après leur chargement : chaque format possède sa propre structure de fichier.

## Optional Header

Malgré son nom, l'Optional Header est essentiel pour un exécutable.

Champs importants :

- `Magic` : `0x10b` pour PE32 et `0x20b` pour PE32+ ;

- `AddressOfEntryPoint` : RVA du point d'entrée ;
- `ImageBase` : base préférée en mémoire ;
- `SectionAlignment` et `FileAlignment` ;
- `Subsystem` : console, GUI, driver ;
- `SizeOfImage` ;
- `DllCharacteristics` : ASLR, NX, Control Flow Guard, etc. ;
- `Data Directories` : imports, exports, ressources, relocations, TLS.

`BaseOfCode` est une RVA. `BaseOfData` existe dans PE32 mais pas dans PE32+.

## Table des sections

Chaque entrée `IMAGE_SECTION_HEADER` relie une section sur disque à sa représentation virtuelle.

| Champ | Interprétation |
| --- | --- |
| `VirtualAddress` | RVA de début une fois l'image mappée |
| `VirtualSize` | taille utile en mémoire |
| `PointerToRawData` | offset du contenu dans le fichier |
| `SizeOfRawData` | taille stockée sur disque, alignée selon `FileAlignment` |
| `Characteristics` | type et permissions déclarées |

Les permissions observées à l'exécution viennent du mapping effectué par le loader ; elles doivent être vérifiées dans le debugger, surtout pour un fichier protégé ou auto-modifiant.

## Sections principales

Les noms de sections sont des conventions, pas une garantie. Un binaire peut renommer ses sections.

### `.text`

Contient généralement le code exécutable.

À vérifier :

- permission exécution ;
- taille sur disque vs taille en mémoire ;
- entropie ;
- entry point dans cette section ou ailleurs.

### `.data`

Contient souvent des données initialisées modifiables.

Exemples :

- variables globales ;
- pointeurs ;
- buffers initialisés.

Les données non initialisées sont souvent rattachées à `.data` ou à une section de type `.bss` selon la chaîne de compilation. `.ndata` n'est pas un nom standard à attendre systématiquement.

### `.rdata`

Contient souvent des données en lecture seule.

Exemples :

- chaînes constantes ;
- tables ;
- informations RTTI ;
- imports selon le compilateur et le linker.

### `.rsrc`

Contient les ressources Windows.

Exemples :

- icônes ;
- manifest ;
- boîtes de dialogue ;
- version info ;
- payload embarqué dans certains programmes.

### `.reloc`

Contient les informations de relocation. Elles permettent au loader de corriger des adresses si l'image n'est pas chargée à son `ImageBase` préféré.

## Entry Point

L'entry point est l'adresse où le loader transfère l'exécution après ses initialisations.

À ne pas confondre avec :

- `main` ;
- `WinMain` ;
- une fonction intéressante trouvée via les strings ;
- un callback TLS exécuté avant.

Voir [entrypoint-crt-main](pe/entrypoint-crt-main.md).

## Imports et IAT

Les imports statiques annoncent des DLL et fonctions utilisées par le programme. La **Import Address Table** est remplie par le loader avec les adresses réelles des API.

À repérer :

- API fichiers : `CreateFile`, `WriteFile`, `DeleteFile` ;
- API registre : `RegOpenKeyEx`, `RegSetValueEx` ;
- API processus/thread : `CreateProcess`, `CreateThread`, `OpenProcess` ;
- API mémoire : `VirtualAlloc`, `VirtualProtect`, `WriteProcessMemory` ;
- API réseau : `WinInet`, `WinHTTP`, `WS2_32`.

Voir [imports-iat-eat](pe/imports-iat-eat.md).

## Exports

Les exports concernent surtout les DLL. Ils définissent les fonctions exposées à d'autres modules.

À vérifier :

- noms exportés ;
- exports par ordinal ;
- fonctions suspectes ou incohérentes avec le nom de la DLL.

## Ressources

La section ressources peut contenir des éléments légitimes ou des données cachées.

À inspecter :

- manifest ;
- version info ;
- icône ;
- ressources de grande taille ;
- blob chiffré ou compressé ;
- second exécutable embarqué.

## Relocations

Les relocations servent à adapter les adresses absolues lorsque l'image est chargée ailleurs que prévu.

Point reverse :

- absence de `.reloc` peut limiter l'ASLR ;
- certaines protections modifient ou suppriment des informations pour compliquer l'analyse.

Le loader calcule le delta entre la base préférée et la base réelle, puis corrige les emplacements décrits par la table de relocations. Celle-ci ne contient pas simplement toutes les adresses « en dur » : elle décrit les fixups que le linker a produits pour le loader.

## Offset fichier, RVA et VA

```text
VA = base de chargement réelle + RVA
```

Pour une RVA située dans une section :

```text
offset fichier ≈ PointerToRawData + (RVA - VirtualAddress)
```

Cette conversion n'est valide que si la RVA correspond à des octets réellement présents dans cette section sur disque. Une zone virtuelle non initialisée peut ne pas avoir d'équivalent brut.

## TLS Directory

Le TLS Directory peut référencer des callbacks TLS. Ces fonctions peuvent s'exécuter avant le point d'entrée classique.

À vérifier systématiquement :

- présence d'un TLS Directory ;
- tableau `AddressOfCallbacks` ;
- fonctions référencées ;
- effets avant `main`.

Voir [tls-callbacks](pe/tls-callbacks.md).

## Indices de packing

Indices possibles :

- peu d'imports statiques ;
- entropie élevée ;
- sections avec noms inhabituels ;
- section exécutable et writable ;
- entry point dans une section non standard ;
- grande différence entre taille brute et taille virtuelle ;
- strings très pauvres ;
- présence de sections `UPX0`, `UPX1` ou noms typiques d'un packer.

Un indice ne suffit pas. Il faut corréler structure PE, strings, imports et comportement dynamique.

## Lecture rapide dans un outil PE

1. Confirmer type, architecture et hash.
2. Relever `ImageBase`, `AddressOfEntryPoint`, subsystem et protections.
3. Comparer tailles, permissions et entropie des sections.
4. Inspecter imports, ressources, TLS, relocations et signature.
5. Noter les anomalies comme hypothèses, puis les vérifier dans Ghidra ou dynamiquement.

Pour comparer Debug et Release, compiler le même source avec les options consignées, puis relever dans un tableau taille, sections, imports, symboles, entry point et chemin vers la fonction utilisateur. Utiliser [source-to-binary-experiment](../../03-PRACTICE/malware/source-to-binary-experiment.md).
