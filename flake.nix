{
  description = "Reverse SSH tunnel maintenance tool";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    flake-utils.url = "github:numtide/flake-utils";
  };

  outputs = { self, nixpkgs, flake-utils }:
    flake-utils.lib.eachDefaultSystem (system:
      let
        pkgs = import nixpkgs { inherit system; };
      in {
        devShells.default = pkgs.mkShell {
          packages = [
            pkgs.opentofu
            pkgs.awscli2
            pkgs.autossh
            pkgs.openssh
          ];

          shellHook = ''
            echo "Reverse Shell Maintenance Tool"
            echo ""
            echo "Usage:"
            echo "  tofu init"
            echo "  tofu apply -var='enable_server=true'                              # EC2 only"
            echo "  tofu apply -var='enable_dns=true' -var='dns_target_ip=1.2.3.4'    # DNS only"
            echo "  tofu apply -var='enable_server=true' -var='enable_dns=true'       # Both"
            echo "  tofu destroy                                                       # Tear down"
          '';
        };
      }
    );
}
