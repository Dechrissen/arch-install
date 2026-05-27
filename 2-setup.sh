#!/usr/bin/env bash
# ============================================================
#  2-setup.sh — Arch Linux post-boot setup
#  Derek Andersen
#
#  USAGE:
#    After first boot, log in as your user, then:
#    bash 2-setup.sh
#
#  This script handles:
#    - yay (AUR helper)
#    - Package installation
#    - dots bare repo clone + checkout
#    - Directories (Pictures, Screenshots, etc.)
#    - ly display manager
#    - Hyprland + UWSM session
#    - ufw firewall
#    - Dropbox install + autostart
#    - nvm + Node + global npm packages
#    - lm_sensors + CoolerControl
#    - Steam (multilib)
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
DOTS_REPO="https://github.com/Dechrissen/dots.git"
PACKAGES_URL="https://raw.githubusercontent.com/Dechrissen/arch-install/master/packages.list"


# ============================================================
#  YAY (AUR HELPER)
# ============================================================

echo ""
echo "------------------------------------------------------------"
echo "  INSTALLING YAY"
echo "------------------------------------------------------------"
echo ""

cd /opt
sudo git clone https://aur.archlinux.org/yay-git.git
sudo chown -R "${USERNAME}:${USERNAME}" yay-git/
cd yay-git/
makepkg -si --noconfirm
cd ~
yay -Syu --noconfirm


# ============================================================
#  PACKAGES
# ============================================================

echo ""
echo "------------------------------------------------------------"
echo "  INSTALLING PACKAGES"
echo "------------------------------------------------------------"
echo ""

# Download packages.list from arch-install repo
curl -fsSL "$PACKAGES_URL" -o /tmp/packages.list

# Install — skip commented and blank lines
grep -vE '^\s*#|^\s*$' /tmp/packages.list | xargs -r yay -S --needed --noconfirm


# ============================================================
#  DOTS (DOTFILES)
# ============================================================

echo ""
echo "------------------------------------------------------------"
echo "  DOTFILES"
echo "------------------------------------------------------------"
echo ""

# Clone bare repo
git clone --bare "$DOTS_REPO" "$HOME/.dotfiles"

# Set up dots alias for this session
alias dots='git --git-dir=$HOME/.dotfiles/ --work-tree=$HOME'

# Suppress untracked file noise
git --git-dir="$HOME/.dotfiles/" --work-tree="$HOME" config status.showUntrackedFiles no

# Check out master branch
git --git-dir="$HOME/.dotfiles/" --work-tree="$HOME" checkout master

echo "Dotfiles checked out."


# ============================================================
#  DIRECTORIES
# ============================================================

echo ""
echo "------------------------------------------------------------"
echo "  CREATING DIRECTORIES"
echo "------------------------------------------------------------"
echo ""

mkdir -pv "$HOME/Pictures"
mkdir -pv "$HOME/Screenshots"
mkdir -pv "$HOME/Projects"
mkdir -pv "$HOME/Dropbox"


# ============================================================
#  LY DISPLAY MANAGER
# ============================================================

echo ""
echo "------------------------------------------------------------"
echo "  LY DISPLAY MANAGER"
echo "------------------------------------------------------------"
echo ""

sudo systemctl enable ly@tty1.service
sudo systemctl disable getty@tty1.service

# Patch Ly config
sudo sed -i 's/^animation = .*/animation = matrix/' /etc/ly/config.ini
sudo sed -i 's/^bigclock = .*/bigclock = en/' /etc/ly/config.ini
sudo sed -i 's/^bigclock_12hr = .*/bigclock_12hr = true/' /etc/ly/config.ini
sudo sed -i 's/^brightness_down_key = .*/brightness_down_key = null/' /etc/ly/config.ini
sudo sed -i 's/^brightness_up_key = .*/brightness_up_key = null/' /etc/ly/config.ini


# ============================================================
#  HYPRLAND + UWSM
# ============================================================

echo ""
echo "------------------------------------------------------------"
echo "  HYPRLAND + UWSM"
echo "------------------------------------------------------------"
echo ""

