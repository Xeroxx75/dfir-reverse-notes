# Cas forensic - Modèle de notes

tags: #template #dfir #forensics #reporting

Méthodes : [Forensic Windows](../windows-forensics.md) et [Forensic Linux](../linux-forensics.md).

## Périmètre

```text
Case ID :
Question d'investigation :
Période étudiée :
Sources reçues :
Éléments hors périmètre :
Fuseau horaire :
Limites initiales :
```

## Preuves

| ID | Source | Hash SHA-256 | Acquisition/provenance | Copie de travail |
| --- | --- | --- | --- | --- |
| E-01 | | | | |

Conserver séparément les commandes et versions d'outils :

| Heure | Action ou commande | Entrée | Sortie | Résultat/erreur |
| --- | --- | --- | --- | --- |

## Modèle temporel

```text
Fuseau de la source :
Fuseau d'affichage : UTC / local
Dérive connue :
Formats particuliers :
```

Ne convertir une heure qu'en conservant la valeur originale et la règle de conversion.

## Journal d'analyse

```text
Observation : donnée exacte et localisation.
Interprétation : ce qu'elle signifie probablement.
Hypothèse suivante : élément à vérifier.
Limite : ambiguïté ou donnée manquante.
```

## Finding

```text
F-01 - Titre factuel
Conclusion :
Preuves : E-01, lignes/événements concernés
Interprétation :
Alternative considérée :
Confiance : élevée / moyenne / faible
Limites :
```

Confiance élevée signifie généralement plusieurs sources cohérentes ou une source directe validée. Elle ne signifie pas certitude absolue.

## Timeline de rapport

| Heure normalisée | Heure source | Événement | Source | Interprétation |
| --- | --- | --- | --- | --- |

N'inclure ici que les événements nécessaires à la démonstration. Conserver la timeline de travail séparément.

## Rapport court

1. question et périmètre ;
2. synthèse de la réponse ;
3. findings et preuves ;
4. chronologie utile ;
5. limites et questions non résolues ;
6. annexes : hashes, outils, commandes et exports.
