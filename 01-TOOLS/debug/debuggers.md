# Debuggers - Choix et méthode

tags: #tools #debug #reverse

| Besoin | Outil |
| --- | --- |
| binaire Windows user mode | [x64dbg](details/x64dbg.md) |
| crash dump, symboles Microsoft, driver ou noyau | [windbg](details/windbg.md) |
| ELF/Linux, core dump ou processus local | [gdb](details/gdb.md) |

## Méthode commune

1. Confirmer architecture, hash et environnement.
2. Poser un breakpoint lié à l'hypothèse, pas une longue liste au hasard.
3. Avant l'appel, relever thread, registres, arguments et mémoire pointée.
4. Après l'appel, relever valeur de retour, buffers de sortie et effets.
5. Corréler avec le désassemblage et la télémétrie système.

Un patch ou une modification de registre teste un chemin alternatif ; il ne prouve pas le comportement du binaire original.
