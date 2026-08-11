# Scripts pédagogiques

Ces scripts servent à comprendre un format ou à automatiser un petit test. Ils ne remplacent pas les outils professionnels recommandés dans les playbooks.

| Script | Usage | Limite |
| --- | --- | --- |
| [Invoke-WindowsArtifactParsing.ps1](powershell/Invoke-WindowsArtifactParsing.ps1) | exemple personnalisable de parsing d'artefacts Windows | préférer KAPE et les outils spécialisés pour une investigation réelle |
| [evtx-eventid-filter.py](python/evtx-eventid-filter.py) | exercice de lecture et filtrage EVTX | pas de détection, timeline ou normalisation |
| [extract-strings-with-entropy.py](python/extract-strings-with-entropy.py) | extraire des chaînes ASCII et calculer leur entropie | l'entropie d'une chaîne n'est pas celle du binaire |
| [file-buffer-reader.c](c/file-buffer-reader.c) | observer lecture, allocation et buffer dans un lab | n'exécute ni ne mappe le contenu |
