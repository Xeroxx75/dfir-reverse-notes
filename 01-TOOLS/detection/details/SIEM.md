# SIEM

tags: #tool #detection #siem

Fiche principale : [Outils de détection](../detection-tools.md).

Un SIEM centralise des événements, les normalise, les enrichit, les stocke et exécute des recherches ou détections. Sa valeur dépend d'abord de la qualité et de la couverture des sources.

```text
sources → collecte → parsing → normalisation → enrichissement
        → stockage → détection → triage
```

## Investigation minimale

1. Lire la logique et la période de la règle.
2. Revenir aux événements bruts et aux champs normalisés.
3. Vérifier les transformations, timezone et données absentes.
4. Élargir autour de l'hôte, du compte, du processus ou de l'IOC.
5. Conserver la requête et les événements soutenant la conclusion.

Le SIEM fournit une vue multi-source et historique ; l'EDR fournit généralement davantage de profondeur sur l'endpoint. Un champ enrichi comme GeoIP ou réputation est un contexte, pas une preuve issue du journal original.
