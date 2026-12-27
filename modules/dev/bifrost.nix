# the skill that tells coding agents how to use the bifrost installed here, for
# claude and for the agents that read ~/.agents
{ config, lib, ... }:
let
  skill = "${config.programs.bifrost.package}/share/bifrost/skills/bifrost";
in
{
  home-manager.sharedModules = [
    (
      { config, ... }:
      {
        home.file = lib.mkIf (config.home.username != "root") {
          ".claude/skills/bifrost".source = skill;
          ".agents/skills/bifrost".source = skill;
        };
      }
    )
  ];
}
