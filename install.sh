#!/usr/bin/env bash
set -Eeuo pipefail

# Run on a fresh, dedicated Ubuntu 24.04 host as root.
: "${SSH_CIDR:?Set SSH_CIDR to your management IPv4 CIDR}"
: "${BBX_EMAIL:?Set BBX_EMAIL to the email accepting BrowserBox terms}"
[[ $EUID == 0 ]] || { echo 'Run as root.' >&2; exit 1; }
[[ $(. /etc/os-release; echo "$ID $VERSION_ID") == 'ubuntu 24.04' ]] || { echo 'Ubuntu 24.04 required.' >&2; exit 1; }
python3 - "$SSH_CIDR" <<'PY'
import ipaddress, sys
network = ipaddress.ip_network(sys.argv[1], strict=False)
if network.version != 4 or network.prefixlen == 0:
    sys.exit('SSH_CIDR must be a restricted IPv4 network')
PY
[[ $BBX_EMAIL =~ ^[^[:space:]@]+@[^[:space:]@]+\.[^[:space:]@]+$ ]] || { echo 'Set a valid BBX_EMAIL.' >&2; exit 1; }
command -v bbx >/dev/null && { echo 'BrowserBox already installed; use a fresh host.' >&2; exit 1; }
id bbx >/dev/null 2>&1 && { echo 'User bbx exists; use a fresh host.' >&2; exit 1; }
export DEBIAN_FRONTEND=noninteractive
apt-get update
apt-get install -y curl ufw sudo
# A fresh host is required: reset removes pre-existing UFW rules.
ufw --force reset
ufw default deny incoming
ufw default allow outgoing
ufw allow from "$SSH_CIDR" to any port 22 proto tcp
ufw --force enable
useradd -m -s /bin/bash bbx
printf 'bbx ALL=(ALL) NOPASSWD:ALL\n' > /etc/sudoers.d/bbx-single-host-tunnel
chmod 0440 /etc/sudoers.d/bbx-single-host-tunnel
visudo -cf /etc/sudoers.d/bbx-single-host-tunnel
restore_ufw() {
  # The installer can add public web rules. Restore the recipe policy even on failure.
  ufw --force reset >/dev/null
  ufw default deny incoming >/dev/null
  ufw default allow outgoing >/dev/null
  ufw allow from "$SSH_CIDR" to any port 22 proto tcp >/dev/null
  ufw --force enable >/dev/null
}
trap restore_ufw EXIT
installer=$(mktemp)
trap 'rm -f "$installer"; restore_ufw' EXIT
curl -fsSL --connect-timeout 15 --max-time 120 https://browserbox.io/install.sh -o "$installer"
chmod 0755 "$installer"
sudo -H -u bbx env BBX_INSTALL_USER=bbx BBX_INSTALL_HOSTNAME=localhost BBX_INSTALL_EMAIL="$BBX_EMAIL" BBX_EXTERNAL_TLS=true BBX_FULL_INSTALL=true bash "$installer" --yes
command -v bbx >/dev/null
restore_ufw
ufw status verbose
echo 'Install complete. Continue with licence certification in README.md.'
