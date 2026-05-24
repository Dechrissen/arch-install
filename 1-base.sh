#!/usr/bin/env bash
# ============================================================
#  1-base.sh — Arch Linux base install (run from live ISO)
#  Derek Andersen
#
#  USAGE:
#    Boot Arch live ISO, connect to internet, then:
#    bash 1-base.sh
#
#  This script handles:
#    - Disk partitioning (interactive via cfdisk)
#    - LUKS encryption on root
#    - Formatting and mounting partitions
#    - pacstrap base system
#    - fstab, locale, timezone, hostname
#    - GRUB bootloader with LUKS support
#    - User creation
#    - NetworkManager
# ============================================================

set -e

# ============================================================
#  PROMPTS
# ============================================================

echo ""
echo "============================================"
echo "  Arch Linux Install — Base Setup"
echo "============================================"
echo ""

# Hostname
read -rp "Enter hostname for this machine: " HOSTNAME

# Username
read -rp "Enter username: " USERNAME

# Timezone
TIMEZONE="America/New_York"
echo "Timezone: $TIMEZONE (edit script to change)"

# GPU type
echo ""
echo "Select GPU type:"
echo "  1) AMD (vulkan-radeon)"
echo "  2) Intel (vulkan-intel)"
echo "  3) Nvidia (nvidia)"
echo "  4) Skip (install drivers manually later)"
read -rp "Enter choice [1-4]: " GPU_CHOICE

case "$GPU_CHOICE" in
  1) GPU_PKG="vulkan-radeon" ;;
  2) GPU_PKG="vulkan-intel" ;;
  3) GPU_PKG="nvidia nvidia-utils" ;;
  4) GPU_PKG="" ;;
  *) echo "Invalid choice, skipping GPU drivers."; GPU_PKG="" ;;
esac

# Disk selection
echo ""
echo "Available disks:"
lsblk -d -o NAME,SIZE,TYPE | grep disk
echo ""
read -rp "Enter target disk (e.g. nvme0n1 or sda): " DISK
DISK="/dev/$DISK"
echo "Target disk: $DISK"
echo ""
read -rp "WARNING: This will erase $DISK. Are you sure? [y/N]: " CONFIRM
[[ "$CONFIRM" != "y" && "$CONFIRM" != "Y" ]] && echo "Aborted." && exit 1

# Derive partition names (handles both nvme and sata naming)
if [[ "$DISK" == *"nvme"* ]]; then
  EFI="${DISK}p1"
  SWAP="${DISK}p2"
  ROOT="${DISK}p3"
else
  EFI="${DISK}1"
  SWAP="${DISK}2"
  ROOT="${DISK}3"
fi


# ============================================================
#  PARTITIONING (interactive)
# ============================================================

echo ""
echo "------------------------------------------------------------"
echo "  PARTITIONING"
echo "------------------------------------------------------------"
echo ""
echo "Opening cfdisk. Create the following layout:"
echo "  1. EFI partition  — 100M  — type: EFI System"
echo "  2. Swap partition —   8G  — type: Linux swap"
echo "  3. Root partition — rest  — type: Linux filesystem"
echo ""
echo "When done, Write and Quit."
echo ""
read -rp "Press Enter to open cfdisk..."
cfdisk "$DISK"


# ============================================================
#  FORMATTING
# ============================================================

echo ""
echo "------------------------------------------------------------"
echo "  FORMATTING"
echo "------------------------------------------------------------"
echo ""

# EFI
echo "Formatting EFI partition ($EFI)..."
mkfs.fat -F32 "$EFI"

# Swap
echo "Formatting swap partition ($SWAP)..."
mkswap "$SWAP"

# LUKS on root
echo ""
echo "Setting up LUKS encryption on root partition ($ROOT)..."
echo "You will be prompted to set and confirm your LUKS passphrase."
echo ""
cryptsetup luksFormat --type luks2 "$ROOT"
echo ""
echo "Opening LUKS container..."
cryptsetup open "$ROOT" cryptroot

