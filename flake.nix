# Useful commands:
# - Update single dep `nix flake lock --update-input nixpkgs`

{
	description = "Configuration for multiple of @hiibolt's systems.";

	inputs = {
		nixpkgs.url = "github:nixos/nixpkgs/nixos-25.11";
		unstable-nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable";
		nixos-wsl.url = "github:nix-community/nixos-wsl";
    	claude-code-nix.url = "github:sadjow/claude-code-nix";
		rust-overlay.url = "github:oxalica/rust-overlay";

		kdiff.url = "github:hiibolt/kdiff";

		# Asahi Linux support for `nuclearbombslick` (kernel, m1n1, U-Boot,
		# firmware loading, audio). Its own nixpkgs (nixos-unstable) is used
		# as-is (no `follows`), since that's the combination upstream builds
		# and tests. There's no binary cache for its kernel, so updating this
		# input means a local kernel build on the Mac.
		apple-silicon.url = "github:nix-community/nixos-apple-silicon";

       	nix-index-database = {
 			url = "github:nix-community/nix-index-database";
      		inputs.nixpkgs.follows = "nixpkgs";
		};
	};

	outputs = inputs@{
		nixpkgs,
		unstable-nixpkgs,
		nixos-wsl,
		nix-index-database,
		claude-code-nix,
		rust-overlay,
		apple-silicon,
		...
	}:
	let
		system = "x86_64-linux";

		globalPkgsConfig = {
			allowUnfree = true;
			pulseaudio = true;
		};
		pkgs = import nixpkgs {
			inherit system;
			overlays = [ rust-overlay.overlays.default ];
			config = globalPkgsConfig;
		};
		unstable-pkgs = import unstable-nixpkgs {
			inherit system;
			overlays = [ ];
			config = globalPkgsConfig;
		};
		config = pkgs.config;
	in
	rec {
		nixosConfigurations.default = nixosConfigurations.nuclearbombconsole;
		nixosConfigurations.nuclearbombwsl = nixpkgs.lib.nixosSystem {
			inherit system;
			specialArgs = {
				inherit inputs;
				inherit unstable-pkgs;
				inherit claude-code-nix;
				enable_vscode = false;
				keyboard = {
					device = "by-path/pci-0000\\:00\\:14.0-usb-0\\:2.2\\:1.1-event-kbd";
				};
			};
			modules = [
				nix-index-database.nixosModules.nix-index
				./nuclearbombwsl/configuration.nix
				nixos-wsl.nixosModules.wsl
			];
		};
		nixosConfigurations.nuclearbombconsole = nixpkgs.lib.nixosSystem {
			inherit system;
			specialArgs = {
				inherit inputs;
				inherit unstable-pkgs;
				inherit claude-code-nix;
				enable_vscode = true;
				keyboard = {
					device = "by-path/platform-i8042-serio-0-event-kbd";
				};
			};
			modules = [
				nix-index-database.nixosModules.nix-index

				./nuclearbombconsole/configuration.nix
			];
		};
		nixosConfigurations.nuclearbombwarhead = nixpkgs.lib.nixosSystem {
			inherit system;
			specialArgs = {
				inherit inputs;
				inherit unstable-pkgs;
				inherit claude-code-nix;
				enable_vscode = true;
				keyboard = {
					device = "by-path/pci-0000\\:00\\:14.0-usb-0\\:2.3\\:1.1-event-kbd";
				};
			};
			modules = [
				nix-index-database.nixosModules.nix-index

				./nuclearbombwarhead/configuration.nix
			];
		};

		# MacBook Air M2 (aarch64) on Asahi Linux via nixos-apple-silicon. Built
		# from that flake's pinned nixpkgs (nixos-unstable), not this flake's
		# `nixpkgs` (25.11): the Apple Silicon module relies on packages
		# (asahi-audio, speakersafetyd, m1n1, avd-fw, ...) at unstable versions.
		nixosConfigurations.nuclearbombslick = apple-silicon.inputs.nixpkgs.lib.nixosSystem {
			system = "aarch64-linux";
			specialArgs = {
				inherit inputs;
				inherit claude-code-nix;
				# `unstable-pkgs` is provided by the host config (_module.args)
				enable_vscode = true;
				keyboard = {
					autodetect = true;
					# MacBook keyboard: physical order right of space is
					# Cmd (rmet) then Opt (ralt), inverted from PC. Flip the
					# semimak remap so right-Cmd acts as Shift.
					swapRight = true;
				};
			};
			modules = [
				# Asahi kernel, boot chain, firmware and sound (adds its own overlay)
				apple-silicon.nixosModules.default

				nix-index-database.nixosModules.nix-index

				./nuclearbombslick/configuration.nix
			];
		};
	};
}
