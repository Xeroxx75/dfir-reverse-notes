# Registres x86 et x64

tags: #cpu #architecture #x86 #x64 #reverse

## Rôle

Les registres sont des emplacements directement manipulés par le CPU. En reverse, ils portent les données immédiates, adresses, arguments, résultats et état du flux d'exécution.

## Contexte architectural

Le CPU combine notamment unités de calcul, logique de contrôle, registres, caches et interfaces avec la mémoire. On distingue conceptuellement :

- le chemin d'adresses, qui sélectionne une position mémoire ou un périphérique ;
- le chemin de données, qui transporte les valeurs ;
- les signaux de contrôle, qui coordonnent lecture, écriture et interruptions.

Sur un processeur moderne, ces « bus » sont une représentation logique : caches, contrôleurs mémoire, pipeline et interconnexions rendent l'implémentation réelle plus complexe.

x86 est généralement classé CISC et utilise des instructions de longueur variable, de 1 à 15 octets. Les architectures dites RISC visent des instructions et un décodage plus réguliers, mais elles n'utilisent pas toutes exclusivement une taille fixe : AArch64 emploie des instructions de 4 octets, tandis qu'ARM/Thumb peut combiner plusieurs tailles.

## Registres généraux x86

| Registre | Sous-registres | Usage historique ou fréquent, non garanti |
| --- | --- | --- |
| `EAX` | `AX`, `AH`, `AL` | accumulateur, valeur de retour |
| `EBX` | `BX`, `BH`, `BL` | base ou registre général |
| `ECX` | `CX`, `CH`, `CL` | compteur, argument selon convention |
| `EDX` | `DX`, `DH`, `DL` | données, multiplication/division, argument |
| `ESI` | `SI` | index source |
| `EDI` | `DI` | index destination |
| `ESP` | `SP` | sommet de la pile |
| `EBP` | `BP` | frame pointer éventuel |

![Position de AX, AH et AL dans EAX](../../05-REFERENCES/images/Pasted%20image%2020260607225443.png)

Ces usages viennent des instructions et ABI historiques. Un compilateur peut utiliser la plupart de ces registres comme stockage général dès que la convention d'appel est respectée.

## Registres spécialisés et flags

- `EIP/RIP` contient l'adresse de la prochaine instruction à exécuter ;
- `EFLAGS/RFLAGS` contient les indicateurs modifiés par les opérations ;
- les registres de segment, de contrôle, vectoriels et debug existent aussi, mais ne sont pas détaillés ici.

| Flag | Signification utile |
| --- | --- |
| `ZF` | résultat nul |
| `SF` | bit de signe du résultat |
| `CF` | retenue ou emprunt ; comparaison non signée |
| `OF` | dépassement signé |
| `PF` | parité de l'octet faible |
| `DF` | sens des instructions de chaîne |

Après `cmp`, le saut indique l'interprétation : `ja/jb` pour une comparaison non signée, `jg/jl` pour une comparaison signée.

## Extension x64

Les registres x86 sont étendus à 64 bits et huit registres généraux sont ajoutés : `R8` à `R15`.

```text
RAX (64 bits)
└── EAX (32 bits)
    └── AX (16 bits)
        ├── AH (8 bits hauts)
        └── AL (8 bits bas)

R8 → R8D → R8W → R8B
```

![Sous-registres de R8](../../05-REFERENCES/images/Pasted%20image%2020260607230000.png)

Écrire dans un registre 32 bits comme `EAX` met à zéro les 32 bits hauts de `RAX`. Écrire dans `AX` ou `AL` conserve les autres bits. En mode 64 bits, `AH/BH/CH/DH` ne peuvent pas être encodés avec un préfixe REX.

## Tailles de données

| Nom assembleur | Taille |
| --- | ---: |
| byte | 1 octet |
| word | 2 octets |
| dword | 4 octets |
| qword | 8 octets |

![Tailles et sous-registres x86/x64](../../05-REFERENCES/images/Pasted%20image%2020260607230352.png)

## Endianness

x86/x64 stocke les entiers multi-octets en little-endian : l'octet de poids faible se trouve à l'adresse la plus basse.

```text
valeur 0x12345678 → mémoire 78 56 34 12
```

![Big-endian et little-endian](../../05-REFERENCES/images/Pasted%20image%2020260607230157.png)

Le debugger peut afficher la valeur numérique dans l'ordre humain même si les octets du dump sont inversés.

## MMU, adresses virtuelles et pagination

La MMU traduit les adresses virtuelles au moyen des tables de pages. Deux processus peuvent utiliser la même adresse virtuelle, par exemple `0x401000`, sans viser la même page physique.

Conséquences pratiques :

- une adresse n'a de sens qu'avec le processus et le moment observés ;
- une page peut être présente, partagée, paginée ou non mappée ;
- Ghidra montre des adresses basées sur l'image, alors que le debugger montre le mapping réel soumis à l'ASLR.

Voir [Mémoire Windows](../dfir/memory-forensics-concepts.md), [Assembleur](asm-cheatsheet.md) et [Conventions d'appel](calling-conventions.md).
