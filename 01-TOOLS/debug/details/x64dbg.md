# x64dbg / x32dbg

tags: #tool #debug #windows #reverse #malware-analysis

Fiche principale : [Debuggers - Choix et méthode](../debuggers.md).

## Objectif

Déboguer un programme Windows en user mode au niveau assembleur. `x32dbg` cible les programmes 32 bits et `x64dbg` les programmes 64 bits.

Pour un binaire inconnu, utiliser une VM isolée et suivre [dynamic-analysis](../../../03-PRACTICE/malware/dynamic-analysis.md).

## Interface

![Interface de x32dbg et vues principales](../../../05-REFERENCES/images/x64dbg-interface.png)

- **CPU** : désassemblage autour de l'instruction courante.
- **Registers** : registres et flags du thread sélectionné.
- **Dump** : octets bruts, chaînes et données autour d'une adresse.
- **Stack** : vue mémoire centrée sur `ESP/RSP`.
- **Memory Map** : modules, heaps et régions avec leurs protections.
- **Call Stack** : chaîne d'appels reconstruite pour le thread courant.
- **Threads** : liste des threads ; changer de thread change registres, pile et call stack.
- **Handles** : objets ouverts par le processus.

Au system breakpoint, `EIP/RIP` se trouve souvent dans `ntdll`, pas encore dans le code du programme. Utiliser le passage à l'entry point du module pour commencer l'analyse de l'exécutable, tout en gardant à l'esprit les callbacks TLS.

## Contrôle de l'exécution

| Action | Raccourci courant | Effet |
| --- | --- | --- |
| poser/retirer un breakpoint logiciel | `F2` | arrêt avant l'instruction |
| exécuter / continuer | `F9` | va au prochain événement ou breakpoint |
| step into | `F7` | exécute une instruction et entre dans un `call` |
| step over | `F8` | passe un `call` sans suivre ses instructions |
| aller à une expression | `Ctrl+G` | par exemple `eip`, `rip` ou une adresse |

Avant d'avancer, noter le thread courant, l'instruction, les arguments et l'état initial. Après l'appel, vérifier la valeur de retour et les buffers de sortie.

## Breakpoints utiles

- **Adresse ou entry point** : atteindre une zone de code précise.
- **API** : s'arrêter sur `CreateFileW`, `VirtualAlloc`, `WriteProcessMemory`, etc.
- **Mémoire/hardware** : détecter lecture, écriture ou exécution d'une adresse, avec des limites matérielles.
- **Exception** : comprendre un crash ou une technique anti-debug.

Pour une API Windows x64, examiner d'abord `RCX`, `RDX`, `R8`, `R9`, puis les arguments sur la pile selon [calling-conventions](../../../02-CONCEPTS/cpu-arch/calling-conventions.md). En x86, tenir compte de la convention d'appel avant d'interpréter la pile.

## Suivre et modifier une valeur

- Clic droit sur une opérande → **Follow in Dump** pour ouvrir la mémoire pointée.
- Double-cliquer sur un registre, flag ou octet permet de modifier l'état pendant le test.
- Modifier `EIP/RIP` change directement la prochaine instruction exécutée.
- **Binary → Edit** modifie les octets ; **Fill with NOPs** neutralise une zone.
- **Patch file** écrit les modifications dans une copie du binaire.

Patcher un saut ou un flag sert à tester une hypothèse, pas à démontrer le comportement original. Conserver le hash et le fichier d'origine, puis documenter chaque modification.

## Workflow minimal

1. Vérifier architecture et hash du fichier.
2. Ouvrir le bon debugger et atteindre l'entry point.
3. Repérer le module principal dans **Memory Map**.
4. Poser un breakpoint sur une fonction ou API liée à l'hypothèse.
5. À l'arrêt, inspecter arguments, call stack et mémoire.
6. Avancer jusqu'au retour et noter résultat et effets de bord.
7. Corréler avec Ghidra, Procmon et les autres traces.

## Pièges

- `EIP/RIP` désigne l'instruction à exécuter à la reprise, pas une preuve que cette instruction appartient au malware : cela peut être du code Windows dans `ntdll.dll`.
- Une call stack peut être incomplète si la pile est altérée, le code optimisé ou les symboles absents.
- Passer directement à l'entry point peut masquer un callback TLS.
- Les breakpoints logiciels modifient le code avec `INT3` et peuvent être détectés.
- Les valeurs visibles appartiennent au thread actuellement sélectionné.
