# Forensic disque - Concepts et méthode

tags: #concept #dfir #disk-forensics

## Niveaux à distinguer

| Niveau | Exemples | Question traitée |
| --- | --- | --- |
| support/image | RAW, E01, VHD/VMDK | quelles données ont été acquises et vérifiées ? |
| table de partitions | GPT, MBR, volumes logiques | où commencent les volumes et quelles zones manquent ? |
| système de fichiers | NTFS, ext4, FAT/exFAT, APFS | comment noms, blocs, métadonnées et suppressions sont organisés ? |
| fichier/artefact | EVTX, registre, SQLite, logs | que signifie le contenu applicatif ? |

Une image logique ou une collecte KAPE ne contient pas nécessairement les espaces non alloués, le slack, les partitions cachées, les journaux de système de fichiers ou toutes les métadonnées.

## Préserver et identifier

Conserver la preuve originale, le journal d'acquisition et les hashes. Travailler sur une copie et monter en lecture seule lorsque l'outil le permet.

```bash
sha256sum image.E01
ewfinfo image.E01
ewfverify image.E01
```

Pour une image RAW, conserver taille, modèle/source, hash et méthode d'acquisition. Pour E01, comparer le hash vérifié et les métadonnées du conteneur au journal fourni.

## Partitions et offsets

```bash
mmls image.raw
fsstat -o OFFSET_SECTEURS image.raw
```

`mmls` exprime généralement le début en secteurs. Les outils Sleuth Kit utilisant `-o` attendent un offset en secteurs, tandis qu'un montage Linux avec `mount -o loop,offset=...` attend un offset en octets. Calculer avec la taille de secteur observée, pas avec une valeur supposée.

Pour E01, exposer d'abord le média :

```bash
mkdir -p /mnt/ewf
ewfmount image.E01 /mnt/ewf
mmls /mnt/ewf/ewf1
```

Le montage ne remplace pas l'analyse de la table de partitions. Vérifier que le volume ouvert correspond à l'offset et au système de fichiers attendus.

## Examiner avant de récupérer

Priorité recommandée :

```text
métadonnées et artefacts ciblés
→ fichiers supprimés encore référencés
→ snapshots/journaux
→ espace non alloué et carving
```

Une première timeline de métadonnées peut être créée avec Sleuth Kit :

```bash
fls -r -m / -o OFFSET_SECTEURS image.raw > bodyfile.txt
mactime -b bodyfile.txt -d > timeline.csv
```

La timeline regroupe plusieurs timestamps dont le sens dépend du système de fichiers. Elle ne donne pas automatiquement l'auteur ou le processus responsable.

Exporter un fichier précis par son identifiant :

```bash
icat -o OFFSET_SECTEURS image.raw INODE_OU_META > fichier_exporte
sha256sum fichier_exporte
```

Conserver identifiant, chemin reconstruit, offset/source, commande et hash de chaque export.

## Systèmes de fichiers

| Système | Sources prioritaires | Limites fréquentes |
| --- | --- | --- |
| NTFS | `$MFT`, USN, `$LogFile`, index `$I30`, ADS, Recycle Bin, VSC | timestamps multiples/modifiables, journal circulaire, TRIM |
| ext4 | inodes, extents, journal, répertoires, logs système | nom supprimé parfois perdu, journal réutilisé, timestamps sans auteur |
| FAT/exFAT | entrées de répertoire, clusters et allocation | peu de journalisation, timestamps moins riches, fragmentation |
| APFS | conteneur, volumes, snapshots, clones et métadonnées | chiffrement/FileVault et support variable des outils |

Identifier d'abord la variante et les fonctions réellement actives : chiffrement, compression, snapshots, journalisation et TRIM changent ce qui peut être récupéré.

## Suppression et carving

Une suppression retire souvent une référence avant d'effacer les blocs. La récupération dépend de la réutilisation, du système de fichiers, du TRIM, du chiffrement et des snapshots.

- les métadonnées peuvent préserver nom, chemin, taille et timestamps ;
- `tsk_recover` exporte les fichiers récupérables depuis les structures du système de fichiers ;
- PhotoRec ou un carver cherche des signatures dans les blocs mais perd souvent nom, chemin et fragmentation ;
- sur SSD, TRIM peut rendre les blocs irrécupérables rapidement ;
- un fichier chiffré ou un volume verrouillé reste inexploitable sans clé/contexte autorisé.

```bash
tsk_recover -e -o OFFSET_SECTEURS image.raw recovered/
```

Effectuer le carving dans un dossier distinct et sur une copie. Un fichier reconstitué par signature doit être identifié, hashé et validé ; son emplacement logique peut rester inconnu.

## Snapshots et états antérieurs

Les Volume Shadow Copies Windows et snapshots APFS peuvent contenir d'anciennes ruches, journaux, fichiers ou versions supprimées. Les traiter comme des sources datées : relever leur identifiant/heure, les monter en lecture seule et distinguer les doublons du volume courant.

Un snapshot n'est ni continu ni garanti. Son absence ne prouve pas que le fichier n'a jamais existé, et sa présence ne date pas automatiquement la création initiale du fichier.

## Procédure minimale

1. Vérifier format, taille, provenance et hash de l'image.
2. Identifier table de partitions, taille de secteur, volumes et chiffrement.
3. Documenter l'offset et ouvrir la copie sans écriture.
4. Rechercher les artefacts liés à l'objectif avant de construire une timeline globale.
5. Examiner métadonnées, suppressions référencées et snapshots.
6. Utiliser récupération/carving seulement si la question l'exige.
7. Hasher chaque export et conserver chemin, identifiant ou offset d'origine.
8. Séparer observation, interprétation et limite du système de fichiers.

KAPE convient au triage ciblé Windows. Autopsy/Sleuth Kit facilite l'examen structuré d'une image ; TestDisk traite surtout partitions et structures récupérables, tandis que PhotoRec effectue du carving. Vérifier les options de la version utilisée avant une extraction importante.
