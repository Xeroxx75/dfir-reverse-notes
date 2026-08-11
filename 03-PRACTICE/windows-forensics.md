# Forensic Windows - Méthodologie

tags: #practice #dfir #windows #forensics

## Principe

Une investigation part d'une question, pas d'une volonté de parcourir toute l'image.

```text
objectif → périmètre → sources utiles → collecte → triage
         → validation manuelle → corrélation → conclusion
```

Exemples d'objectifs : déterminer comment un fichier a été exécuté, confirmer une connexion distante, reconstruire une persistance ou attribuer une action à un compte. Si la question change, documenter ce nouvel axe au lieu d'étendre silencieusement le périmètre.

## 1. Cadrer le cas

Noter avant l'analyse :

- question à résoudre et période supposée ;
- machines, comptes et supports concernés ;
- rôle de chaque hôte : poste utilisateur, serveur membre, contrôleur de domaine ou serveur applicatif ;
- nature des preuves : hôte vivant, image disque, fichiers KAPE, mémoire ;
- fuseau horaire, dérive connue et heure d'acquisition ;
- contraintes et données absentes.

Utiliser [case-template](forensics/case-template.md) pour le suivi. Une question initiale imprécise peut devenir une hypothèse, mais ne doit pas être présentée comme un fait.

## 2. Préserver et acquérir

| Situation | Outil adapté | Point important |
| --- | --- | --- |
| image physique ou logique | FTK Imager, Guymager, `ewfacquire` | conserver journal et hashes |
| collecte rapide d'un hôte Windows | KAPE | cible limitée à l'objectif ; KAPE ne remplace pas une image complète |
| mémoire vive | WinPmem, Magnet RAM Capture, DumpIt | acquérir avant extinction si la volatilité le justifie |
| image E01/VHD à monter | Arsenal Image Mounter ou outils EWF | montage en lecture seule si possible |

Travailler sur une copie. Conserver l'original, le hash fourni et le hash vérifié. Une collecte sur un système vivant modifie inévitablement son état : noter l'outil, l'heure et le compte utilisé.

## 3. Choisir les sources depuis l'objectif

| Objectif | Première passe | Sources de confirmation |
| --- | --- | --- |
| exécution d'un programme | Prefetch, Amcache, événements de processus | ShimCache, UserAssist, SRUM, MFT/USN |
| création d'un processus ou récupération d'une commande | Security 4688, Sysmon 1 si configuré, Prefetch | PowerShell transcripts/4103-4104, MFT/USN, Amcache, EDR |
| authentification ou accès distant | Hayabusa sur EVTX, Security et canal du protocole | RDP/WinRM/SMB/WMI, processus, Prefetch, hôte distant |
| persistance | tâches, services, Run keys, WMI | EVTX, fichiers associés, Prefetch, Amcache |
| activité utilisateur | LNK, Jump Lists, navigateurs | ShellBags, corbeille, Office MRU, MFT |
| création, déplacement ou suppression | MFT et USN | `$LogFile`, corbeille, LNK, événements applicatifs |
| fichier ouvert ou recherché | LNK, Jump Lists, RecentDocs/OpenSave, Search | ShellBags, Office MRU, application et MFT |
| activité navigateur | profil et bases avec WAL/SHM | DNS/réseau, téléchargements, Zone.Identifier, MFT/USN |
| périphérique USB | USBSTOR, Partition/Diagnostic, setupapi | MountedDevices, MountPoints2, LNK/Jump Lists, MFT |
| transfert ou activité réseau | SRUM, firewall, DNS, SMB/RDP/WinRM | EDR/Sysmon, capture réseau, journaux applicatifs |
| secrets ou accès aux credentials | mémoire/minidump autorisé, événements et fichiers associés | processus, Prefetch, EDR, registre selon la source |
| comportement sans trace disque claire | mémoire avec Volatility 3 | EDR/Sysmon, réseau, fichiers et journaux |

