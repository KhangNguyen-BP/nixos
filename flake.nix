{
  description = "NixOS and Home Manager configuration";

  # flake.lock records the exact versions. "nix flake update" moves to the newest ones.
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.11";
    home-manager = {
      url = "github:nix-community/home-manager/release-26.11";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = { nixpkgs, home-manager, ... }: {
    # System: nixos-rebuild switch --sudo --flake ~/nixos
    # The name is the machine's hostname. For another machine, add an entry with its
    # own configuration.nix and hardware-configuration.nix.
    nixosConfigurations.nixos = nixpkgs.lib.nixosSystem {
      modules = [ ./configuration.nix ];
    };

    # Home: home-manager switch
    homeConfigurations.flow = home-manager.lib.homeManagerConfiguration {
      pkgs = nixpkgs.legacyPackages.x86_64-linux;
      modules = [ ./home.nix ];
    };
  };
}
