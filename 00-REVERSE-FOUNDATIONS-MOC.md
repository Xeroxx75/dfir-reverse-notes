# Fondamentaux reverse Windows

tags: #moc #reverse #windows #malware-analysis

## Méthode

```text
source minimal → prédictions → compilation → PE et Ghidra
               → x64dbg/Procmon → comparaison → conclusion
```

Le but est de produire des observations personnelles, pas d'accumuler des définitions.

## Parcours

1. [x86-registers](02-CONCEPTS/cpu-arch/x86-registers.md), [calling-conventions](02-CONCEPTS/cpu-arch/calling-conventions.md) et [asm-cheatsheet](02-CONCEPTS/cpu-arch/asm-cheatsheet.md) ;
2. [windows-internals](02-CONCEPTS/windows/windows-internals.md) et [loader-overview](02-CONCEPTS/windows/internals/loader-overview.md) ;
3. [pe-format](02-CONCEPTS/binaries/pe-format.md), puis ses détails sur [entrypoint-crt-main](02-CONCEPTS/binaries/pe/entrypoint-crt-main.md), [imports-iat-eat](02-CONCEPTS/binaries/pe/imports-iat-eat.md) et [tls-callbacks](02-CONCEPTS/binaries/pe/tls-callbacks.md) ;
4. [source-to-binary-experiment](03-PRACTICE/malware/source-to-binary-experiment.md) pour comparer Debug/Release et source/binaire ;
5. [static-analysis](03-PRACTICE/malware/static-analysis.md) puis [dynamic-analysis](03-PRACTICE/malware/dynamic-analysis.md) ;
6. [packing-and-anti-analysis](02-CONCEPTS/binaries/pe/packing-and-anti-analysis.md) ;
7. crackme ou binaire pédagogique sans consulter le source ;
8. analyse malware contextualisée dans [malware-analysis](03-PRACTICE/malware-analysis.md).

## Cycle d'une expérience

1. Poser une question observable.
2. Écrire le programme et prédire imports, structure et comportement.
3. Compiler avec options consignées.
4. Comparer PE, pseudo-code et exécution.
5. Vérifier une fonction ou API dans le debugger.
6. Expliquer les écarts et la limite du test.

Une capture seule ne valide pas une notion : elle doit indiquer ce qu'elle démontre.