Le détail des artefacts, de leur valeur et de leurs limites se trouve dans [windows-artifacts](forensics/windows-artifacts.md).

## 4. Collecter et parser rapidement

1. Utiliser KAPE pour collecter les artefacts ciblés ou un ensemble de triage adapté. Choisir une image complète si les partitions, suppressions, espaces non alloués ou artefacts hors Targets peuvent répondre à la question.
2. Lancer Hayabusa sur les EVTX pour obtenir une chronologie de pistes.
3. Parser les artefacts retenus avec les outils Eric Zimmerman. Pour un RDP précis, extraire les champs avec EvtxECmd ; pour les transcripts ou un minidump LSASS, utiliser respectivement la procédure PowerShell et Pypykatz décrites dans la fiche outils.
4. Examiner les CSV dans Timeline Explorer et le registre dans Registry Explorer.
5. Employer un outil spécialisé quand KAPE ne répond pas au besoin : Plaso pour une super-timeline, Autopsy pour le système de fichiers complet, Volatility pour la mémoire, Hindsight pour Chromium.

Les procédures minimales et sorties sont dans [windows-forensic-tools](../01-TOOLS/dfir/windows-forensic-tools.md). Le script [Invoke-WindowsArtifactParsing.ps1](../04-SCRIPTS/powershell/Invoke-WindowsArtifactParsing.ps1) reste un exemple personnalisable ; il n'est pas le workflow recommandé par défaut.

## 5. Travailler par cycles courts

```text
indice → filtre ciblé → observation → source indépendante
       → interprétation → finding ou nouvelle hypothèse
```

Ouvrir d'abord un type d'artefact ou une période limitée. Une timeline géante créée trop tôt augmente le bruit et favorise les rapprochements accidentels.

Le rôle de l'hôte modifie l'interprétation : Kerberos est principalement journalisé par les contrôleurs de domaine, Prefetch peut être absent d'un serveur, et une base applicative serveur peut être plus probante qu'un artefact utilisateur. Documenter ces écarts au lieu d'appliquer une checklist identique à tous les systèmes.

Passer à l'analyse manuelle lorsque :

- une alerte détermine une conclusion importante ;
- les parsers se contredisent ou échouent ;
- la valeur dépend d'un champ, d'un timestamp ou d'un contexte précis ;
- l'artefact est partiellement corrompu ou provient d'une version inconnue ;
- aucune source automatisée ne répond à l'hypothèse.

## 6. Séparer fait et raisonnement

```text
Observation : ligne exacte, champ, source et heure.
Interprétation : sens probable de cette observation.
Hypothèse : explication encore à vérifier.
Limite : donnée absente, ambiguïté ou biais de collecte.
```

Un Prefetch indique qu'un exécutable a été lancé dans les conditions où Prefetch était actif ; il n'identifie pas à lui seul l'utilisateur. Un événement Hayabusa est une piste issue d'une règle, pas une conclusion.

## 7. Construire la chronologie et le rapport

Conserver deux niveaux :

- une timeline de travail, large et filtrable ;
- une timeline de rapport, limitée aux événements nécessaires au raisonnement.

Chaque finding contient une conclusion, les preuves qui la soutiennent, les alternatives considérées, un niveau de confiance et les limites. Le rapport répond d'abord à la question initiale ; les anomalies sans lien restent des pistes annexes.

## Contrôle final

- hashes et provenance conservés ;
- fuseau horaire explicite ;
- commandes, versions et filtres consignés ;
- alertes importantes retrouvées dans la source ;
- conclusions séparées des hypothèses ;
- limites et artefacts absents signalés.

## Fiches liées

- [windows-artifacts](forensics/windows-artifacts.md) - choisir et interpréter les artefacts ;
- [windows-forensic-tools](../01-TOOLS/dfir/windows-forensic-tools.md) - choisir les outils et leurs sorties ;
- [memory-triage](forensics/memory-triage.md) - investigation mémoire ;
- [case-template](forensics/case-template.md) - notes, findings, timeline et rapport.
