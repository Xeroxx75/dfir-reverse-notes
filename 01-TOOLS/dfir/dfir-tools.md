# Outils DFIR - Choix rapide

tags: #tools #dfir #forensics

| Besoin | Outil de départ | Quand choisir autre chose |
| --- | --- | --- |
| acquérir un disque | FTK Imager, Guymager, `ewfacquire` | outil commercial imposé par la procédure |
| collecter rapidement Windows | KAPE | Velociraptor pour une flotte ou une collecte distante orchestrée |
| trier les EVTX | Hayabusa | EvtxECmd pour les champs détaillés ; Event Viewer pour validation manuelle |
| parser les artefacts Windows | outils Eric Zimmerman | parser spécialisé si format non pris en charge |
| examiner le registre | Registry Explorer | RECmd pour le traitement en masse |
| explorer des CSV | Timeline Explorer | Plaso/Timesketch pour une chronologie multi-source volumineuse |
| analyser la mémoire | Volatility 3 | MemProcFS pour l'exploration interactive |
| extraire des secrets d'un minidump LSASS acquis | Pypykatz | uniquement sur une copie autorisée ; traiter la sortie comme secrète |
| parcourir tout un système de fichiers | Autopsy/Sleuth Kit | X-Ways, AXIOM ou EnCase si disponibles et adaptés |

Voir [windows-forensics](../../03-PRACTICE/windows-forensics.md) pour la méthode, [windows-forensic-tools](windows-forensic-tools.md) pour les procédures Windows et [volatility3](details/volatility3.md) pour la mémoire.
