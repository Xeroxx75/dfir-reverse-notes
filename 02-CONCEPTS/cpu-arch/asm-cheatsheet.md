# Assembleur x86/x64 - Cheatsheet

tags: #concept #assembly #cheatsheet #reverse #x86 #x64

## Périmètre

Cette fiche utilise la syntaxe Intel : `instruction destination, source`. Elle couvre les motifs utiles pour lire un binaire dans Ghidra ou un debugger, pas toutes les instructions x86.

## Lire une instruction

```nasm
mov eax, dword ptr [ebx + esi*4 + 8]
```

- `eax` est la destination ;
- `dword ptr` impose une lecture de 4 octets ;
- les crochets indiquent un accès à la mémoire à l'adresse calculée ;
- sans crochets, une valeur est utilisée directement.

`lea` est l'exception importante : `lea eax, [ebx + esi*4 + 8]` calcule l'adresse, sans lire la mémoire.

Une instruction `mov` ordinaire ne copie pas directement de mémoire à mémoire. Il faut passer par un registre :

```nasm
mov eax, [adresse_source]
mov [adresse_destination], eax
```

## Tailles usuelles

| Nom | Taille | Exemple |
| --- | ---: | --- |
| `byte` | 1 octet | `byte ptr [eax]` |
| `word` | 2 octets | `word ptr [eax]` |
| `dword` | 4 octets | `dword ptr [eax]` |
| `qword` | 8 octets | `qword ptr [rax]` |

x86/x64 stocke les entiers multi-octets en little-endian. La valeur `0x12345678` apparaît en mémoire sous la forme `78 56 34 12`.

## Transfert de données

| Instruction | Effet utile |
| --- | --- |
| `mov eax, ebx` | copie `ebx` dans `eax` |
| `mov eax, [ebx]` | lit 4 octets à l'adresse contenue dans `ebx` |
| `mov [ebx], eax` | écrit 4 octets en mémoire |
| `lea eax, [ebx+4]` | calcule `ebx + 4`, sans accès mémoire |
| `movzx eax, byte ptr [ebx]` | étend avec des zéros |
| `movsx eax, byte ptr [ebx]` | étend en conservant le signe |
| `xchg eax, ebx` | échange les deux valeurs |

## Arithmétique

| Instruction | Effet |
| --- | --- |
| `add eax, 5` | `eax = eax + 5` |
| `sub eax, ebx` | `eax = eax - ebx` |
| `inc eax` / `dec eax` | ajoute / retire 1 ; ne modifie pas `CF` |
| `neg eax` | complément à deux : `eax = -eax` |
| `imul eax, ebx` | multiplication signée, résultat tronqué dans `eax` |
| `mul ebx` | multiplication non signée `EAX * EBX`, résultat dans `EDX:EAX` |
| `div ebx` | divise `EDX:EAX` par `EBX`, quotient dans `EAX`, reste dans `EDX` |
| `idiv ebx` | même principe pour des valeurs signées |

Avant `div r/m32`, `EDX` est souvent mis à zéro avec `xor edx, edx`. Avant `idiv r/m32`, `cdq` étend le signe de `EAX` dans `EDX:EAX`. En 64 bits, l'équivalent signé est `cqo` avant `idiv r/m64`.

## Logique et bits

| Instruction | Usage fréquent |
| --- | --- |
| `and eax, mask` | conserve certains bits |
| `or eax, mask` | force certains bits à 1 |
| `xor eax, eax` | met `eax` à zéro |
| `not eax` | inverse chaque bit |
| `shl eax, 1` | décalage gauche, souvent équivalent à ×2 |
| `shr eax, 1` | décalage droit logique, remplit avec des zéros |
| `sar eax, 1` | décalage droit arithmétique, conserve le signe |
| `rol` / `ror` | rotation de bits, fréquente dans le chiffrement et le hashing |

## `TEST`, `CMP` et flags

`test a, b` calcule `a AND b` sans conserver le résultat. `test eax, eax` met `ZF` à 1 si `eax` vaut zéro.

