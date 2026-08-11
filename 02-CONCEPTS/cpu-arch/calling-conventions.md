# Conventions d'appel

tags: #concept #cpu #calling-convention #reverse #asm

## Définition

Une convention d'appel est le contrat utilisé par l'appelant et l'appelé : emplacement et ordre des arguments, valeur de retour, registres à préserver, alignement et nettoyage de la pile.

En reverse, une mauvaise convention produit de faux paramètres, de mauvais types et un pseudo-code incohérent.

## Pile et stack frame

La pile est une zone LIFO utilisée notamment pour l'adresse de retour, certains arguments, les variables locales et les registres sauvegardés. `ESP/RSP` pointe vers son sommet.

- `push valeur` décrémente le pointeur de pile puis écrit la valeur ;
- `pop registre` lit la valeur puis incrémente le pointeur ;
- `call cible` empile l'adresse de retour puis transfère l'exécution ;
- `ret` récupère cette adresse ; en x86, `ret n` retire aussi `n` octets.

Prologue et épilogue x86 classiques :

```nasm
push ebp
mov  ebp, esp
sub  esp, 0x20
; corps de la fonction
mov  esp, ebp
pop  ebp
ret
```

Après ce prologue, les arguments se trouvent souvent à des offsets positifs depuis `EBP`, l'adresse de retour à `[EBP+4]` et les variables locales à des offsets négatifs. Les optimisations peuvent supprimer le frame pointer et conserver les variables dans des registres.

## Conventions x86 courantes

| Convention | Arguments | Nettoyage | Usage fréquent |
| --- | --- | --- | --- |
| `cdecl` | pile, droite vers gauche | appelant | C/C++, fonctions variadiques |
| `stdcall` | pile, droite vers gauche | appelé | nombreuses API Win32 historiques |
| MS `fastcall` | `ECX`, `EDX`, puis pile | généralement appelé | convention dépendante du compilateur |
| `thiscall` | souvent `ECX` pour `this`, reste sur pile | dépend du compilateur | méthodes C++ x86 |

Les noms décorés et l'instruction `ret n` peuvent aider à identifier la convention, sans constituer une preuve absolue.

## Windows x64

| Élément | Règle principale |
| --- | --- |
| arguments entiers/pointeurs | `RCX`, `RDX`, `R8`, `R9`, puis pile |
| retour entier/pointeur | `RAX` |
| shadow space | 32 octets réservés par l'appelant |
| alignement | pile alignée sur 16 octets aux frontières prévues par l'ABI |
| registres volatils | notamment `RAX`, `RCX`, `RDX`, `R8`-`R11` |
| registres non volatils | notamment `RBX`, `RBP`, `RDI`, `RSI`, `R12`-`R15` |

Les arguments flottants utilisent `XMM0` à `XMM3`. Le shadow space existe même si l'appelé n'y recopie pas les arguments registre.

## System V AMD64

| Élément | Règle principale |
| --- | --- |
| arguments entiers/pointeurs | `RDI`, `RSI`, `RDX`, `RCX`, `R8`, `R9`, puis pile |
| retour entier/pointeur | `RAX` |
| registres non volatils | `RBX`, `RBP`, `R12`-`R15` |
| red zone | 128 octets sous `RSP`, utilisables par certaines fonctions feuille en user mode |

System V n'utilise pas le shadow space Windows. Les deux ABI x64 ne sont donc pas interchangeables.

## Lecture pratique d'un appel

1. Identifier architecture, OS, compilateur et import éventuel.
2. Relever les registres et emplacements de pile avant le `call`.
3. Vérifier comment les valeurs sont utilisées dans l'appelé.
4. Observer `RAX/EAX` et les buffers après le retour.
5. Corriger le prototype dans Ghidra si tailles, signes ou pointeurs sont incohérents.

Voir [Registres x86 et x64](x86-registers.md) et [Assembleur x86/x64](asm-cheatsheet.md).
