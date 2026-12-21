#!/bin/bash
#==================================================================
# backup-fs01.sh - Versioniertes Backup des File-Servers fs01
#
# Laeuft auf dem Backup-Server bk01 und holt die Daten (Pull-Prinzip).
# Werkzeug: rsync ueber SSH. Jede Version ist ein vollstaendiger,
# direkt lesbarer Verzeichnisbaum. Unveraenderte Dateien werden per
# Hardlink (--link-dest) aus der Vorversion uebernommen und belegen
# deshalb nur einmal Speicherplatz.
#
# Quelle : fs01 (192.168.10.11) /etc /home /DATA inkl. Unterverz.
# Ziel   : bk01 /backup/fs01/<JJJJ-MM-TT_hh-mm-ss>
# Aufruf : per cron (/etc/cron.d/backup-fs01), als root
# Autor  : Louis Ernesto Schott, 21.12.2026
#==================================================================
set -u                                    # Abbruch bei unbekannten Variablen

# ---- Einstellungen -----------------------------------------------
QUELLHOST="192.168.10.11"                 # File-Server fs01
QUELLEN=("/etc" "/home" "/DATA")          # zu sichernde Verzeichnisse
ZIEL="/backup/fs01"                       # Zielverzeichnis auf bk01
VERSIONEN=${VERSIONEN:-4}                # Anzahl Versionen, beim Aufruf aenderbar
SSHKEY="/root/.ssh/backup_fs01"           # eigener Schluessel nur fuer das Backup
LOG="/var/log/backup-fs01.log"            # Protokolldatei
STEMPEL=$(date +%Y-%m-%d_%H-%M-%S)        # Name der neuen Version
MUSTER="20??-??-??_??-??-??"              # so heissen fertige Versionen

# ---- Vorbereitung ------------------------------------------------
mkdir -p "$ZIEL"
exec >>"$LOG" 2>&1                        # alle Ausgaben ins Log schreiben
echo "=== $(date '+%F %T') Backup START -> $ZIEL/$STEMPEL"

# letzte fertige Version suchen: Basis fuer die Hardlinks
LETZTE=$(ls -1d "$ZIEL"/$MUSTER 2>/dev/null | tail -n 1)
LINK=""
[ -n "$LETZTE" ] && LINK="--link-dest=$LETZTE"

# ---- Sicherung ---------------------------------------------------
# Erst in ein .tmp-Verzeichnis sichern und nur bei Erfolg umbenennen,
# damit nie eine halbe Version als gueltig gilt.
NEU="$ZIEL/$STEMPEL.tmp"
FEHLER=0
for Q in "${QUELLEN[@]}"; do
  # -a  Archivmodus: rekursiv, Rechte, Besitzer, Zeiten, Symlinks
  # -H  Hardlinks erhalten   -A ACLs   -X erweiterte Attribute
  # -R  relativer Pfad: /etc landet als $NEU/etc
  # --numeric-ids  Benutzer- und Gruppen-IDs 1:1 uebernehmen
  # --delete       auf fs01 geloeschte Dateien fehlen auch in der neuen Version
  # BatchMode=yes  nie nach Passwort fragen (laeuft unbeaufsichtigt)
  rsync -aHAXR --numeric-ids --delete $LINK \
        -e "ssh -i $SSHKEY -o BatchMode=yes" \
        "root@$QUELLHOST:$Q" "$NEU/" || FEHLER=1
done

if [ "$FEHLER" -ne 0 ]; then
  echo "FEHLER: Sicherung unvollstaendig, $NEU bleibt zur Analyse liegen"
  exit 1
fi
mv "$NEU" "$ZIEL/$STEMPEL"
ln -sfn "$ZIEL/$STEMPEL" "$ZIEL/aktuell"  # Verweis auf die neueste Version

# ---- Rotation: nur die neuesten $VERSIONEN Versionen behalten ----
ls -1d "$ZIEL"/$MUSTER | head -n -"$VERSIONEN" | while read -r ALT; do
  echo "Rotation: loesche alte Version $ALT"
  rm -rf "$ALT"
done

echo "=== $(date '+%F %T') Backup OK. Vorhandene Versionen:"
ls -1d "$ZIEL"/$MUSTER | xargs -n1 basename
exit 0
