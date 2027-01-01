# Local dictation for the regular desktop hosts. Super+U runs `dictate toggle`
# through configs/hypr/scripts/dictation.sh; see pkgs/dictate/README.md.
{ pkgs, ... }:
{
  environment.systemPackages = [
    (pkgs.callPackage ../pkgs/dictate { })
  ];
}
