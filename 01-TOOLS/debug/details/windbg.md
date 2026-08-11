# WinDbg

tags: #tool #debug #windows #kernel #reverse

Fiche principale : [Debuggers - Choix et méthode](../debuggers.md).

## Objectif

WinDbg sert au débogage Windows user mode et kernel mode, à l'analyse de crash dumps et à l'inspection de structures système. Pour l'analyse user mode interactive d'un exécutable, x64dbg est souvent plus accessible ; WinDbg devient particulièrement utile pour les dumps, symboles Microsoft, drivers et noyau.

## Modes d'utilisation

| Mode | Cas typique |
| --- | --- |
| User mode live | processus local, exception, breakpoint API |
| User dump | crash dump ou dump complet d'un processus |
| Kernel live | noyau et drivers d'une cible, généralement via une machine/VM hôte |
| Kernel dump | BSOD, structures noyau et drivers impliqués |

En kernel debugging, un breakpoint peut suspendre toute la cible. Une seconde machine ou VM de contrôle évite de perdre l'interface de débogage lorsque le système cible est arrêté.

## Commandes de départ

| Commande | Usage |
| --- | --- |
| `.symfix` puis `.reload` | configurer et recharger les symboles |
| `lm` | lister les modules |
| `k` / `kv` | afficher la call stack |
| `r` | afficher les registres |
| `u adresse` | désassembler |
| `db`, `dd`, `dq` | afficher la mémoire par tailles |
| `bp adresse` | poser un breakpoint logiciel |
| `g` | continuer |
| `t` / `p` | step into / step over |
| `!analyze -v` | première analyse d'un crash dump |

Les commandes d'extension commençant par `!` dépendent du contexte et des extensions chargées. Une analyse fiable exige les bons symboles et, pour certains dumps, une correspondance avec la version exacte du système.

## Points de contrôle

- confirmer l'architecture et le contexte du thread ;
- vérifier la qualité des symboles avant d'interpréter des noms ;
- distinguer adresse user mode et kernel mode ;
- conserver les informations de version et le hash du dump ;
- corroborer `!analyze -v` avec la stack, les registres et le code désassemblé.
