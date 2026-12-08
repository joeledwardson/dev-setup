# public ssh host keys for each machine
rec {
  trustedHosts = {
    joel-desktop-work = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAINOUujKLUo4lCJuepHQ7KGfsy1xQFjkfWNazCq6wTmxy root@desktop-work";
    jollof-home = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIP3UaYy3igve5yJdZ+rZpvHairlg94nrIPcDraHkTS6s root@jollof-home";
    joel-degen-laptop = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIA1sMqmmvFD78J7V7UmviGuAz16jhmv8ZC6QAd+gQ2Ey root@degen-work";
    degen-home = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIEXl8q4NTmgWA0lJax2zg9HbXWFkOzGoOQx15SGA782w root@degen-home";
    joel-wfh-rdp = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIPiMxYHblJ088P6Ny0mKpqP5rT+MCr3TCUt1HGRsLEoc root@joel-wfh-rdp";
    joels-mac-mini = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIOjWfjNa/8vfdLCJTnnaYnaLxOlJfLyu4PEk0VzQApQj";
  };

  sandboxHosts = {
    streaming-server = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIMUkogBNkR3QnTAxF4zKoCjdp1G0mp1rcD6e9X1H+BtD root@streaming-server";
    dev-box = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIA1J/G2/YjGhh4WlNdpvcc18HauNoiSEJRjeYs1DC0ce root@dev-box";
    worker207 = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAII7r/NHO2TiSXW5LHA3S/VQVUmOeNtS2WNdKr6sH7ZO8 root@worker207";
  };

  # Every managed device.
  allHosts = trustedHosts // sandboxHosts;

  # Just the keys, for agenix recipients and authorizedKeys.
  trustedKeys = builtins.attrValues trustedHosts;
  # Used for shared secrets and fallback SSH login to sandbox machines.
  allKeys = builtins.attrValues allHosts;

  # for programs.ssh.knownHosts, so ssh can check it's the right machine
  allKnownHosts = builtins.mapAttrs (hostName: publicKey: { inherit publicKey; }) allHosts;
  sandboxKnownHosts = builtins.mapAttrs (hostName: publicKey: { inherit publicKey; }) sandboxHosts;
}
