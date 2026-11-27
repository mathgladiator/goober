#!/usr/bin/env bash
# Removes goober from a server: everything tools/server-bootstrap.sh put there, so the machine
# is as it was before the first deploy. Run by tools/teardown.sh over ssh, or by hand as root:
#
#   sudo bash server-teardown.sh [--user NAME] [--dry-run] [--keep-packages] [--yes]
#
# --user NAME      the system user the host runs as (deploy.sh --run-as; default goober)
# --dry-run        says what would be removed and changes nothing (needs no root)
# --keep-packages  leaves the packages the deploys installed
# --yes            doesn't ask (otherwise the machine's name is typed to confirm)
#
# What it removes:
#   - the units: goober-host, goober-backup (service and timer), goober-stalwart-tls (service
#     and timer), and stalwart when it is the one goober installed;
#   - the host's user and its home /srv/NAME: the host directory with all its data (databases,
#     content, attachments, mail, logs, keys, local backups), Rust, and the vendored crates;
#   - the stalwart user and /srv/stalwart;
#   - /usr/local/bin/goober-host (and .prev), /usr/local/lib/goober/;
#   - /etc/sysctl.d/90-goober-no-mptcp.conf (net.mptcp.enabled goes back to 1, the kernel's
#     default) and Caddy's goober-no-mptcp drop-in;
#   - Caddy's configuration: /etc/caddy/Caddyfile goes back to Caddyfile.before-goober (what
#     was there before the first deploy), and the other Caddyfile.before-* copies go;
#   - the packages the deploys installed that weren't there before, with what they pulled in,
#     read from apt's own history (/var/log/apt/history.log*): only when removing them takes
#     nothing else with them. Caddy removed this way takes /etc/caddy and /var/lib/caddy (its
#     certificates) with it.
#
# What it can't put back, and says so at the end: packages a deploy upgraded stay upgraded,
# the journal keeps the units' old lines until it rotates, and apt's history keeps its record.
# Nothing off the machine is touched (the S3 bucket, DNS, SES).
set -euo pipefail

main() {

RUN_AS="goober"
DRY=""
KEEP_PACKAGES=""
YES=""
while (($#)); do
  case "$1" in
    --user) RUN_AS="${2:?--user NAME}"; shift ;;
    --user=*) RUN_AS="${1#--user=}" ;;
    --dry-run) DRY=1 ;;
    --keep-packages) KEEP_PACKAGES=1 ;;
    --yes) YES=1 ;;
    -h|--help) sed -n '2,31p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) echo "unknown option $1" >&2; exit 2 ;;
  esac
  shift
done
die() { echo "✗ $*" >&2; exit 1; }
[[ "$RUN_AS" =~ ^[a-z_][a-z0-9_-]{0,31}$ && "$RUN_AS" != root ]] || die "--user must be a lowercase user name other than root"
[[ -n "$DRY" || $EUID -eq 0 ]] || die "run as root (sudo bash $0), or with --dry-run to look"

HOME_DIR="/srv/$RUN_AS"
MAIL_HOME=/srv/stalwart
SYSTEMD=/etc/systemd/system
APT_LOGS="${GOOBER_APT_LOG_DIR:-/var/log/apt}"

# A user is removed, with its home, only when it is the account a deploy made: a system
# account (never a person's login, never root) whose home is the one under /srv.
deploy_made_user() {  # NAME HOME
  local uid home shell
  IFS=: read -r _ _ uid _ _ home shell < <(getent passwd "$1") || return 1
  [[ -n "$uid" && "$uid" -ne 0 && "$uid" -lt 1000 && "$home" == "$2" && "$shell" == */nologin ]]
}
if getent passwd "$RUN_AS" >/dev/null && ! deploy_made_user "$RUN_AS" "$HOME_DIR"; then
  die "user $RUN_AS isn't the system account a deploy makes (home $HOME_DIR, no login); not touching it"