`cmp destination, source` calcule conceptuellement `destination - source`, sans conserver le résultat. L'interprétation dépend ensuite du saut : signée ou non signée.

| Flag | Signification utile |
| --- | --- |
| `ZF` | résultat nul |
| `SF` | bit de signe du résultat |
| `CF` | retenue/emprunt ; sert aux comparaisons non signées |
| `OF` | dépassement de capacité signé |
| `PF` | nombre pair de bits à 1 dans l'octet de poids faible |
| `DF` | sens des instructions de chaîne |

Après `cmp eax, ebx` :

- `ZF=1` si les valeurs sont égales ;
- `CF=1` si `eax < ebx` en non signé ;
- pour une comparaison signée, il faut interpréter `SF` avec `OF`, pas `SF` seul.

## Sauts conditionnels

| Condition | Saut | Flags |
| --- | --- | --- |
| égal / nul | `je` / `jz` | `ZF=1` |
| différent / non nul | `jne` / `jnz` | `ZF=0` |
| supérieur non signé | `ja` | `CF=0` et `ZF=0` |
| supérieur ou égal non signé | `jae` | `CF=0` |
| inférieur non signé | `jb` | `CF=1` |
| inférieur ou égal non signé | `jbe` | `CF=1` ou `ZF=1` |
| supérieur signé | `jg` | `ZF=0` et `SF=OF` |
| supérieur ou égal signé | `jge` | `SF=OF` |
| inférieur signé | `jl` | `SF≠OF` |
| inférieur ou égal signé | `jle` | `ZF=1` ou `SF≠OF` |

Les paires `je/jz` et `jne/jnz` ont le même opcode : seul le sens donné par le contexte change.

## Pile et appels

La pile grandit généralement vers les adresses basses.

- `push eax` décrémente `ESP/RSP`, puis écrit la valeur ;
- `pop eax` lit la valeur, puis incrémente `ESP/RSP` ;
- `call cible` empile l'adresse de retour puis transfère l'exécution ;
- `ret` dépile cette adresse dans `EIP/RIP`.

`pusha`/`popa` opèrent sur les registres généraux 16 bits. `pushad`/`popad` sont leurs variantes 32 bits. Ces instructions n'existent pas en mode 64 bits et le registre de pile restauré a un comportement particulier : ne pas les confondre avec une sauvegarde universelle de contexte.

Prologue x86 classique :

```nasm
push ebp
mov  ebp, esp
sub  esp, 0x10
```

Après ce prologue :

```text
adresses hautes
[ebp+0x0c]  argument 2
[ebp+0x08]  argument 1
[ebp+0x04]  adresse de retour
[ebp]       ancien EBP
[ebp-0x04]  variable locale
[ebp-0x08]  variable locale  <- ESP peut se trouver ici
adresses basses
```

Ce motif n'est pas garanti : les optimisations peuvent supprimer le frame pointer et garder les variables dans des registres. Voir [calling-conventions](calling-conventions.md).

## Motifs de contrôle de flux

```nasm
cmp ecx, 10
jge fin         ; comparaison signée : sort si ecx >= 10
inc ecx
jmp boucle
fin:
```

- `jmp` effectue un saut inconditionnel ;
- `call` puis `ret` matérialisent souvent un appel de fonction ;
- un `jmp` final vers une autre fonction peut être un tail call ;
- `nop` (`0x90`) ne fait rien et sert à l'alignement ou au patching.

## Pièges de lecture en reverse

- Le pseudo-code peut masquer les extensions de signe, les troncatures et les flags.
- `xor eax, eax` indique souvent une mise à zéro, pas une opération cryptographique.
- `lea` peut faire de l'arithmétique sans manipuler un pointeur réel.
- Les noms et limites de fonctions reconstruits automatiquement peuvent être faux.
- Une comparaison n'est signée ou non signée qu'en fonction de l'instruction et du saut qui consomme ses flags.
