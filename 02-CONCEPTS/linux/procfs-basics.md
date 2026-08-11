# procfs - Triage d'un processus

tags: #concept #linux #procfs #dfir

`/proc` est une vue virtuelle de l'état du noyau. Les données d'un PID disparaissent à sa terminaison et leur lecture sur un système vivant modifie le contexte temporel de l'observation.

| Chemin | Information |
| --- | --- |
| `/proc/<pid>/cmdline` | arguments séparés par des octets NUL |
| `/proc/<pid>/exe` | lien vers l'exécutable |
| `/proc/<pid>/cwd` | répertoire courant |
| `/proc/<pid>/environ` | environnement du processus |
| `/proc/<pid>/fd/` | descripteurs ouverts |
| `/proc/<pid>/maps` | mappings mémoire et permissions |
| `/proc/<pid>/smaps` | détails et consommation par mapping |
| `/proc/<pid>/status` | identités, capabilities et état |
| `/proc/<pid>/task/` | threads du processus |
| `/proc/<pid>/root` | vue de la racine du processus, importante avec chroot/conteneur |
| `/proc/<pid>/mountinfo` | montages vus dans son namespace |
| `/proc/<pid>/ns/` | namespaces du processus |
| `/proc/<pid>/cgroup` | appartenance aux cgroups/conteneurs |
| `/proc/<pid>/net/` | tables réseau du namespace, pas uniquement sockets appartenant au PID |
| `/proc/<pid>/limits` | limites de ressources |
| `/proc/<pid>/io` | compteurs d'I/O selon permissions et noyau |

## Procédure minimale

```bash
ps -eo pid,ppid,user,lstart,cmd
readlink -f /proc/PID/exe
tr '\0' ' ' < /proc/PID/cmdline
ls -l /proc/PID/fd
sed -n '1,120p' /proc/PID/maps
cat /proc/PID/status
cat /proc/PID/cgroup
ls -l /proc/PID/ns
sed -n '1,120p' /proc/PID/mountinfo
sudo lsof -nP -p PID
ss -plant
```

Comparer le chemin de `exe`, la ligne de commande, le parent, les fichiers ouverts, les namespaces et les régions exécutables. Un suffixe `(deleted)` peut indiquer qu'un exécutable ou fichier mappé a été supprimé après ouverture, mais son contexte doit être vérifié. `/proc/<pid>/net` représente le namespace réseau visible par le processus ; utiliser `ss`/`lsof` pour relier une socket à un PID.

## Limites

Les permissions, namespaces, mécanismes de masquage et courses avec la terminaison d'un processus peuvent rendre la vue incomplète. Pour une preuve durable, compléter par une acquisition mémoire, auditd, journald ou la télémétrie EDR.
