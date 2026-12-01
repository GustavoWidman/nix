{
  lib,
  pkgs,
  ...
}:
let
  inherit (lib) mkAliasOptionModule mkConst;

  # the machine's own age identity, a post-quantum ML-KEM-768 + X25519 key
  # (`age-keygen -pq`), with its recipient beside it in host_key.pub
  path = "/etc/age/host_key";
in
{
  imports = [ (mkAliasOptionModule [ "secrets" ] [ "age" "secrets" ]) ];

  options.age.hostKey = {
    path = mkConst path;

    # writes the key when the machine has none, and its recipient whenever
    # host_key.pub does not match it. runs as root before agenix decrypts:
    # modules/linux/agenix.nix and modules/macos/agenix.nix call it
    create = mkConst (
      pkgs.writeShellApplication {
        name = "age-host-key";
        runtimeInputs = [
          pkgs.age
          pkgs.coreutils
        ];
        text = ''
          key=${path}
          dir=$(dirname "$key")
          install -d -m 0755 "$dir"

          if [ ! -s "$key" ]; then
            tmp=$(mktemp "$dir/.host_key.XXXXXX")
            trap 'rm -f "$tmp"' EXIT
            age-keygen -pq > "$tmp" 2> /dev/null
            chmod 0400 "$tmp"
            mv "$tmp" "$key"
            trap - EXIT
          fi

          recipient=$(age-keygen -y "$key")
          if [ "$(cat "$key.pub" 2> /dev/null)" != "$recipient" ]; then
            printf '%s\n' "$recipient" > "$key.pub.tmp"
            chmod 0444 "$key.pub.tmp"
            mv "$key.pub.tmp" "$key.pub"
          fi
        '';
      }
    );
  };

  # every secret is encrypted to these keys, and to no ssh host key
  config.age.identityPaths = [ path ];
}
