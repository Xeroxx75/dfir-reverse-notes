# TLS Callbacks

tags: #concept #binaries #pe #tls

Fiche principale : [Format PE](../pe-format.md).

## Objectif

Comprendre le mécanisme TLS dans un PE et savoir pourquoi les callbacks TLS doivent être vérifiés avant de conclure que la logique commence à `main`.

## Définition du TLS

TLS signifie **Thread Local Storage**. C'est un mécanisme qui permet d'associer des données à un thread plutôt qu'à tout le processus.

Chaque thread peut ainsi avoir sa propre copie ou son propre pointeur vers certaines données.

## Rôle légitime

Le TLS sert notamment à :

- stocker un état propre à un thread ;
- initialiser ou nettoyer des données lors de la création ou terminaison d'un thread ;
- permettre à une bibliothèque de fonctionner correctement en environnement multithread.

Le mécanisme n'est pas suspect par défaut.

## Où trouver les callbacks dans le PE

Dans un PE, l'Optional Header contient des Data Directories. L'un d'eux pointe vers le **TLS Directory**.

Le TLS Directory peut contenir un champ pointant vers un tableau de callbacks.

À inspecter :

- Data Directory TLS ;
- structure TLS ;
- `AddressOfCallbacks` ;
- liste des fonctions référencées ;
- section contenant ces fonctions.

Outils utiles :

- PE-bear ;
- CFF Explorer ;
- Detect It Easy ;
- Ghidra ;
- x64dbg.

## Ordre d'exécution

Les callbacks TLS peuvent être appelés pendant l'initialisation, avant que l'exécution n'arrive au point d'entrée utilisateur.

Vue simplifiée :

```text
Mapping du PE
Résolution des imports
Initialisations du loader
Callbacks TLS éventuels
Entry point PE
CRT
main / WinMain
```

Le détail exact dépend du type de chargement, du module et du contexte, mais l'idée importante pour l'analyste reste la même : du code peut s'exécuter avant `main`.

## Pourquoi les analystes doivent les vérifier

Un malware ou un crackme peut utiliser un callback TLS pour :

- détecter un débogueur ;
- vérifier le nom du processus ;
- modifier des permissions mémoire ;
- déchiffrer une zone de code ;
- patcher des imports ;
- créer un thread ;
- terminer le processus avant que l'analyste n'atteigne `main`.

Erreur classique :

```text
Aller directement à main, ne rien voir de suspect, conclure trop vite.
```

## Limites et précautions

- La présence de TLS n'est pas une preuve de malveillance.
- Certains compilateurs ou bibliothèques peuvent générer du TLS légitime.
- Un outil peut mal parser un PE abîmé ou protégé.
- Il faut corréler TLS, entry point, imports, strings et comportement dynamique.

## Vérification pratique

1. Repérer `AddressOfCallbacks` dans PE-bear ou un outil équivalent.
2. Ouvrir chaque adresse dans Ghidra et relever les références et effets supposés.
3. Dans x64dbg, placer un breakpoint sur l'adresse virtuelle correspondante avant de continuer depuis le system breakpoint.
4. Noter la raison d'appel TLS si elle est identifiable : attachement/détachement du processus ou d'un thread.
5. Comparer les effets avant et après le callback.

La création d'un thread peut déclencher les notifications TLS prévues par le module ; elle ne signifie pas que le callback est malveillant.
