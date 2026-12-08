# PLACEHOLDER - replace with the file `nixos-generate-config --root /mnt`
# writes during install (see the README). It only exists so the flake
# evaluates before then; the device paths below are guesses.
#
# Expected layout, following nixos-apple-silicon's install guide:
#   - root: the new partition in the space freed by the Asahi installer,
#     `mkfs.ext4 -L nixos` (or btrfs, if you'd rather keep subvolumes)
#   - /boot: the EFI system partition the Asahi installer made for this OS
#     (NOT macOS's; find it via /proc/device-tree/chosen/asahi,efi-system-partition)
{ config, lib, pkgs, modulesPath, ... }:

{
  imports =
    [ (modulesPath + "/installer/scan/not-detected.nix")
    ];

  boot.initrd.availableKernelModules = [ "usb_storage" "sdhci_pci" ];
  boot.initrd.kernelModules = [ ];
  boot.kernelModules = [ ];
  boot.extraModulePackages = [ ];

  fileSystems."/" = {
    device = "/dev/disk/by-label/nixos";
    fsType = "ext4";
  };

  fileSystems."/boot" = {
    device = "/dev/disk/by-partuuid/00000000-0000-0000-0000-000000000000";
    fsType = "vfat";
    options = [ "fmask=0022" "dmask=0022" ];
  };

  swapDevices = [ ];

  networking.useDHCP = lib.mkDefault true;
  nixpkgs.hostPlatform = lib.mkDefault "aarch64-linux";
}
