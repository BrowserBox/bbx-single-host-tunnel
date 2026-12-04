#!/usr/bin/env bash
set -Eeuo pipefail
[[ $EUID == 0 ]] || { echo 'Run as root.' >&2; exit 1; }
[[ ${1:-} == '--delete-browserbox' ]] || { echo 'Destructive: pass --delete-browserbox to remove BrowserBox and the bbx home.' >&2; exit 1; }
restore_ufw() { ufw --force enable >/dev/null; }
trap restore_ufw EXIT
if command -v bbx >/dev/null; then
  # Stop only if running; the status contains no login link.
  status=$(sudo -H -u bbx env BBX_NO_UPDATE=true bbx status --json)
  if printf '%s\n' "$status" | python3 -c 'import json,sys; lines=sys.stdin.read().splitlines(); obj=next(json.loads(x) for x in lines if x.startswith("{")); sys.exit(0 if obj["running"] else 1)'; then
    sudo -H -u bbx env BBX_NO_UPDATE=true bbx stop
  fi
  printf 'yes\nyes\nyes\nyes\nyes\nyes\n' | sudo -H -u bbx env BBX_NO_UPDATE=true bbx uninstall
  # Uninstall can return before its privileged removal finishes.
  for _ in {1..30}; do
    [[ ! -e /usr/local/bin/bbx ]] && break
    sleep 1
  done
  if [[ -e /usr/local/bin/bbx ]]; then echo 'Uninstall did not remove bbx; inspect the host.' >&2; exit 1; fi
fi
rm -f /etc/sudoers.d/bbx-single-host-tunnel /etc/sudoers.d/99-browserbox-bbx
if id bbx >/dev/null 2>&1; then userdel -r bbx; fi
ufw status verbose
echo 'BrowserBox removed; UFW remains enabled.'
