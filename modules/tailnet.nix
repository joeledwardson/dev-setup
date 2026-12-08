rec {
  # my tailsacle domain
  domain = "rove-lydian.ts.net";
  # e.g. fqdnFor "dev-box" => "dev-box.rove-lydian.ts.net"
  fqdnFor = hostName: "${hostName}.${domain}";
}
