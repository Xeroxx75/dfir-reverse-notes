# Entry point, CRT et fonction utilisateur

tags: #concept #binaries #pe #reverse

Fiche principale : [Format PE](../pe-format.md).

## Distinction

```text
entry point PE ≠ main
```

`AddressOfEntryPoint` contient une RVA vers le point où le loader transfère l'exécution. Ce code appartient souvent au runtime du compilateur avant d'appeler `main`, `wmain`, `WinMain` ou `wWinMain`.

## Ce qui peut précéder `main`

- mapping des sections et résolution des imports ;
- callbacks TLS ;
- initialisation du CRT et de la sécurité runtime ;
- arguments et environnement ;
- variables globales et constructeurs C++.

Le CRT peut aussi gérer la sortie, les destructeurs et les erreurs. Une fonction proche de l'entry point n'appartient donc pas nécessairement au développeur.

## `main`, `wmain`, `WinMain` et `wWinMain`

| Fonction utilisateur | Cas courant |
| --- | --- |
| `main` | application console avec arguments `char` |
| `wmain` | application console avec arguments wide-char |
| `WinMain` | application Windows GUI |
| `wWinMain` | variante GUI wide-char |

Le subsystem PE, les options du linker et le runtime déterminent le chemin utilisé. Dans un binaire sans symboles, Ghidra peut ne pas retrouver le nom : il faut reconnaître le wrapper du CRT et les arguments préparés.

## Code exécuté avant l'entry point apparent

Les callbacks TLS peuvent effectuer une initialisation légitime propre aux threads, mais aussi un contrôle anti-debug, un déchiffrement, une modification de l'IAT ou une sortie anticipée. Commencer à `main` reste pratique, mais ne suffit pas pour exclure une logique antérieure. Voir [TLS callbacks](tls-callbacks.md).

## Retrouver le code utilisateur

Dans Ghidra :

1. rejoindre `AddressOfEntryPoint` ;
2. distinguer les wrappers et appels de bibliothèque ;
3. suivre les appels qui reçoivent les arguments préparés par le runtime ;
4. comparer strings, logique et références avec le source connu ;
5. renommer seulement après validation.

Dans x64dbg :

1. partir du system breakpoint sans le confondre avec le code du programme ;
2. vérifier les callbacks TLS puis atteindre l'entry point ;
3. relever thread courant, modules et call stack ;
4. suivre les appels du CRT sans entrer dans chaque fonction de bibliothèque ;
5. comparer la première logique reconnaissable avec Ghidra et le source.

## Expérience

Compiler le même programme console en Debug et Release, puis noter :

| Élément | Debug | Release |
| --- | --- | --- |
| entry point | | |
| wrappers avant la fonction utilisateur | | |
| fonction inlinée ou absente | | |
| symboles et pseudo-code | | |

Le résultat attendu est un chemin documenté avec des adresses : entry point PE → runtime → première fonction issue du source.

Voir [loader-overview](../../windows/internals/loader-overview.md), [tls-callbacks](tls-callbacks.md) et [source-to-binary-experiment](../../../03-PRACTICE/malware/source-to-binary-experiment.md).
