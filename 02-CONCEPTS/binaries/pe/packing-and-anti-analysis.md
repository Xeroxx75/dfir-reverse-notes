# Packing, protection et anti-analyse

tags: #concept #pe #packing #anti-debug #anti-analysis

Fiche principale : [Format PE](../pe-format.md).

## Termes à distinguer

| Terme | Sens |
| --- | --- |
| packer | transforme un exécutable et ajoute souvent un stub qui restaure le programme en mémoire |
| protector | combine packing, obfuscation, anti-debug, anti-VM, virtualisation ou contrôles d'intégrité |
| crypter | terme informel, surtout utilisé dans l'écosystème malware, pour masquer une payload |
| cracker | personne ou outil qui contourne une protection ; ce n'est pas un type de packer |

Un packer peut compresser, chiffrer ou réorganiser le contenu. Les usages légitimes incluent réduction de taille, distribution autonome et protection de propriété intellectuelle. Les usages malveillants cherchent surtout à masquer le code, les strings et les imports ou à modifier l'empreinte statique.

UPX est un packer légitime fréquemment utilisé comme exercice. Tous les protectors ne sont pas malveillants et tous les malwares ne sont pas packés.

## Chemin d'exécution simplifié

```text
entry point visible
→ stub du packer
→ décompression ou déchiffrement
→ reconstruction éventuelle des imports
→ transfert vers l'OEP ou le code restauré
```

L'Original Entry Point (OEP) désigne le point d'entrée du programme avant packing. Certains protectors avancés ne restaurent jamais une image originale simple en mémoire.

## Indices statiques

- sections `UPX0`, `UPX1` ou noms inhabituels ;
- entropie élevée dans une ou plusieurs zones ;
- imports très limités ou centrés sur mémoire/chargement ;
- absence de strings utiles ;
- entry point hors de la section de code attendue ;
- section écrivable et exécutable ;
- tailles brute et virtuelle très différentes ;
- ressources ou overlay volumineux ;
- signature d'un packer dans Detect It Easy ou un outil comparable.

L'entropie élevée peut aussi venir de données compressées, chiffrées ou multimédias. Le nom d'une section et le verdict d'un détecteur peuvent être falsifiés.

## Indices dynamiques

- allocation de mémoire au démarrage ;
- écriture ou décompression dans une région ;
- passage de `RW` à `RX`, ou région `RWX` ;
- résolution dynamique d'imports ;
- apparition tardive de strings ou de code lisible ;
- transfert vers une région nouvellement écrite ;
- comportement différent sous debugger.

Pour identifier le transfert, suivre les écritures dans la région cible puis poser un breakpoint matériel ou d'exécution sur cette région. Vérifier ensuite si pile, imports et flux ressemblent au programme attendu.

## Anti-debug

Techniques courantes :

- `IsDebuggerPresent` et `CheckRemoteDebuggerPresent` ;
- lecture des champs du PEB ;
- classes de `NtQueryInformationProcess` ;
- mesures de temps autour d'un bloc ;
- exceptions contrôlées ;
- recherche de breakpoints logiciels `INT3` ;
- vérification de registres de debug ou de pages mémoire ;
- recherche de fenêtres, processus, drivers ou modules d'outils.

Un programme peut aussi énumérer des threads puis en suspendre un. `SuspendThread` seul ne détecte pas un debugger : la sélection de la cible et l'effet observé sont nécessaires à l'interprétation.

## Anti-VM et anti-sandbox

Signaux souvent combinés :

- clés registre, services, drivers ou processus liés à une VM ;
- constructeur matériel, périphériques, firmware et préfixe MAC/OUI ;
- faible RAM, peu de CPU, petit disque ou écran atypique ;
- absence d'historique, documents ou activité utilisateur ;
- uptime court ou environnement trop propre ;
- timing anormal, stepping ou accélération des `sleep` ;
- présence d'outils d'analyse.

Chaque signal produit des faux positifs. Une machine peu puissante, un seul écran ou une classe WMI indisponible ne suffit pas à prouver une sandbox.

## Expérience UPX

1. Compiler un programme simple et conserver source, options et hash.
2. Relever sections, imports, strings, entropie et entry point.
3. Créer une copie packée avec UPX dans le lab.
4. Comparer exactement les mêmes champs.
5. Dans x64dbg, suivre le stub et repérer le transfert vers le code restauré.
6. Vérifier les imports et strings qui réapparaissent en mémoire.

Le résultat attendu est une comparaison factuelle entre version originale et version packée, pas seulement le verdict d'un outil.

## Unpacking manuel - principe

1. Repérer où le stub écrit ou décompresse le code.
2. Identifier le transfert vers l'OEP ou la zone reconstruite.
3. Dumper l'image depuis la mémoire avec un outil adapté.
4. Reconstruire ou corriger les imports si nécessaire, par exemple avec Scylla.
5. Valider le dump dans un parser PE.
6. Reprendre l'analyse statique et vérifier que le dump est cohérent.

Les unpackers automatisés peuvent échouer ou produire un PE partiel. Un service externe peut divulguer l'échantillon ou son hash. Conserver l'original, le dump, les hashes et chaque modification apportée.

## Limite actuelle

L'objectif n'est pas de traiter tous les protectors avancés, mais de reconnaître qu'une grande partie de l'exécution peut précéder le code analysable et de savoir obtenir une représentation plus exploitable.
