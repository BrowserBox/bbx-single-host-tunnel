# BrowserBox on one host through a quick tunnel

**Need a BrowserBox key for this host?** [**Get your product key**](https://browserbox.io/go/gh-recipe-tunnel-readme-key?to=evaluate). BrowserBox will not start without one. Commercial is $119/seat/year. To try it first: $20/seat for 7 days with any email (refunded when you buy), or $5 for 14 days with a company domain.

**Draft: the licensed tunnel returned HTTP 200, but the SSH-only UFW check failed.** On a disposable Ubuntu 24.04 host on 2026-12-04, installation, certification, tunnel startup, an external HTTPS request to the private login link, and teardown completed. Starting BrowserBox added public UFW allow rules for TCP 8886-8890 on IPv4 and IPv6; those rules remained after teardown. An independent provider firewall was configured to deny those inbound ports throughout. A browser session, audio, and DevTools were not tested.

See the [guide to running browser agents on your own server](https://browserbox.io/guides/run-browser-agents-own-server).

This recipe uses a dedicated Ubuntu 24.04 VPS and BrowserBox's `bbx cf-run` command, which starts a Cloudflare quick tunnel using `cloudflared`. No Cloudflare account or domain is required. The tunnel URL is public to anyone who has it; the BrowserBox login link contains a reusable bearer token. Keep it private. Quick tunnels are temporary, change address on restart, and are intended for testing, not production. See [Cloudflare's quick tunnel limits](https://developers.cloudflare.com/tunnel/get-started/quick-tunnels/).

## Before starting

- Use a fresh, dedicated Ubuntu 24.04 host with root SSH access. Verify its SSH host key through your provider. This script resets UFW rules, creates a `bbx` account with passwordless sudo, installs packages and may upgrade the OS. BrowserBox's installer email records agreement to the [BrowserBox terms](https://github.com/BrowserBox/BrowserBox/blob/main/LICENSE.md).
- Configure an **independent provider firewall before installing**, for both IPv4 and IPv6: allow inbound TCP 22 only from your management network and deny all other inbound traffic. Permit outbound traffic needed for packages, BrowserBox licensing, and Cloudflare Tunnel. Do not open BrowserBox ports. BrowserBox v21.0.3 can disable UFW during `bbx stop`; the independent firewall prevents a gap when UFW is disabled, even if SSH fails. Check the [installation firewall warning](https://docs.browserbox.io/installation/).
- Set `SSH_CIDR` below to your actual fixed management IPv4 network, for example `203.0.113.7/32`. The recipe enables UFW default deny incoming on IPv4 and IPv6 and opens SSH only from this IPv4 CIDR. If your management IP changes, use the provider console to repair the rule. Review outbound requirements in the [installation guide](https://docs.browserbox.io/installation/).

## Install

From this folder on your management machine, copy the files and connect:

```sh
scp -r . root@YOUR_VPS_IPV4:/root/bbx-single-host-tunnel
ssh root@YOUR_VPS_IPV4
cd /root/bbx-single-host-tunnel
```

On the host as root:

```sh
export SSH_CIDR='203.0.113.7/32'  # replace with your management network
export BBX_EMAIL='operator@example.com' # replace with your email
bash install.sh
```

Expected final lines include `Status: active`, `deny (incoming)` and `Install complete. Continue with licence certification in README.md.` The installer runs as the `bbx` service account with `BBX_EXTERNAL_TLS=true`; an earlier root-invoked installer omitted that setting during its account handoff. If it fails, inspect its output and retain the independent firewall. The installer added public 80/443 UFW rules in our test. The script resets UFW to the SSH-only policy after installation and on exit; this reset briefly disables UFW, and an abrupt host failure can prevent its exit handler from running. The independent provider firewall is required throughout.

## Certify and start

These commands require a valid key. On the host:

```sh
sudo -iu bbx
read -r -s -p 'BrowserBox licence key: ' BBX_LICENSE_KEY; echo
bbx certify "$BBX_LICENSE_KEY"
unset BBX_LICENSE_KEY
BBX_EXTERNAL_TLS=true bbx cf-run --port 8888 --background
```

`bbx certify` passes the key as a process argument briefly; restrict access to the host and process list. Wait for the tunnel to start, then inspect the private link locally as the `bbx` user:

```sh
cat ~/.config/dosaygo/bbpro/login.link
```

Expected: an HTTPS login link on `trycloudflare.com` containing a token. Do not paste it into logs or tickets. Open it from another device and test the browser, audio and DevTools. The link is removed when the tunnel stops and can change when it restarts. See [the tunnel command reference](https://docs.browserbox.io/tunnels/). `cf-run` is the BrowserBox-managed tunnel mode; do not substitute one generic single-origin proxy for its service routing. The HTTP check does not establish that every service or browser interaction works.

## Verify the firewall from another machine

On the host, run `sudo ufw status verbose`. In our licensed test it showed `Status: active` and `deny (incoming)`, but also public allow rules for TCP 8886-8890 after startup. Do not rely on UFW alone; keep the independent provider firewall in place and inspect the rules after startup and teardown. From a separate internet connection, scan the public IPv4 address while the instance is running:

```sh
nmap -Pn -sT -p 5888,8885-8890 YOUR_VPS_IPV4
```

Expect no `open` BrowserBox ports. A closed port on an unlicensed or stopped instance alone does not prove filtering; verify the provider firewall and UFW as well. For an assigned IPv6 address, repeat with `nmap -6 -Pn -sT -p 5888,8885-8890 YOUR_VPS_IPV6` from an IPv6-capable external machine. SSH is intentionally reachable only from the management network. Firewall rules and listening sockets can change after updates; check again after start, stop, and upgrades.

## Remove

This destroys BrowserBox configuration, website data, and the `bbx` home. Back up anything needed first. On the host as root:

```sh
bash teardown.sh --delete-browserbox
```

Expected: `BrowserBox removed; UFW remains enabled.` The script checks that the CLI was removed and supplies the extra uninstall confirmations. It leaves UFW active, the SSH rule, system packages, installer-created groups and other system changes in place. The running-instance stop and uninstall completed in the licensed test, but the extra public UFW rules remained. Destroy the dedicated VPS and remove its provider firewall when finished if you no longer need them.

The recipe is MIT licensed; BrowserBox is governed by its own licence.