fi
# Stalwart is goober's when its unit is the one tools/stalwart.sh writes.
STALWART_OURS=""
if grep -qs "inbound SMTP for goober" "$SYSTEMD/stalwart.service" || [[ -e /usr/local/lib/goober/stalwart.sh ]]; then
  STALWART_OURS=1
  if getent passwd stalwart >/dev/null && ! deploy_made_user stalwart "$MAIL_HOME"; then
    die "user stalwart isn't the system account a deploy makes (home $MAIL_HOME, no login); not touching it"
  fi
fi

# The packages the deploys installed that weren't there before, with their dependencies:
# the "Install:" lines of apt's history for the bootstrap's own command line.
installed_by_deploys() {
  local f
  for f in "$APT_LOGS"/history.log*; do
    [[ -f "$f" ]] || continue
    zcat -f -- "$f"
  done | awk '
    /^Start-Date:/ { ours = 0 }
    /^Commandline: apt-get install -y -qq caddy curl python3 tzdata ca-certificates bubblewrap / { ours = 1 }
    ours && /^Install: / {
      sub(/^Install: /, "")
      n = split($0, items, /\), /)
      for (i = 1; i <= n; i++) { name = items[i]; sub(/[: ].*/, "", name); if (name != "") print name }
    }' | sort -u
}
PACKAGES=()
if [[ -z "$KEEP_PACKAGES" ]] && command -v dpkg-query >/dev/null; then
  while read -r p; do
    [[ "$(dpkg-query -W -f='${db:Status-Abbrev}' "$p" 2>/dev/null || true)" == ii* ]] && PACKAGES+=("$p")
  done < <(installed_by_deploys)
