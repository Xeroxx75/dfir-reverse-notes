# GDB - GNU Debugger

tags: #tool #debug #linux #reverse

Fiche principale : [Debuggers - Choix et méthode](../debuggers.md).

## Objectif

GDB débogue un exécutable, un processus ou un core dump Linux. Il permet de suivre le flux, d'inspecter registres et mémoire, puis de modifier temporairement l'état pour tester une hypothèse.

## Lancer le programme

| Commande | Effet |
| --- | --- |
| `gdb ./programme` | charger l'exécutable |
| `run ARGUMENTS` ou `r` | lancer depuis le début |
| `start` | lancer et s'arrêter au début de `main` si GDB peut le localiser |
| `attach PID` | attacher un processus existant, avec les permissions nécessaires |
| `core-file core` | charger un core dump avec l'exécutable correspondant |

Pour un binaire sans symboles, `starti` permet de s'arrêter à la première instruction exécutée.

## Breakpoints

```gdb
break main
break *0x401000
break fichier.c:42
info breakpoints
disable 2
enable 2
delete 2
```

- une adresse absolue peut varier avec PIE/ASLR ; vérifier le mapping réel ;
- `tbreak` crée un breakpoint supprimé après le premier arrêt ;
- `watch expression` s'arrête lorsque la valeur écrite change, selon les ressources matérielles disponibles.

## Contrôler l'exécution

| Commande | Niveau | Comportement |
| --- | --- | --- |
| `step` / `s` | source | avance d'une ligne et entre dans les fonctions |
| `next` / `n` | source | avance d'une ligne sans suivre les appels |
| `stepi` / `si` | instruction | exécute une instruction et entre dans un `call` |
| `nexti` / `ni` | instruction | exécute une instruction sans suivre le `call` |
| `continue` / `c` | exécution | reprend jusqu'au prochain arrêt |
| `finish` | fonction | continue jusqu'au retour de la fonction courante |
| `until` | source/flux | continue jusqu'à une ligne ou jusqu'à la sortie de la boucle courante |

## Registres

```gdb
info registers
info registers rax rsp rip eflags
print/x $rip
```

Dans un debugger arrêté, `RIP/EIP` désigne la prochaine instruction à exécuter. `RSP/ESP` pointe vers le sommet de pile et `RAX/EAX` porte souvent la valeur de retour.

Sur Linux x64 System V, les six premiers arguments entiers ou pointeurs utilisent `RDI`, `RSI`, `RDX`, `RCX`, `R8`, `R9`. Voir [Conventions d'appel](../../../02-CONCEPTS/cpu-arch/calling-conventions.md).

## Examiner la mémoire

La forme générale est `x/<nombre><format><taille> adresse`.

| Commande | Résultat |
| --- | --- |
| `x/i $rip` | instruction courante |
| `x/10i $rip` | dix instructions |
| `x/s ADRESSE` | chaîne terminée par NUL |
| `x/16bx ADRESSE` | seize octets en hexadécimal |
| `x/4wx ADRESSE` | quatre valeurs de 4 octets |
| `x/4gx ADRESSE` | quatre valeurs de 8 octets |
| `x/16gx $rsp` | contenu de pile x64 |

`x/wx` lit une valeur de 4 octets et `x/gx` une valeur de 8 octets. Le terme GDB *word* dans ce format ne correspond pas toujours au `WORD` Windows de 2 octets.

## Pile, frames et variables

```gdb
backtrace
frame 2
info frame
info args
info locals
```

`info args` et `info locals` nécessitent des informations de debug exploitables. Dans un binaire optimisé, variables et frames peuvent être absents ou reconstruits imparfaitement.

## Désassemblage et mappings

```gdb
disassemble /r fonction
info proc mappings
maintenance info sections
```

`disassemble /r` affiche instructions et octets bruts. `info proc mappings` permet de relier une adresse au binaire, à une bibliothèque, au heap ou à la stack.

## Modifier l'état pour tester

```gdb
set $rax = 0
set $rip = 0x402000
set *(int *)$rsp = 123
set {unsigned char}0x401000 = 0x90
```

Modifier `RIP`, un flag ou la mémoire change le chemin observé. Noter l'état initial et la modification : ce test ne décrit plus le comportement original.

## TUI et extensions

| Commande | Vue |
| --- | --- |
| `layout asm` | assembleur |
| `layout regs` | registres |
| `layout split` | source, assembleur et console |
| `Ctrl+X A` | activer ou quitter la TUI |

GEF, pwndbg et PEDA ajoutent leurs propres commandes et vues. Par exemple, `vmmap` ou les commandes de heap ne font pas partie du GDB standard ; leur syntaxe dépend de l'extension installée.

## Workflow minimal

1. Identifier architecture, PIE et symboles disponibles.
2. Poser un breakpoint lié à l'hypothèse.
3. À l'arrêt, relever thread, arguments, pile et instruction.
4. Avancer jusqu'au retour et vérifier résultat et mémoire de sortie.
5. Corréler avec le désassemblage et les effets système.
