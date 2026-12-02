# create or update an A record in the joels-netflix.com Cloudflare zone, DNS only (not proxied)
# usage: CF_API_TOKEN=... cloudflare-upsert-a <name> <ip>
# https://developers.cloudflare.com/api/resources/dns/subresources/records/
{ writeShellApplication, httpie, jq }:

writeShellApplication {
  name = "cloudflare-upsert-a";
  runtimeInputs = [ httpie jq ];
  text = ''
    recordName="$1"
    recordIp="$2"
    api="https://api.cloudflare.com/client/v4"
    auth="Authorization:Bearer $CF_API_TOKEN"

    zoneId=$(http --check-status --ignore-stdin GET "$api/zones" name==joels-netflix.com "$auth" | jq -r '.result[0].id')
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