fi
has_package() { local p; for p in "${PACKAGES[@]}"; do [[ "$p" == "$1" ]] && return 0; done; return 1; }
# Removing them must take nothing else: a package installed since that needs one of them
# keeps them all, and the list is printed for a person to decide.
PURGE=""
if ((${#PACKAGES[@]})); then
  EXTRA="$(apt-get -s purge "${PACKAGES[@]}" 2>/dev/null | awk '$1 == "Purg" || $1 == "Remv" { print $2 }' |
    grep -vxF -f <(printf '%s\n' "${PACKAGES[@]}") || true)"
  [[ -z "$EXTRA" ]] && PURGE=1
fi
CADDY_GOES=""
[[ -n "$PURGE" ]] && has_package caddy && CADDY_GOES=1

echo "── removing goober from $(hostname)${DRY:+ (a dry run: nothing changes)}"
if [[ -z "$DRY" && -z "$YES" ]]; then
  [[ -t 0 ]] || die "no terminal to confirm in; pass --yes"
  echo "   This deletes $HOME_DIR with every site's data, and the host's local backups."
  echo "   Download what you want to keep first (tools/download.py, tools/key-extract.sh, goober-host db export)."
  read -r -p "   Type this machine's name ($(hostname)) to go on: " answer
  [[ "$answer" == "$(hostname)" ]] || die "not confirmed; nothing changed"
fi

LEFT=()
run() {  # says the command, and runs it unless this is a dry run; a failure is reported, not fatal
  printf '   %s\n' "$*"
  [[ -n "$DRY" ]] && return 0
  "$@" || { echo "   !! failed: $*"; LEFT+=("$*"); }
}
remove() {  # each path that exists
  local p
  for p in "$@"; do
    [[ -e "$p" || -L "$p" ]] && run rm -rf --one-file-system -- "$p"
  done
  return 0
}

echo "── services"
UNITS=(goober-host.service goober-backup.timer goober-backup.service goober-stalwart-tls.timer goober-stalwart-tls.service)
[[ -n "$STALWART_OURS" ]] && UNITS+=(stalwart.service)
for u in "${UNITS[@]}"; do
  if [[ -e "$SYSTEMD/$u" ]] || systemctl is-active --quiet "$u" 2>/dev/null; then
    run systemctl disable --now "$u"
  fi
  remove "$SYSTEMD/$u"
done

echo "── users and their homes"
remove_user() {  # NAME HOME
  if getent passwd "$1" >/dev/null; then
    pgrep -u "$1" >/dev/null 2>&1 && run pkill -KILL -u "$1"
    remove "$2"
    run userdel "$1"
    getent group "$1" >/dev/null && [[ -z "$DRY" ]] && { groupdel "$1" 2>/dev/null || true; }
  else
    remove "$2"
  fi
  return 0
}
remove_user "$RUN_AS" "$HOME_DIR"
[[ -n "$STALWART_OURS" ]] && remove_user stalwart "$MAIL_HOME"
remove /srv/.goober-vendor.*

echo "── files"
remove /usr/local/bin/goober-host /usr/local/bin/goober-host.prev /usr/local/bin/goober-host.new /usr/local/lib/goober
remove /tmp/goober-deploy.*

echo "── multipath TCP as it was"
if [[ -e /etc/sysctl.d/90-goober-no-mptcp.conf ]]; then
  remove /etc/sysctl.d/90-goober-no-mptcp.conf
  [[ -e /proc/sys/net/mptcp/enabled ]] && run sysctl -q -w net.mptcp.enabled=1
fi
remove "$SYSTEMD/caddy.service.d/goober-no-mptcp.conf"
[[ -d "$SYSTEMD/caddy.service.d" && -z "$(ls -A "$SYSTEMD/caddy.service.d" 2>/dev/null)" ]] && run rmdir "$SYSTEMD/caddy.service.d"
run systemctl daemon-reload
[[ -z "$DRY" ]] && systemctl reset-failed 'goober-*' stalwart.service 2>/dev/null || true

echo "── Caddy"
CADDY_NOTE=""
if [[ -n "$CADDY_GOES" ]]; then
  echo "   the deploys installed Caddy: it goes with the packages below, with /etc/caddy and /var/lib/caddy"
elif [[ -f /etc/caddy/Caddyfile.before-goober ]]; then
  run cp -p /etc/caddy/Caddyfile.before-goober /etc/caddy/Caddyfile
  remove /etc/caddy/Caddyfile.before-*
  command -v caddy >/dev/null && run systemctl restart caddy
  CADDY_NOTE="Caddy was here before goober (or its removal would take other packages): it stays, with the Caddyfile from before the first deploy. Certificates it got for goober's sites stay in /var/lib/caddy until Caddy drops them."
elif grep -qs "health_uri /goober/health" /etc/caddy/Caddyfile; then
  CADDY_NOTE="/etc/caddy/Caddyfile still proxies to goober and there is no Caddyfile.before-goober to put back: edit it by hand."
  echo "   !! $CADDY_NOTE"
else
  echo "   nothing of goober's in /etc/caddy"
fi

echo "── packages"
if [[ -n "$KEEP_PACKAGES" ]]; then
  echo "   kept (--keep-packages)"
elif ! ((${#PACKAGES[@]})); then
  echo "   apt's history names none the deploys installed (they were here before, or the history has rotated away)"
elif [[ -z "$PURGE" ]]; then
  echo "   !! the deploys installed: ${PACKAGES[*]}"
  echo "   !! removing them would also remove: $(echo $EXTRA)"
  echo "   !! so they stay; remove what you want with apt-get purge"
  LEFT+=("packages: ${PACKAGES[*]}")
else
  echo "   apt-get purge ${PACKAGES[*]}"
  if [[ -z "$DRY" ]] && ! DEBIAN_FRONTEND=noninteractive apt-get purge -y -qq "${PACKAGES[@]}" >/dev/null; then
    echo "   !! apt-get purge failed"; LEFT+=("apt-get purge ${PACKAGES[*]}")
  fi
  if [[ -n "$CADDY_GOES" ]]; then
    remove /etc/caddy /var/lib/caddy
    getent passwd caddy >/dev/null && run userdel caddy
  fi
fi

echo "── done${DRY:+ (a dry run: nothing changed)}"
if ((${#LEFT[@]})); then
  echo "   left to do by hand:"
  printf '     %s\n' "${LEFT[@]}"
fi
[[ -n "$CADDY_NOTE" ]] && echo "   $CADDY_NOTE"
echo "   Not put back: packages a deploy upgraded stay upgraded; the journal keeps the units' old"
echo "   lines until it rotates; apt's history keeps its record."
echo "   Off this machine, untouched: the S3 backup bucket, DNS records (A, MX, DKIM), and SES."
((${#LEFT[@]})) && exit 1
exit 0

}

main "$@"
