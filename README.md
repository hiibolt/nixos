# NixOS - `nuclearbomb`
Multi-host NixOS configuration for `nuclearbombconsole` (laptop), `nuclearbombslick` (MacBook Air M2), `nuclearbombwsl` (WSL), `nuclearbombwarhead` (desktop), and `nuclearbombsilo` (NFS server).

![image](https://github.com/user-attachments/assets/619f39ba-9237-43a0-8410-93e1924dd682)
![image](https://github.com/user-attachments/assets/2c789cc4-3db1-42d6-9715-0e5656619275)
![image](https://github.com/user-attachments/assets/9316ee93-1018-444c-b386-3bc4a4dbba72)

## Layout
```
common.nix              — shared config (users, shell, kanata, system defaults)
nuclearbombconsole/     — laptop (Intel graphics, Hyprland)
nuclearbombslick/       — MacBook Air M2 (aarch64, Asahi via nixos-apple-silicon, Hyprland)
nuclearbombwsl/         — WSL instance
nuclearbombsilo/        — NFS server
```

## Rebuild
```bash
rb-s   # nixos-rebuild switch
rb-b   # nixos-rebuild boot
```

## Fresh Install
Enter sudo and drop into a shell with the tools you need:
```bash
sudo su
nix-shell -p git
```

Partition and format the target drive (`lsblk` to pick one):
```bash
cd /tmp && git clone https://github.com/hiibolt/nixos.git
parted /dev/<drive> -- mklabel gpt
# ESP, swap, root — see hardware-configuration.nix for the expected layout
nixos-generate-config --no-filesystems --root /mnt
```

Copy config and install:
```bash
rm -rf /mnt/etc/nixos && mv /tmp/nixos /mnt/etc/nixos
nixos-install --root /mnt --flake /mnt/etc/nixos#nuclearbombconsole
reboot
```

## Apple Silicon (`nuclearbombslick`)
Apple Silicon Macs can't use the generic install above. The boot chain comes from the
[Asahi Linux installer](https://github.com/AsahiLinux/asahi-installer), and the hardware support from
[nixos-apple-silicon](https://github.com/nix-community/nixos-apple-silicon) (the `apple-silicon` input in `flake.nix`). Their [install guide](https://github.com/nix-community/nixos-apple-silicon/blob/main/docs/uefi-standalone.md)
is the reference; the short version:

1. Back up macOS and free up space (NixOS with this package set wants ~60 GB).
2. From macOS: `curl https://alx.sh | sh`, shrink macOS, choose **UEFI environment only**.
3. Write the nixos-apple-silicon installer ISO to a USB stick with `dd`, and boot it.
4. Create the root partition in the free space with `sgdisk /dev/nvme0n1 -n 0:0 -s` and format it
   (`mkfs.ext4 -L nixos`). **Don't touch any other partition**: damaging `iBootSystemContainer` or
   `RecoveryOSContainer` can make the Mac unbootable without a DFU restore from another computer.
5. Mount root on `/mnt` and the Asahi-made ESP on `/mnt/boot`
   (`/dev/disk/by-partuuid/$(cat /proc/device-tree/chosen/asahi,efi-system-partition)`).
6. **Stage 1, plain install:** follow the guide as written. Run `nixos-generate-config --root /mnt`, add
   `./apple-silicon-support` + `hardware.asahi.enable = true`, systemd-boot, NetworkManager with
   `wifi.backend = "iwd"`, `git`, a `hiibolt` user and
   `nix.settings.experimental-features = [ "nix-command" "flakes" ];`, then run `nixos-install`. That reuses the USB stick's prebuilt kernel.
   Installing this flake directly from the USB would compile the Asahi kernel in the live system's RAM,
   which the guide warns usually fails.
7. **Stage 2, switch to this flake** from the installed system:
   ```bash
   sudo mv /etc/nixos /etc/nixos.stage1
   sudo git clone -b nuclearbombslick https://github.com/hiibolt/nixos.git /etc/nixos
   sudo cp /etc/nixos.stage1/hardware-configuration.nix /etc/nixos/nuclearbombslick/
   sudo nixos-rebuild boot --flake /etc/nixos#nuclearbombslick
   ```
   Also set `system.stateVersion` in `nuclearbombslick/configuration.nix` to the value Stage 1's
   generated `configuration.nix` used. There's no binary cache for the Asahi kernel, so the rebuild
   compiles it (plug in; expect a while). Reboot; if anything's wrong, pick the Stage 1 generation in the boot menu.

`nix flake update` moves `apple-silicon` along with everything else, and each new Asahi kernel is compiled locally;
use `nix flake update <input>` to update other inputs without it.
Refresh Wi-Fi/webcam firmware by re-running the Asahi installer from macOS and choosing "Rebuild vendor firmware package".

## Imperative Setup
After first boot:
- `gh auth login --insecure-storage`
- `tailscale up`
- Log into Vesktop, Spotify, Librewolf

## Adding a Machine
1. Create a new directory at the repo root (e.g. `nuclearbombnew/`)
2. Run `nixos-generate-config` on the target and drop the result in as `hardware-configuration.nix`
3. Add a `configuration.nix` that imports `../common.nix` and the hardware config
4. Add the host to `flake.nix`
