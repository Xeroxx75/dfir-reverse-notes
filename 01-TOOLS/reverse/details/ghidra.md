# Ghidra

tags: #tool #reverse #static-analysis #malware-analysis

Fiche principale : [Outils de reverse](../reverse-tools.md).

## Objectif

Ghidra désassemble un binaire et reconstruit un pseudo-code pour aider à comprendre son flux, ses données et ses appels externes. Le décompilateur produit une interprétation : ce n'est ni le code source original ni une preuve suffisante du comportement à l'exécution.

## Interface

![Interface de Ghidra CodeBrowser](../../../05-REFERENCES/images/ghidra-codebrowser-interface.png)

1. **Program Trees** : organisation des blocs et sections du programme.
2. **Symbol Tree** : imports, exports, fonctions, labels, classes et namespaces.
3. **Data Type Manager** : types intégrés, importés ou reconstruits.
4. **Listing** : adresses virtuelles, octets, instructions, opérandes et commentaires.
5. **Decompiler** : pseudo-C synchronisé avec la fonction courante.
6. Barre d'outils : navigation, graphes, mémoire et fonctions d'analyse.

La **Memory Map** permet de comparer noms, plages et permissions des sections avec les en-têtes PE. Le **Function Graph** rend les branches et boucles plus visibles.

## Import et auto-analyse

1. Créer un projet sans partage pour un lab individuel.
2. Importer le fichier sans l'exécuter.
3. Vérifier format, langage et architecture proposés.
4. Lancer l'auto-analyse avec les options par défaut comme point de départ.
5. Contrôler l'ImageBase, l'entry point, les sections et les imports.

Une mauvaise architecture ou base produit un désassemblage incohérent. L'auto-analyse peut aussi manquer une fonction, fusionner du code avec des données ou créer une mauvaise signature.

## Workflow d'analyse

1. Partir de l'entry point, des exports ou d'une fonction reliée à un indice concret.
2. Rechercher strings, imports et ressources intéressants.
3. Ouvrir leurs références croisées avec `X` ou **Show References To**.
4. Comparer Listing, Decompiler et Function Graph.
5. Renommer avec `L`, typer les paramètres et structures, puis commenter.
6. Suivre les appels et données jusqu'à pouvoir formuler une hypothèse testable.
7. Vérifier cette hypothèse dans un debugger ou avec une trace système.

Préfixes prudents : `maybe_`, `decode_`, `handles_`, `unknown_`. Renommer une fonction en `steal_passwords` sur la seule base d'une string transforme trop vite une hypothèse en fait.

## Comprendre le Listing

```text
[adresse virtuelle] [octets/opcode] [mnémonique] [opérandes] [commentaires]
```

Points à vérifier lorsque pseudo-code et assembleur semblent diverger :

- tailles et signes des variables ;
- casts et extensions `MOVZX/MOVSX` ;
- convention d'appel ;
- appels indirects et pointeurs de fonction ;
- flags et sauts conditionnels ;
- zones que Ghidra a classées comme données au lieu de code.

## PE et malware

- distinguer entry point PE, startup CRT et fonction utilisateur ;
- inspecter le TLS Directory et ses callbacks ;
- repérer `LoadLibrary`/`GetProcAddress` et les chaînes résolues au runtime ;
- vérifier les régions à forte entropie ou permissions inhabituelles dans un outil PE ;
- ne pas attendre du pseudo-code utile avant le dépacking d'un binaire packé.

Voir [pe-format](../../../02-CONCEPTS/binaries/pe-format.md), [entrypoint-crt-main](../../../02-CONCEPTS/binaries/pe/entrypoint-crt-main.md), [tls-callbacks](../../../02-CONCEPTS/binaries/pe/tls-callbacks.md) et [static-analysis](../../../03-PRACTICE/malware/static-analysis.md).

## Limites

- Ghidra n'observe pas le chemin réellement pris pendant une exécution.
- Les noms `FUN_*`, `DAT_*` et types `undefined*` sont des propositions temporaires.
- L'absence d'import ne signifie pas l'absence de capacité : résolution dynamique, syscall direct ou code embarqué sont possibles.
- Le debugger de Ghidra existe, mais x64dbg ou WinDbg peuvent être plus pratiques selon la cible Windows et le type d'analyse.
