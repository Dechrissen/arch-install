# Post-Install Checklist

Things that require manual steps after `2-setup.sh` completes.
Do these in order — SSH keys need to come before anything that clones private repos.

---

## 1. Authenticate Dropbox

```bash
dropbox-cli start
```

Follow the browser link that appears to log in to your Dropbox account.
Verify it's running:

```bash
dropbox-cli status
```

A `~/Dropbox` folder should appear and begin syncing.

---

## 2. Generate SSH Key and Add to GitHub

```bash
ssh-keygen -t ed25519 -C "derekcandersen@gmail.com"
eval `ssh-agent -s`
ssh-add ~/.ssh/id_ed25519
ssh-add -l
```

Copy the public key:

```bash
cat ~/.ssh/id_ed25519.pub
```

Go to [https://github.com/settings/keys](https://github.com/settings/keys) and add it.

---

## 3. Switch dots Remote to SSH

Now that your SSH key is set up:

```bash
dots remote set-url origin git@github.com:Dechrissen/dots.git
```

Verify:

```bash
dots remote -v
```

---

## 4. Clone Projects Repos

Make sure SSH is set up first (step 2). Then run:

```bash
bash ~/Projects/dev_setup.sh
```

Or manually — repos clone into `~/Projects/`. Update `dev_setup.sh` to reflect
your current repo list before running.

---

## 5. KeePassXC Vault

Open KeePassXC and connect your existing `.kdbx` vault file.
If restoring from Dropbox, wait for Dropbox to finish syncing first.

> Reminder: clean Dropbox version history for the `.kdbx` file, and verify
> your monthly backup cron job will cover it (`~/Dropbox` → NAS).

---

## 6. Trezor Suite

Trezor uses an AppImage on Arch. FUSE (`fuse2`) is already installed.

1. Download the AppImage from [https://trezor.io/trezor-suite](https://trezor.io/trezor-suite)
2. Click "More" → select the Linux AppImage option
3. Save it, then:

```bash
chmod a+x TrezorSuite-*.AppImage
./TrezorSuite-*.AppImage
```

---

## 7. Yubikey

No working solution on Arch yet. Use Windows or Mac for Yubikey management.

Reference (incomplete): [https://support.yubico.com/s/article/Installing-Yubico-Software-on-Linux](https://support.yubico.com/s/article/Installing-Yubico-Software-on-Linux)

---

## 8. Authenticate claude-code

```bash
claude
```

Follow the prompts to authenticate.

---

## 9. Review lm_sensors

`sensors-detect --auto` runs during setup but auto-detection isn't always complete.
Review and re-run manually if temps or fan speeds look wrong:

```bash
sudo sensors-detect
sensors
```

---

## 10. Node (if nvm didn't fully initialize)

If Node isn't available after reboot, source nvm and reinstall:

```bash
source /usr/share/nvm/init-nvm.sh
nvm install node
nvm use node
```

---

## 11. NAS Mount (if .smbcredentials was missing during setup)

Create `~/.smbcredentials`:

```
username=YOUR_NAS_USERNAME
password=YOUR_NAS_PASSWORD
```

Then:

```bash
sudo mount -a
```

---

## 12. Steam Vulkan Drivers

When launching Steam for the first time it may prompt for Vulkan drivers.
Select the correct one for your GPU:
- AMD → `vulkan-radeon`
- Intel → `vulkan-intel`
- Nvidia → `nvidia`


## Notes
If you do _not_ want Ly session manager, then this will need to be added to `~/.bash_profile` to autostart a Hyprland session for you (Ly handles it otherwise):
```
if uwsm check may-start; then
    exec uwsm start hyprland.desktop
fi
```
