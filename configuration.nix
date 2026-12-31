# NixOS configuration for the ASUS ROG Flow Z13 (GZ302EA)
# Example for the move to NixOS 26.11. Based on the current
# /etc/nixos/configuration.nix (26.05). Lines marked "CHANGED" differ from it.

{ config, pkgs, ... }:

{
  imports = [ ./hardware-configuration.nix ];

  # ---------------------------------------------------------------- Boot
  boot.loader = {
    efi.canTouchEfiVariables = true;
    grub = {
      enable = true;
      efiSupport = true;
      device = "nodev";
      useOSProber = true;
    };
  };

  # The newest kernel gives the best support for Strix Halo (Ryzen AI Max+ 395 / Radeon 8060S)
  boot.kernelPackages = pkgs.linuxPackages_latest;
  boot.supportedFilesystems = [ "ntfs" ];
  boot.kernelModules = [ "ntsync" ];  

  nix.settings.experimental-features = [ "nix-command" "flakes" ];

  # CHANGED: clean out old generations automatically so the 98 GB root disk doesn't fill up
  nix.gc = {
    automatic = true;
    dates = "weekly";
    options = "--delete-older-than 14d";
  };
  nix.settings.auto-optimise-store = true;

  # ---------------------------------------------------------------- Storage
  fileSystems."/run/media/flow/Storage" = {
    # CHANGED: the old UUID was missing its last character ("...79DD" -> "...79DDC"),
    # so the drive was never mounted ("nofail" hid the error).
    device = "/dev/disk/by-uuid/45E63B495E679DDC";
    fsType = "ntfs-3g";
    options = [ "uid=1000" "gid=100" "rw" "user" "exec" "umask=000" "nofail" ];
    # CHANGED: gid 1000 -> 100 ("users"); flow has no group 1000
  };

  # ---------------------------------------------------------------- Hardware
  hardware.sensor.iio.enable = true;        # screen auto-rotation
  hardware.cpu.x86.msr.enable = true;       # for turbostat
  hardware.bluetooth = {
    enable = true;
    powerOnBoot = true;
  };

  # ---------------------------------------------------------------- Network / locale
  networking.hostName = "nixos";
  networking.networkmanager.enable = true;
  networking.firewall.enable = true;

  time.timeZone = "America/Los_Angeles";
  i18n.defaultLocale = "en_US.UTF-8";
  # (The extraLocaleSettings block was dropped: each entry only repeated en_US.UTF-8,
  #  which defaultLocale already covers.)

  # ---------------------------------------------------------------- Desktop (KDE Plasma 6, Wayland)
  services.desktopManager.plasma6.enable = true;
  # No KDE mail/calendar apps (KMail, Kontact, KTnef, Merkuro, import wizard)
  programs.kde-pim.enable = false;
  environment.plasma6.excludePackages = with pkgs.kdePackages; [ elisa qrca ];
  # KWrite is part of the Kate package, so remove only its launcher and command
  environment.extraSetup = ''
    rm -f $out/share/applications/org.kde.kwrite.desktop $out/bin/kwrite
  '';
    services.desktopManager.gnome.enable = true;

  # No default GNOME apps
  services.gnome.core-apps.enable = false;
  services.gnome.core-developer-tools.enable = false;
  services.gnome.games.enable = false;
  services.gnome.gnome-initial-setup.enable = false;
  environment.gnome.excludePackages = with pkgs; [ gnome-tour gnome-user-docs ];

  # Keep GNOME from taking over text input in KDE (on-screen keyboard)
  i18n.inputMethod.enable = false;
  services.displayManager.gdm.enable = true;
  #services.displayManager.sddm = {
  #  enable = true;
  #  wayland.enable = true;
  #};
  services.xserver.xkb = {
    layout = "us";
    variant = "";
  };

  # ---------------------------------------------------------------- Audio / printing
  services.pulseaudio.enable = false;
  security.rtkit.enable = true;
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    alsa.support32Bit = true;
    pulse.enable = true;
  };
  services.printing.enable = true;

  # ---------------------------------------------------------------- User
  users.users.flow = {
    isNormalUser = true;
    description = "flow";
    # CHANGED: added libvirtd so virt-manager works without root
    extraGroups = [ "networkmanager" "wheel" "libvirtd" ];
  };

  programs.fish.enable = true;

  # ---------------------------------------------------------------- Running outside binaries
  programs.nix-ld.enable = true;
  programs.appimage = {
    enable = true;
    binfmt = true;
  };

  nixpkgs.config.allowUnfree = true;

  # ---------------------------------------------------------------- Packages
  environment.systemPackages = with pkgs; [
    vim
    wget
    gnome-disk-utility
    gnome-text-editor
    nautilus
    distrobox
    uv
    #virt-manager
    # CHANGED: turbostat now matches the running kernel (it came from 6.1 before)
    config.boot.kernelPackages.turbostat
    # Removed: fish (programs.fish installs it), mullvad-vpn (the service installs it),
    # libvirt and qemu (virtualisation.libvirtd installs them),
    # gnome-tweaks (it does nothing in KDE)
  ];

  # ---------------------------------------------------------------- Services
  services.mullvad-vpn.enable = true;
  services.udisks2.enable = true;
  security.polkit.enable = true;

  services.flatpak.enable = true;
  systemd.services.flatpak-repo = {
    wantedBy = [ "multi-user.target" ];
    path = [ pkgs.flatpak ];
    script = ''
      flatpak remote-add --if-not-exists flathub https://flathub.org/repo/flathub.flatpakrepo
    '';
  };

  # ---------------------------------------------------------------- Virtualisation
  virtualisation.libvirtd = {
    enable = true;
    qemu = {
      runAsRoot = true;
      swtpm.enable = true;
    };
  };
  virtualisation.podman = {
    enable = true;
    dockerCompat = true;
  };
  virtualisation.spiceUSBRedirection.enable = true;
  virtualisation.waydroid.enable = true; 
  virtualisation.waydroid.package = pkgs.waydroid-nftables;
  # ---------------------------------------------------------------- Gaming
  programs.steam.enable = true;

  # ---------------------------------------------------------------- State version
  # Leave this at 26.05. It records the release the system was FIRST installed with,
  # not the one it runs now. Changing it can break stateful services.
  system.stateVersion = "26.05";
}
