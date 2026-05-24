#!/usr/bin/env bash
# ============================================================
#  3-nas-backup.sh — NAS mount and Dropbox backup cron job
#  Derek Andersen
#
#  USAGE:
#    Run after 2-setup.sh, once Dropbox is authenticated
#    and your NAS is accessible on the network:
#    bash 3-nas-backup.sh
#
#  This script handles:
#    - NAS mount via CIFS + fstab entry
#    - Monthly Dropbox → NAS rsync cron job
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
#  DROPBOX → NAS BACKUP CRON JOB
# ============================================================

echo ""
echo "------------------------------------------------------------"
echo "  CRON JOB — DROPBOX BACKUP TO NAS"
echo "------------------------------------------------------------"
echo ""

# Install cronie if not already present
sudo pacman -S --needed --noconfirm cronie
sudo systemctl enable --now cronie

# Add weekly cron job (every Sunday at 2am)
CRON_JOB="0 2 * * 0 rsync -av --delete \$HOME/Dropbox/ ${NAS_MOUNT}/Dropbox-backup/"

# Only add if not already present
if crontab -l 2>/dev/null | grep -qF "Dropbox-backup"; then
  echo "Cron job already exists, skipping."
else
  (crontab -l 2>/dev/null; echo "$CRON_JOB") | crontab -
  echo "Cron job added."
fi

echo "Schedule: every Sunday at 2:00 AM"
echo "Source:   \$HOME/Dropbox/"
echo "Target:   ${NAS_MOUNT}/Dropbox-backup/"


# ============================================================
#  DONE
# ============================================================

echo ""
echo "============================================"
echo "  NAS + backup setup complete."
echo "============================================"
echo ""
