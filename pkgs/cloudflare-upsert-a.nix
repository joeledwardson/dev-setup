# create or update an A record in a Cloudflare zone, DNS only (not proxied)
# usage: CF_API_TOKEN=... cloudflare-upsert-a <zone> <name> <ip>
# e.g. cloudflare-upsert-a joels-stuff.co.uk '*.joels-stuff.co.uk' 10.144.50.107
# https://developers.cloudflare.com/api/resources/dns/subresources/records/
{ writeShellApplication, httpie, jq }:

writeShellApplication {
  name = "cloudflare-upsert-a";
  runtimeInputs = [ httpie jq ];
  text = ''
    zoneName="$1"
    recordName="$2"
    recordIp="$3"
    api="https://api.cloudflare.com/client/v4"
    auth="Authorization:Bearer $CF_API_TOKEN"

    zoneId=$(http --check-status --ignore-stdin GET "$api/zones" name=="$zoneName" "$auth" | jq -r '.result[0].id')
    recordId=$(http --check-status --ignore-stdin GET "$api/zones/$zoneId/dns_records" type==A name=="$recordName" "$auth" | jq -r '.result[0].id // empty')

    if [ -z "$recordId" ]; then
      http --check-status --ignore-stdin POST "$api/zones/$zoneId/dns_records" "$auth" \
        type=A name="$recordName" content="$recordIp" ttl:=300 proxied:=false
    else
      http --check-status --ignore-stdin PUT "$api/zones/$zoneId/dns_records/$recordId" "$auth" \
        type=A name="$recordName" content="$recordIp" ttl:=300 proxied:=false
    fi
  '';
}
