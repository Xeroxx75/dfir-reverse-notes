# Format ELF

tags: #concept #linux #elf #reverse

## Définition

ELF est le format courant des exécutables, bibliothèques partagées, objets et core dumps sous Linux. Les en-têtes décrivent comment lier le fichier et comment le mapper en mémoire.

## Structures utiles

| Élément | Rôle |
| --- | --- |
| ELF header | classe 32/64 bits, endianness, architecture, type et entry point |
| Program Header Table | segments utilisés au chargement (`PT_LOAD`, `PT_INTERP`, `PT_DYNAMIC`…) |
| Section Header Table | organisation pour le linker et l'analyse (`.text`, `.data`, `.rodata`…) |
| `.dynamic` | informations de liaison dynamique |
| `.dynsym` / `.dynstr` | symboles et chaînes dynamiques |
| GOT / PLT | résolution et appels de fonctions externes |
| `.init_array` / `.fini_array` | fonctions exécutées avant/après la logique principale |

Segments et sections ne sont pas équivalents : le loader mappe surtout les segments, tandis que les outils de compilation et de reverse utilisent aussi les sections.

## Procédure minimale

```bash
file programme
readelf -h -l -S -d programme
readelf -s programme
objdump -d -M intel programme
```

Vérifier architecture, type `EXEC` ou `DYN`, interpréteur, segments `LOAD`, permissions, dépendances, symboles, entry point et fonctions d'initialisation. Un exécutable PIE apparaît généralement comme `DYN` : ce type seul ne signifie donc pas bibliothèque.

## Triage sécurité

```bash
readelf -W -l programme
readelf -W -d programme
```

Observer notamment `GNU_STACK`, `GNU_RELRO`, PIE, symboles supprimés, dépendances inhabituelles et segments avec permissions incohérentes. Les protections déclarées ne prouvent ni légitimité ni sécurité du code.

## Triage d'un binaire Linux

Avant toute exécution, conserver une empreinte et identifier le format :

```bash
sha256sum programme
file programme
strings -a -n 6 programme | less
```

La SHA-256 identifie de préférence l'échantillon.

Relier ensuite `readelf -h -l -d`, les imports dynamiques, les chaînes et les permissions de segments. Une chaîne, une dépendance ou une protection inhabituelle oriente une hypothèse ; elle ne prouve pas le comportement du programme. Ne pas exécuter un binaire inconnu hors environnement isolé.
