#!/usr/bin/env bash
# ============================================================
#  3-nas-backup.sh — NAS mount and Dropbox backup
#  Derek Andersen
#
#  USAGE:
#    Run after 2-setup.sh, once Dropbox is authenticated
#    and your NAS is accessible on the network:
#    bash 3-nas-backup.sh
#
#  This script handles:
#    - NAS mount via CIFS + fstab entry
#    - Weekly Dropbox → NAS rsync via systemd timer (Persistent=true,
#      so it runs on next boot if the machine was suspended/off)
# ============================================================

set -e

# ============================================================
#  SANITY CHECK
# ============================================================

if [[ "$EUID" -eq 0 ]]; then
  echo "Do not run this script as root. Run as your user."
  exit 1
fi


# ============================================================
#  VARIABLES
# ============================================================

USERNAME="$(whoami)"
NAS_HOST="//bill.home/derek"
NAS_MOUNT="/mnt/bill"
SMBCREDENTIALS="/home/${USERNAME}/.smbcredentials"


# ============================================================
#  NAS MOUNT (CIFS)
# ============================================================

echo ""
echo "------------------------------------------------------------"
echo "  NAS MOUNT"
echo "------------------------------------------------------------"
echo ""

if [ ! -d "$NAS_MOUNT" ]; then
  if [ -f "$SMBCREDENTIALS" ]; then
    echo ".smbcredentials found. Setting up NAS mount..."
    sudo mkdir -p "$NAS_MOUNT"
    FSTAB_ENTRY="${NAS_HOST} ${NAS_MOUNT}   cifs    credentials=${SMBCREDENTIALS},iocharset=utf8,noserverino,noperm,vers=3.0  0   0"
    echo "$FSTAB_ENTRY" | sudo tee -a /etc/fstab
    sudo systemctl daemon-reload
    sudo mount -a
    echo "NAS mounted at ${NAS_MOUNT}."
  else
    echo ""
    echo "ERROR: ~/.smbcredentials not found."
    echo "Create it at ${SMBCREDENTIALS} with the following contents:"
    echo ""
    echo "  username=YOUR_NAS_USERNAME"
    echo "  password=YOUR_NAS_PASSWORD"
    echo ""
    echo "Then re-run this script."
    exit 1
  fi
else
  echo "Mount point ${NAS_MOUNT} already exists, skipping."
fi


# ============================================================
#  DROPBOX → NAS BACKUP (SYSTEMD TIMER)
# ============================================================

echo ""
echo "------------------------------------------------------------"
echo "  DROPBOX BACKUP — SYSTEMD TIMER"
echo "------------------------------------------------------------"
echo ""

SYSTEMD_USER_DIR="$HOME/.config/systemd/user"
mkdir -p "$SYSTEMD_USER_DIR"

# --- Service file ---
cat > "$SYSTEMD_USER_DIR/dropbox-backup.service" <<EOF
[Unit]
Description=Dropbox → NAS weekly backup
After=network-online.target

[Service]
Type=oneshot
ExecStart=rsync -av --delete %h/Dropbox/ ${NAS_MOUNT}/Dropbox-backup/
EOF

# --- Timer file ---
cat > "$SYSTEMD_USER_DIR/dropbox-backup.timer" <<EOF
[Unit]
Description=Run Dropbox backup weekly

[Timer]
OnCalendar=weekly
Persistent=true

[Install]
WantedBy=timers.target
EOF

# Enable and start the timer
systemctl --user daemon-reload
systemctl --user enable --now dropbox-backup.timer

echo "Systemd timer enabled."
echo "Schedule: weekly (Persistent=true — runs on next boot if missed)"
echo "Source:   ~/Dropbox/"
echo "Target:   ${NAS_MOUNT}/Dropbox-backup/"


# ============================================================
#  DONE
# ============================================================

echo ""
echo "============================================"
echo "  NAS + backup setup complete."
echo "============================================"
echo ""
