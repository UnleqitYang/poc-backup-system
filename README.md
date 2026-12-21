# poc-backup-system

Versioniertes Backup des File-Servers **fs01** auf den Backup-Server **bk01** im PoC-Netzwerk (OSZimt).

## Funktionsweise

- Werkzeug: **rsync** ueber SSH, Pull-Prinzip (bk01 holt die Daten von fs01)
- Quelle: fs01 (192.168.10.11) mit **/etc**, **/home** und **/DATA** inkl. Unterverzeichnisse
- Ziel: bk01 **/backup/fs01/JJJJ-MM-TT_hh-mm-ss**, Link **aktuell** zeigt auf die neueste Version
- 4 Versionen bleiben erhalten, unveraenderte Dateien werden per Hardlink (--link-dest) gespart
- Zeitsteuerung: taeglich um 02:30 Uhr per cron
- Protokoll: **/var/log/backup-fs01.log**

## Dateien

| Datei im Repository | Ziel auf bk01 |
|---|---|
| scripts/backup-fs01.sh | /usr/local/sbin/backup-fs01.sh |
| cron/backup-fs01 | /etc/cron.d/backup-fs01 |

## Installation auf bk01

    apt-get install -y rsync
    install -m 750 scripts/backup-fs01.sh /usr/local/sbin/
    install -m 644 cron/backup-fs01 /etc/cron.d/

Voraussetzung: SSH-Schluessel **/root/.ssh/backup_fs01** auf bk01, auf fs01 in authorized_keys eingeschraenkt (from=bk01, command=rrsync).

## Restore (Beispiel)

    rsync -aHAXR --numeric-ids -e "ssh -i /root/.ssh/backup_fs01" \
          /backup/fs01/aktuell/./DATA/projekt root@192.168.10.11:/

## Sicherheit

Im Repository liegen keine Schluessel und keine Passwoerter.

## Mitarbeiten

- Der Branch **main** ist geschuetzt: Aenderungen nur ueber Pull Request.
- Neue Arbeit immer in einem eigenen Branch (z. B. feature/...).
- Beispiel fuer 7 Versionen: VERSIONEN=7 /usr/local/sbin/backup-fs01.sh
