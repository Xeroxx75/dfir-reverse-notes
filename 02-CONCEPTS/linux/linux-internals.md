# Linux Internals - Carte minimale

tags: #concept #linux #internals #dfir #reverse

## Processus et exécution

Un processus possède un espace virtuel, des descripteurs de fichiers, des credentials et un ou plusieurs threads. Sous Linux, les threads sont des tâches partageant certaines ressources ; `/proc/<pid>/task/` expose leurs TID.

`fork()` crée un nouveau processus par copie logique, généralement en copy-on-write. `execve()` remplace son image par un nouveau programme. Cette séquence explique pourquoi l'arbre des processus et la ligne de commande doivent être interprétés ensemble.

## User space, kernel et syscalls

Les applications utilisent des bibliothèques comme glibc, qui déclenchent des appels système lorsque le noyau doit intervenir. Un appel de bibliothèque et un syscall ne sont donc pas toujours équivalents.

Objets à relier en analyse : PID/TID, UID/GID, namespaces, capabilities, cgroups, descripteurs, sockets et mappings mémoire.

## Démarrage et services

Sur les distributions modernes, systemd lance et supervise souvent les services. Examiner l'unité, ses dépendances, son utilisateur, `ExecStart`, ses variables d'environnement et son journal.

```bash
systemctl status service
systemctl cat service
journalctl -u service --since '2026-01-01'
```

## Fichiers et logs

Les permissions combinent propriétaire, groupe, bits de mode, ACL et éventuellement attributs étendus. Les journaux peuvent venir de journald, de `/var/log`, d'auditd ou de l'application.

```bash
stat fichier
getfacl fichier
getfattr -d fichier
```

Une date de modification ou un UID seul n'attribue pas une action. Corréler processus, authentification, audit et chronologie du système de fichiers.

## Triage live et auditd

Sur un hôte vivant, commencer par noter le contexte d'observation, puis réduire les journaux à la fenêtre et au type d'action utiles. Une commande de triage modifie parfois l'état ou la chronologie : conserver l'heure, l'utilisateur et la commande exécutée.

Pour une activité web, partir d'une fenêtre connue et rechercher une séquence plutôt qu'une ligne isolée :

```bash
date -u
id
grep 'DATE_PATTERN' /var/log/apache2/access.log
```

Pour auditd, effectuer une première passe, puis corréler les enregistrements portant le même numéro de série :

```bash
sudo ausearch -m EXECVE -i
sudo ausearch -ts 'MM/DD/YYYY HH:MM:SS' -te 'MM/DD/YYYY HH:MM:SS' \
  -m EXECVE,LOGIN,USER_LOGIN,USER_AUTH -i
sudo ausearch -a SERIAL -i
```

Dans un événement, `EXECVE` montre les arguments, `CWD` le répertoire courant, `PATH` les fichiers concernés, `SYSCALL` le contexte du système d'appel et `PROCTITLE` la commande encodée. `LOGIN` et `USER_LOGIN` permettent de distinguer une tentative SSH d'une session effectivement ouverte.

### Observation, interprétation et limite

```text
Observation : EXECVE montre ssh -i /tmp/key root@localhost, puis USER_LOGIN indique root/127.0.0.1 avec succès.
Interprétation : la clé a probablement permis une élévation locale par SSH.
Limite : les événements prouvent la session, pas l'identité réelle de l'opérateur ni l'origine de la clé.
```

`ausearch` dépend de la configuration et de la rétention auditd. L'absence d'un événement n'est donc pas la preuve que l'action n'a pas eu lieu. Pour une chronologie durable, compléter avec journald, logs d'authentification, logs applicatifs, métadonnées et capture ou image lorsque le contexte le permet.

Méthode d'investigation : [Forensic Linux](../../03-PRACTICE/linux-forensics.md). Concepts liés : [procfs-basics](procfs-basics.md), [elf-format](../binaries/elf-format.md) et [persistence-techniques](../binaries/persistence-techniques.md).
