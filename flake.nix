{
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.11";
    nixpkgs-unstable.url = "github:NixOS/nixpkgs/nixos-unstable";

    agenix = {
      url = "github:ryantm/agenix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # The game sources are pinned here rather than in the module's own lock, so
    # updating them is a lock bump in this repo. Like everything AzerothCore,
    # they are left out of the weekly bump (update-lock.yml): new commits
    # bring schema changes the worldserver applies to the databases on start.
    azerothcore = {
      url = "github:mhutter/azerothcore-playerbots-nix";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.azerothcore-src.follows = "azerothcore-src";
      inputs.mod-playerbots-src.follows = "mod-playerbots-src";
    };
    # The two move in lockstep, as the mod-playerbots wiki demands.
    azerothcore-src = {
      url = "github:mod-playerbots/azerothcore-wotlk/Playerbot";
      flake = false;
    };
    mod-playerbots-src = {
      url = "github:mod-playerbots/mod-playerbots/master";
      flake = false;
    };

    disko = {
      url = "github:nix-community/disko";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    docspell = {
      url = "github:eikek/docspell";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.devshell-tools.follows = "";
    };

    impermanence = {
      url = "github:nix-community/impermanence";
      inputs.home-manager.follows = "";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    ### Azerothcore Mods
    mod-ah-bot-plus = {
      url = "github:NathanHandley/mod-ah-bot-plus";
      flake = false;
    };
    mod-individual-progression = {
      url = "github:ZhengPeiRu21/mod-individual-progression";
      flake = false;
    };
  };

  outputs =
    {
      self,
      nixpkgs,
      nixpkgs-unstable,
      agenix,
      azerothcore,
      azerothcore-src,
      mod-playerbots-src,
      disko,
      docspell,
      impermanence,
      mod-ah-bot-plus,
      mod-individual-progression,
    }:
    let
      system = "x86_64-linux";
      pkgs = import nixpkgs {
        inherit system;

        overlays = [
          docspell.overlays.default
          (final: prev: {
            unstable = import nixpkgs-unstable { inherit system; };
          })
        ];
        ## Add allowed "unfree" packages here
        # config.allowUnfreePredicate = pkg: builtins.elem (nixpkgs.lib.getname pkg) [ ];
      };

    in
    {
      devShells.${system}.default = pkgs.mkShell {
        packages = [
          agenix.packages.${system}.default
          pkgs.apt-dater
        ];

        # apt-dater validates hosts.xml against a DTD it ships; the generator
        # (ansible/playbooks/apt-dater.yml) reads this to write the DOCTYPE.
        APT_DATER_DTD_ROOT = "${pkgs.apt-dater}/share/xml/schema/apt-dater";
      };

      nixosConfigurations.rhea = nixpkgs.lib.nixosSystem {
        inherit pkgs system;

        modules = [
          ./nixos
          agenix.nixosModules.default
          azerothcore.nixosModules.default
          disko.nixosModules.disko
          docspell.nixosModules.default
          impermanence.nixosModules.default
        ];

        specialArgs = {
          username = "mh";
          sshPublicKeys = [
            "ssh-mldsa44-ed25519 AAAAE3NzaC1tbGRzYTQ0LWVkMjU1MTkAAAVATB85wBqY8wfhG/ly8DRgGKsWge3yv91RwZFKKgx9QSO+nG9Pdkgb8nawqu4SHN8gWFmO6+mJ+49k202DRCY+1gwhDPBWINpdLfyxNznrWxLNjIIUDKOPklCb0xfGSFp7IEAVjdZ/PgptLxfjqdV0PLedtmuCKlAb11R934DPj3dy1c8nPbO/w+1lh1rqAGJtx9V6x/Des3ygL1D4oVj6sqsvP1FersWPVH62Cb7D184FIrgrUXZH1fMbnjy4zYNKuURWNaNuezEmr3A58e/gyNseuBeG5hdFRuqMloNAqg/Dnd/SQLsFZk7TbnbiKAJ+/y62dJjctQnp5Ntm+rm6R1MzdmBZhb4niHeXnybllLe+k37Qphlvhg6oOtk2zU7QeYXdZ/+OmThWhX1a4Hy8kNG3Vel+MDBjQNkNz8JDxbxzk29H7Qyhz0grYF+4WCMT4+pHWpEusTGYbBEdW8Bxf3QIZaD/C2uhJFSMYFyftG9N8C7AxQx0eoWWaU99e+TDYIsGmG+pPupLBDXLn8c4kqDxPaV/d6L3e6TJUFxuBhrgklx/mWu4KDn5pjpAd9AnGvgxxZ0Yac4Xg/95hxa9yj94C/QmEp5enKeNsFqfpsy6GOaXTy+ZxpyW/rUW89dTI2f2WwRijVr5XEQKsCE7ZPkQouXl9SPLNkVeVoVMdqWyjKOv1TLy+uTXBocCDpiAUUgCJJffPtr+fMJVK2VKJ2ytj7OL6C5ihXLK2Hgowo/yfwOlPoZJFvNO1w0HVgX6KaAnpSbBnZalxVGbfq872XfeR1KN1H0bkMsnVsXSnusqjgaHTe1CE0716RGYQFjOGqSdhFP0oNDRo8LRu+q3NthODy7p8weMQtmXbatCOcnwQ+KERBnaLtzjXZpGjQdAdc3SB+LO+dHIx4gatNqXraHVKyAkJtEP+7Ia52fUmCOs1TP1CEGuDL7IxUPqHgg94exys67ruBK35QdCBt6tMdgz6lqzxEITu3JE26IwNCE4wQH2oSXrjuCujolkyqEYHYUpO2OacFVNGigbIatk0OMq2YXK+TcYnvpITbuhh+BKNf+AiwSzQYEXrOZjKlr/bl1EU76F6qJWUtxNQsFaHVmsMxLHnPAUA9qKza8ROqxbX7ezbTuYMKccO76Se1VqnkRVjAbzcGCWI7gquKstS6yrFHqw54DxQ7N972p4xNk7MriE7WccKQqjC6lKqwEzNvCxFFCMWf2XNjX0NLua6LhKT/+Vwqzo2xeDK4yUi1au7kIxWhlsK2tUV2HSnn4smwaN0ZbfGAf3GqEK+QnzccH/bmbA1TxYXHRzXBbk9Ixkrz9YOOwFd4mn03kVibgXnx63W7uOBuOHEyB00h/05ikFhDvtl5XF3Nm0PzA8bsbohefcg0znrflQ+WfSHNI/tjU7QW5MTCjtqOTKvAbdsbbpg5W36SWQo4/NMnFsRFxl8QI+M2Y2vQCopeE1VRcr8Vm+duylOpqdBT1CaJ2PHeSsKLd5N4KiGi/XMJvQuEBDNbOnIgbtWDcfF3GH1gOuvt8kyMvDgOa514o8a45nO6lmyZroWUeknadqNZxy2vj8Zwf6JLnEplzJFKMZcXbNN8xo9pVVvTFCCWU4abNEZE3hHPZjuB4VkYQ0jRAK5a5W7s8/A5sWcEDYzN3UmXr0FCkaWzGGzk6aoAn5wRO5KfKmU3EgPZRmCsA9vsZZnE+xN9OIyQyytYyLQuEYpzGd886ZlooYlTitqdH0LodAt4bUuGolXHj/A6l9trtnEJSf7iMp3xM4A5FmUgyrvC7v" # mh@rotz2027pq
          ];
          persist = "/nix/persist";
          # Sources compiled into the worldserver: services.azerothcore.extraModules
          azerothcoreModules = { inherit mod-ah-bot-plus mod-individual-progression; };
        };
      };

      formatter.${system} = pkgs.nixfmt;
    };
}
