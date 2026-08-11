# EDR

tags: #tool #detection #endpoint

Fiche principale : [Outils de détection](../detection-tools.md).

Un EDR collecte de la télémétrie endpoint, applique des détections et fournit des actions de réponse. Sa visibilité dépend du produit, de la politique, du système et de la rétention.

| Fonction | Exemples |
| --- | --- |
| télémétrie | processus, commandes, fichiers, registre, réseau, modules |
| investigation | arbre de processus, timeline, recherche sur plusieurs hôtes |
| réponse | isolement, arrêt, quarantaine, collecte ciblée |

## Triage d'une alerte

1. Identifier hôte, compte, heure, processus et règle.
2. Reconstruire parents, enfants, commande, fichier et connexion.
3. Vérifier la donnée brute et les exclusions de la politique.
4. Rechercher le même comportement sur d'autres hôtes.
5. Répondre proportionnellement puis préserver les éléments nécessaires.

Un EDR voit souvent plus qu'une configuration Sysmon, mais il ne garantit pas une capture complète de la mémoire ni de tous les événements bas niveau. Documenter les champs manquants et la rétention.