# Install Hyprland dependencies not covered by packages.list
sudo pacman -S --needed --noconfirm \
  xdg-desktop-portal-hyprland \
  hyprpolkitagent

# Ensure ~/.bash_profile does NOT autostart Hyprland
# (ly handles session start, not bash_profile)
if grep -q "uwsm check may-start" "$HOME/.bash_profile" 2>/dev/null; then
  echo "WARNING: ~/.bash_profile contains uwsm autostart block."
  echo "This should be removed since ly is handling the session."
  echo "Edit ~/.bash_profile manually and remove the uwsm block."
fi


# ============================================================
#  FIREWALL (ufw)
# ============================================================

echo ""
echo "------------------------------------------------------------"
echo "  UFW FIREWALL"
echo "------------------------------------------------------------"
echo ""

sudo ufw default deny incoming
sudo ufw default allow outgoing
sudo ufw enable
sudo systemctl enable ufw


# ============================================================
#  DROPBOX
# ============================================================

echo ""
echo "------------------------------------------------------------"
echo "  DROPBOX"
echo "------------------------------------------------------------"
echo ""

# Packages already installed via packages.list (dropbox, dropbox-cli, etc.)
# Enable autostart
dropbox-cli autostart y

echo ""
echo "NOTE: You must authenticate Dropbox manually after this script finishes."
echo "Run: dropbox-cli start"
echo "Then follow the browser link to log in."
echo ""


# ============================================================
#  NVM + NODE
# ============================================================

echo ""
echo "------------------------------------------------------------"
echo "  NVM + NODE"
echo "------------------------------------------------------------"
echo ""

# Source nvm
source /usr/share/nvm/init-nvm.sh

nvm install node
nvm use node

# Global npm packages
npm install -g nodemon
npm install -g @anthropic-ai/claude-code

echo "Node installed: $(node --version)"
echo "npm installed: $(npm --version)"


# ============================================================
#  LM_SENSORS + COOLERCONTROL
# ============================================================

echo ""
echo "------------------------------------------------------------"
echo "  LM_SENSORS + COOLERCONTROL"
echo "------------------------------------------------------------"
echo ""

sudo sensors-detect --auto
sudo systemctl enable --now coolercontrold

echo ""
echo "NOTE: Review sensors-detect output and run manually if needed:"
echo "  sudo sensors-detect"
echo ""


# ============================================================
#  STEAM (multilib)
# ============================================================

echo ""
echo "------------------------------------------------------------"
echo "  STEAM"
echo "------------------------------------------------------------"
echo ""

# Enable multilib repo if not already enabled
if ! grep -q "^\[multilib\]" /etc/pacman.conf; then
  echo "Enabling multilib repository..."
  sudo sed -i '/^#\[multilib\]/{s/^#//;n;s/^#//}' /etc/pacman.conf
  sudo pacman -Syu --noconfirm
fi

sudo pacman -S --needed --noconfirm steam

echo ""
echo "NOTE: When Steam prompts for Vulkan drivers, select the correct"
echo "one for your GPU (e.g. vulkan-radeon for AMD)."
echo ""


# ============================================================
#  WAYBAR SCRIPTS — MAKE EXECUTABLE
# ============================================================

chmod +x "$HOME/.config/waybar/shutdown.sh"


# ============================================================
#  DONE
# ============================================================

echo ""
echo "============================================"
echo "  Setup complete."
echo ""
echo "  Manual steps remaining — see post-install.md:"
echo "    1. Authenticate Dropbox (dropbox-cli start)"
echo "    2. Generate SSH key and add to GitHub"
echo "    3. Switch dots remote to SSH"
echo "    4. Clone Projects repos (dev_setup.sh)"
echo "    5. Set up KeePassXC vault"
echo "    6. Trezor Suite (AppImage)"
echo "    7. Run: nvm install node && nvm use node (if needed)"
echo "    8. Authenticate claude-code: claude"
echo "    9. Review lm_sensors: sudo sensors-detect"
echo "============================================"
echo ""
