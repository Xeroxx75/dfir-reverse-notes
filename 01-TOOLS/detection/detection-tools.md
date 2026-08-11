# Détection - Sources et outils

tags: #tools #detection #dfir

```text
télémétrie → normalisation → règle → alerte → validation → réponse
```

| Élément | Rôle |
| --- | --- |
| [Sysmon](details/Sysmon.md) | produit une télémétrie Windows configurable |
| [EDR](details/EDR.md) | collecte, détecte, investigue et répond sur les endpoints |
| [SIEM](details/SIEM.md) | centralise et corrèle plusieurs sources sur la durée |
| Sigma | décrit une logique de détection portable entre backends |
| YARA | identifie du contenu à partir d'octets, chaînes et structures |
| MITRE ATT&CK | vocabulaire pour décrire des comportements observés |

Une correspondance Sigma/YARA ou ATT&CK n'est pas une preuve d'intention. Conserver l'événement ou le fichier source, le contexte, la version de règle et les faux positifs connus.
