# the skill that tells coding agents how to read the fleet with the phoebe
# installed here, for claude and for the agents that read ~/.agents
{ config, lib, ... }:
let
  skill = "${config.services.phoebe.package}/share/phoebe/skills/phoebe";
in
{
  home-manager.sharedModules = [
    (
      { config, ... }:
      {
        home.file = lib.mkIf (config.home.username != "root") {
          ".claude/skills/phoebe".source = skill;
          ".agents/skills/phoebe".source = skill;
        };
      }
    )
  ];
}
