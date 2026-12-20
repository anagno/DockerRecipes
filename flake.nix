{
  description = "Dev environment with Ansible and Kubernetes tooling to manage the cluster";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.11";
  };

  outputs =
    { self, nixpkgs }:
    let
      supportedSystems = [ "x86_64-linux" ];
      forEachSupportedSystem =
        f:
        nixpkgs.lib.genAttrs supportedSystems (
          system:
          f {
            pkgs = nixpkgs.legacyPackages.${system};
          }
        );
    in
    {
      devShells = forEachSupportedSystem (
        { pkgs }:
        let
          # Full Ansible (ships the community collections used in this repo:
          # kubernetes.core, community.general, ansible.posix) together with the
          # Python libraries required by the kubernetes.core modules.
          pythonEnv = pkgs.python3.withPackages (
            ps: with ps; [
              ansible
              kubernetes
              jsonpatch
              jmespath
              netaddr
            ]
          );
          sshTools =
            map
              (
                program:
                pkgs.writeShellScriptBin program ''
                  if [ -f "$HOME/.ssh/config" ]; then
                    exec ${pkgs.openssh}/bin/${program} -F "$HOME/.ssh/config" "$@"
                  else
                    exec ${pkgs.openssh}/bin/${program} "$@"
                  fi
                ''
              )
              [
                "ssh"
                "sftp"
                "scp"
              ];
        in
        {
          default = pkgs.mkShell {
            packages = [
              pythonEnv
              pkgs.ansible-lint
              pkgs.jq
              pkgs.xclip

              # Kubernetes tooling (helm is also needed by kubernetes.core.helm)
              pkgs.kubectl
              pkgs.cmctl
              pkgs.kubernetes-helm
              pkgs.k9s
            ]
            ++ sshTools
            ++ [
              # Needed by Ansible to reach the nodes
              pkgs.openssh
              pkgs.sshpass
            ];

            shellHook = ''
              echo "Cluster management shell"
              echo "  $(ansible --version | head -n1)"
              echo "  kubectl $(kubectl version --client 2>/dev/null | head -n1)"
              echo "  $(helm version --short)"
            '';
          };
        }
      );
    };
}
