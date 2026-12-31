# ##
### To add a new secret:
### 1. add it to the list at the bottom of this file
### 2. cd into this `secrets` dir and run `agenix -e <SECRET_NAME>.age` to insert its value
### 3. run task secrets:update to re-key all secrets
### 4. add it to the list in ../modules/nixos-secrets.nix and add it to the list of names to be automatically added to each host
let
  inherit (import ./host-keys.nix) trustedKeys allKeys sandboxHosts;
in
{
  # NOTE: these universal token + key must be be one-off grabbed from beszel dashboard, not possible to scaffold with nixos 😠
  "beszel-agent-env.age".publicKeys = allKeys;
  # same again for the work hub on worker207 (https://beszel.joels-stuff.co.uk), KEY= and TOKEN= lines
  # KEY: `sudo ssh-keygen -y -f /var/lib/private/beszel-hub/beszel_data/id_ed25519` on worker207
  # TOKEN: universal token from /settings/tokens
  "beszel-work-agent-env.age".publicKeys = allKeys;
  # ollama cloud API key (paid subscription) - grabbed from here https://ollama.com/settings/keys
  "ollama-api-key.age".publicKeys = allKeys;
  # env file for the litellm proxy - holds these secrets, as KEY=value lines:
  # 1. LITELLM_MASTER_KEY - the key clients must send to use the proxy at all.
  #    make one with `openssl rand -hex 24` and put sk- on the front
  # 2. OPENROUTER_API_KEY - lets the proxy call hosted models (qwen3-coder).
  #    grab from https://openrouter.ai/keys (prepaid credits, one key = many models)
  "litellm-env.age".publicKeys = allKeys;

  # ENV file for sparkyfitness secrets deployment
  "sparkyfitness-secrets.age".publicKeys = allKeys;

  # gatus env file, KEY=value lines (systemd EnvironmentFile syntax):
  # 1. TELEGRAM_BOT_TOKEN - from @BotFather on telegram (i.e. its API key)
  # 2. TELEGRAM_CHAT_ID - ID of chat (bot needs permissions) - I did #1 create channel #2 add bot as admin to channel #3 call curl "https://api.telegram.org.bot/api$BOT_TOKEN/getUpdates" to get ID
  # 3. GATUS_BACKUP_TOKEN - random hex key (for pi to authenticate)
  # RunWisp on worker207 also reads 1 + 2 to post agent alerts to the same channel
  "gatus-env.age".publicKeys = allKeys;

  # unstructured plain text file for sparkyfitness related secrets
  "sparkyfitness-manual.age".publicKeys = allKeys;
  # created from the dashboard (cant drive declaratively)
  "sparkyfitness-api-key.age".publicKeys = allKeys;

  # telegram bot for sparkyfitness (~/calories-app)
  # 1. telegram-token - API token from the sparkyfitness bot i create (see @botfather)
  # 3. allowed-id - my telegram ID (so no one else can message my bot, get from @rawdatabot)
  "sparky-bot-telegram-token.age".publicKeys = allKeys;
  "sparky-bot-allowed-id.age".publicKeys = allKeys;

  # matrix registration secret key - just a generated random string
  "matrix-registration.age".publicKeys = allKeys;

  # telegram secrets - API ID + hash (from app) and "shared secret" (must match `as_token` from doublepuppet)
  # NOTE: telegram app must be created via https://my.telegram.org/apps
  "mautrix-telegram-env.age".publicKeys = allKeys;

  # the doublepuppet.yaml appservice registration (as_token + hs_token).
  "matrix-doublepuppet.age".publicKeys = allKeys;
  # DOUBLEPUPPET_AS_TOKEN=<same as_token> for the Go bridges.
  "matrix-doublepuppet-env.age".publicKeys = allKeys;
  # copy of matrix-doublepuppet.age for the work server: same tokens, regex '@jollof:work\.jollof\.chat'
  "matrix-doublepuppet-work.age".publicKeys = allKeys;

  # imessage bridge on macos, configured for bluebubbles (use same password as mac app) and dest => joel-desktop-work (work.jollof.chat)
  # NOTE: if synapse host URL changes, must be changed in this file (homeserver address: matrix.joels-stuff.co.uk)
  "mautrix-imessage-config.age".publicKeys = allKeys;
  # The registration URL points back to the Mac bridge, not the homeserver (host: mac-mini.joels-stuff.co.uk).
  "mautrix-imessage-registration.age".publicKeys = allKeys;

  # sandbox machine credentials (joels-claude-bot accounts)
  # tailscale auth key, reusable, tagged tag:sandbox - created 2026-12-08, expires within 90 days (see https://console.tailscale.com/admin/settings/keys)
  "sandbox-tailscale-authkey.age".publicKeys = allKeys;
  # github classic API token for joels-claude-bot
  "sandbox-github-token.age".publicKeys = allKeys;
  # gitlab API (all access) token for joels-claude-bot - expires 21-05-2027
  "sandbox-gitlab-token.age".publicKeys = allKeys;

  # travel account logins, readable on trusted and sandbox NixOS hosts
  "travel-logins.age".publicKeys = allKeys;
  # supermarket logins for the weekly shop (~/openknowledge/larder), KEY=value lines:
  # OCADO_EMAIL, OCADO_PASSWORD, SAINSBURYS_USERNAME, SAINSBURYS_PASSWORD
  "shopping-logins.age".publicKeys = allKeys;
  # Companies House REST API key for ~/politician-trading-research (MP company matching), KEY=value lines:
  # COMPANIES_HOUSE_API_KEY, COMPANIES_HOUSE_KEY_NAME, COMPANIES_HOUSE_ALLOWED_IPS
  # created at https://developer.company-information.service.gov.uk/manage-applications (REST key, IP-restricted)
  "companies-house-env.age".publicKeys = allKeys;

  # Sounding's Awice freight queries on dev-box use AWICE_APP_KEY and AWICE_APP_SECRET.
  "awice-env.age".publicKeys = [ sandboxHosts.dev-box ];

  # nixflix media server secrets (randomly generated keys for seeding)
  "nixflix-sonarr-apikey.age".publicKeys = allKeys;
  "nixflix-sonarr-password.age".publicKeys = allKeys;
  "nixflix-radarr-apikey.age".publicKeys = allKeys;
  "nixflix-radarr-password.age".publicKeys = allKeys;
  "nixflix-lidarr-apikey.age".publicKeys = allKeys;
  "nixflix-lidarr-password.age".publicKeys = allKeys;
  "nixflix-prowlarr-apikey.age".publicKeys = allKeys;
  "nixflix-prowlarr-password.age".publicKeys = allKeys;
  "nixflix-jellyfin-apikey.age".publicKeys = allKeys;
  "nixflix-jellyfin-admin-password.age".publicKeys = allKeys;
  "nixflix-seerr-apikey.age".publicKeys = allKeys;
  "nixflix-sabnzbd-apikey.age".publicKeys = allKeys;
  "nixflix-sabnzbd-nzbkey.age".publicKeys = allKeys;
  "nixflix-sabnzbd-username.age".publicKeys = allKeys;
  "nixflix-sabnzbd-password.age".publicKeys = allKeys;

  # nixflix media server secrets (real credentials from external services)
  "nixflix-usenet-eweka-username.age".publicKeys = allKeys;
  "nixflix-usenet-eweka-password.age".publicKeys = allKeys;
  "nixflix-indexer-nzbgeek.age".publicKeys = allKeys;

  # cloudflare token for caddy on streaming-server (DNS challenge)
  "caddy-cloudflare-env.age".publicKeys = allKeys;
  # work cloudflare token for caddy on worker207, KEY=value line: CF_API_TOKEN
  # account "joel octane cloudflare", zone policy: Zone Read + DNS Edit on joels-stuff.co.uk
  "work-cloudflare-env.age".publicKeys = allKeys;

  # paseo daemon login, KEY=value line: PASEO_PASSWORD - random, `openssl rand -hex 24`
  "paseo-env.age".publicKeys = allKeys;
  # Keep the portable Surface out of the shared host trust groups.
  "surface-pro-paseo-env.age".publicKeys = trustedKeys ++ [
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIAIByDJEXEIR95N4toNpXh9WOOgGdkOt98ah+K/NC2F5 root@surface-pro"
  ];

  # client ID and secret for gcalcli, on my personal google account
  # Createdvia the GCP clients portal https://console.cloud.google.com/auth/clients
  # needs my personal email adding as "test user" in audience: https://console.cloud.google.com/auth/audience
  "gcal-client-id.age".publicKeys = trustedKeys;
  "gcal-client-secret.age".publicKeys = trustedKeys;

}