# Root filesystem
echo "Formatting root partition (inside LUKS)..."
mkfs.ext4 /dev/mapper/cryptroot


# ============================================================
#  MOUNTING
# ============================================================

echo ""
echo "------------------------------------------------------------"
echo "  MOUNTING"
echo "------------------------------------------------------------"
echo ""

mount /dev/mapper/cryptroot /mnt
mkdir -p /mnt/boot/efi
mount "$EFI" /mnt/boot/efi
swapon "$SWAP"

echo "Mounted:"
lsblk "$DISK"


# ============================================================
#  BASE SYSTEM INSTALL
# ============================================================

echo ""
echo "------------------------------------------------------------"
echo "  PACSTRAP"
echo "------------------------------------------------------------"
echo ""

pacstrap -K /mnt \
  base \
  base-devel \
  linux \
  linux-firmware \
  intel-ucode \
  amd-ucode \
  networkmanager \
  grub \
  efibootmgr \
  git \
  vim \
  sudo \
  $GPU_PKG


# ============================================================
#  FSTAB
# ============================================================

echo ""
echo "Generating fstab (UUID-based)..."
genfstab -U /mnt >> /mnt/etc/fstab
echo "fstab contents:"
cat /mnt/etc/fstab


# ============================================================
#  CHROOT CONFIGURATION
# ============================================================

echo ""
echo "------------------------------------------------------------"
echo "  CONFIGURING SYSTEM (chroot)"
echo "------------------------------------------------------------"
echo ""

# Get the UUID of the root partition for GRUB cryptdevice param
ROOT_UUID=$(blkid -s UUID -o value "$ROOT")

arch-chroot /mnt /bin/bash <<CHROOT

set -e

# Timezone
ln -sf /usr/share/zoneinfo/${TIMEZONE} /etc/localtime
hwclock --systohc

# Locale
sed -i 's/^#en_US.UTF-8 UTF-8/en_US.UTF-8 UTF-8/' /etc/locale.gen
locale-gen
echo "LANG=en_US.UTF-8" > /etc/locale.conf

# Hostname
echo "${HOSTNAME}" > /etc/hostname
cat <<EOF > /etc/hosts
127.0.0.1   localhost
::1         localhost
127.0.1.1   ${HOSTNAME}.localdomain ${HOSTNAME}
EOF

# mkinitcpio — add encrypt hook
sed -i 's/^HOOKS=.*/HOOKS=(base udev autodetect microcode modconf kms keyboard keymap consolefont block encrypt filesystems fsck)/' /etc/mkinitcpio.conf
mkinitcpio -P

# Root password
echo "Set root password:"
passwd

# User
useradd -m -G wheel,audio,video,storage,optical -s /bin/bash ${USERNAME}
echo "Set password for ${USERNAME}:"
passwd ${USERNAME}

# Sudoers
sed -i 's/^# %wheel ALL=(ALL:ALL) ALL/%wheel ALL=(ALL:ALL) ALL/' /etc/sudoers

# GRUB with LUKS
sed -i 's/^GRUB_CMDLINE_LINUX=.*/GRUB_CMDLINE_LINUX="cryptdevice=UUID=${ROOT_UUID}:cryptroot root=\/dev\/mapper\/cryptroot"/' /etc/default/grub
sed -i 's/^#GRUB_ENABLE_CRYPTODISK=.*/GRUB_ENABLE_CRYPTODISK=y/' /etc/default/grub
grub-install --target=x86_64-efi --efi-directory=/boot/efi --bootloader-id=GRUB
grub-mkconfig -o /boot/grub/grub.cfg

# Enable NetworkManager
systemctl enable NetworkManager

CHROOT


# ============================================================
#  DONE
# ============================================================

echo ""
echo "============================================"
echo "  Base install complete."
echo ""
echo "  Next steps:"
echo "    1. umount -a"
echo "    2. reboot"
echo "    3. Remove the live ISO"
echo "    4. Log in as ${USERNAME}"
echo "    5. Run 2-setup.sh"
echo "============================================"
echo ""
