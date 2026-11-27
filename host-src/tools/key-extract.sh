#!/usr/bin/env bash
# Pulls every key in a goober host's key store, and the configuration around it, off a server,
# over ssh:
#
#   tools/key-extract.sh [user@]server OUT [DIR] [--user LOGIN] [--storage PATH]
#
# OUT/keys/ gets the key store as it is on the server's disk: system/$name (the backup key,
# the vault key, the AWS keys, the Web Push key, the mailer's and services' credentials) and
# tenant/$tenant/$name, each file holding one value. OUT is made readable by you alone, and
# the names and sizes are listed, never the values.
#
# OUT/config/ gets the configuration the keys belong to, each file where it was on the server:
#   host/host.json, host/deploy/        the host's config (domains, tenants, mailer, backups: the
#                                       bucket and region the AWS keys and backup key are for),
#                                       and the units and Caddyfile setup wrote
#   etc/caddy/Caddyfile                 Caddy's, with every site and redirect
#   etc/systemd/system/...              goober-host, goober-backup, goober-stalwart-tls, stalwart,
#                                       and Caddy's goober drop-in
#   etc/sysctl.d/90-goober-no-mptcp.conf
#   srv/stalwart/...                    Stalwart's etc/config.json, etc/stalwart.env (its admin
#                                       credential), and hook.token
#   secrets/...                         the SMTP password file, when host.json names one
# Files that aren't there are skipped; the ones found are listed.
#
# It reads files and runs none of goober's code: the host needn't be running, nor the
# goober-host binary be there. On the server it needs only ssh, sudo, and tar.
#
# DIR is the host directory on the server (default /srv/goober/host). The key store is
# DIR/storage/keys, or under the "storage" path DIR/host.json names; --storage PATH says where
# storage is outright. --user LOGIN is who ssh logs in as (that account needs sudo).
#
# How: sudo tars the key store and the configs into a private directory on the server (mktemp: 0700, yours),
# scp brings it here, and the server's copy is removed, also when a step fails.
#
# Not keys, so not here: operator tokens (the host keeps only their hashes), people's sessions,
# and what the vault sealed for tenants (in their databases; the vault key here opens it).
set -euo pipefail

main() {

USAGE="usage: tools/key-extract.sh [user@]server OUT [DIR] [--user LOGIN] [--storage PATH]"
TARGET="" OUT="" DIR="" LOGIN="" STORAGE=""
while (($#)); do
  case "$1" in
    --user) LOGIN="${2:?$USAGE}"; shift ;;
    --user=*) LOGIN="${1#--user=}" ;;
    --storage) STORAGE="${2:?$USAGE}"; shift ;;
    --storage=*) STORAGE="${1#--storage=}" ;;
    -h|--help) sed -n '2,34p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    -*) echo "unknown option $1; $USAGE" >&2; exit 2 ;;
    *) if [[ -z "$TARGET" ]]; then TARGET="$1"; elif [[ -z "$OUT" ]]; then OUT="$1"; elif [[ -z "$DIR" ]]; then DIR="$1";
       else echo "$USAGE" >&2; exit 2; fi ;;
  esac
  shift
done
[[ -n "$TARGET" && -n "$OUT" ]] || { echo "$USAGE" >&2; exit 2; }
if [[ -n "$LOGIN" ]]; then
  [[ "$LOGIN" =~ ^[A-Za-z0-9_][A-Za-z0-9._-]*$ ]] || { echo "--user must be a login name, like customer" >&2; exit 2; }
  [[ "$TARGET" != *@* || "${TARGET%%@*}" == "$LOGIN" ]] ||
    { echo "the target says ${TARGET%%@*}@ but --user says $LOGIN; give one" >&2; exit 2; }
  TARGET="$LOGIN@${TARGET#*@}"
fi
DIR="${DIR:-/srv/goober/host}"
PATH_RE='^/[A-Za-z0-9._/-]+$'
[[ "$DIR" =~ $PATH_RE && "$DIR" != *..* ]] || { echo "DIR must be an absolute path, like /srv/goober/host" >&2; exit 2; }
[[ -z "$STORAGE" || ( "$STORAGE" =~ $PATH_RE && "$STORAGE" != *..* ) ]] ||
  { echo "--storage must be an absolute path, like /srv/goober/host/storage" >&2; exit 2; }
for d in keys config; do
  [[ ! -e "$OUT/$d" ]] || { echo "$OUT/$d is already there; choose another OUT, or move it aside" >&2; exit 2; }
done

umask 077
STAGE="$(mktemp -d)"
SSH_OPTS=(-o ControlMaster=auto -o "ControlPath=$STAGE/ssh-%C" -o ControlPersist=120)
REMOTE=""
cleanup() {
  # The server's copy of the keys never outlives this run.
  [[ -n "$REMOTE" ]] && ssh "${SSH_OPTS[@]}" "$TARGET" "rm -rf -- $REMOTE" 2>/dev/null || true
  ssh "${SSH_OPTS[@]}" -O exit "$TARGET" 2>/dev/null || true
  rm -rf "$STAGE"
}
trap cleanup EXIT

# What runs on the server, as root: plain shell and tar, none of goober's code.
cat > "$STAGE/collect.sh" <<'REMOTE_SCRIPT'
set -euo pipefail
DIR="$1" STORAGE="$2" DEST="$3" OWNER="$4"
if [[ -z "$STORAGE" ]]; then
  STORAGE="$DIR/storage"
  # host.json may put storage elsewhere: "storage": "PATH", relative to DIR when not absolute.
  if [[ -f "$DIR/host.json" ]]; then
    named="$(sed -n 's/^[[:space:]]*"storage"[[:space:]]*:[[:space:]]*"\([^"\\]*\)".*/\1/p' "$DIR/host.json" | head -n 1)"
    case "$named" in
      "") ;;
      /*) STORAGE="$named" ;;
      *) STORAGE="$DIR/$named" ;;
    esac
  fi
fi
[[ -d "$STORAGE/keys" && ! -L "$STORAGE/keys" ]] || { echo "✗ no key store at $STORAGE/keys on $(hostname)" >&2; exit 3; }
echo "── the key store at $STORAGE/keys on $(hostname)"
umask 077
# The configs, copied to config/<where it was>: plain files only, never through a link.
WORK="$(mktemp -d "$(dirname "$DEST")/config.XXXXXXXX")"
take() {  # FILE AS: FILE into config/AS, when it is a plain file
  [[ -f "$1" && ! -L "$1" ]] || return 0
  mkdir -p "$WORK/config/$(dirname "$2")"
  cp --no-dereference --preserve=timestamps -- "$1" "$WORK/config/$2"
}
take "$DIR/host.json" host/host.json
for f in "$DIR"/deploy/*; do take "$f" "host/deploy/$(basename "$f")"; done
take /etc/caddy/Caddyfile etc/caddy/Caddyfile
for u in goober-host.service goober-backup.service goober-backup.timer goober-stalwart-tls.service \
         goober-stalwart-tls.timer stalwart.service caddy.service.d/goober-no-mptcp.conf; do
  take "/etc/systemd/system/$u" "etc/systemd/system/$u"
done
take /etc/sysctl.d/90-goober-no-mptcp.conf etc/sysctl.d/90-goober-no-mptcp.conf
# Stalwart's files only when it is the one goober installed.
if grep -qs "inbound SMTP for goober" /etc/systemd/system/stalwart.service || [[ -e /usr/local/lib/goober/stalwart.sh ]]; then
  for f in etc/config.json etc/stalwart.env hook.token; do take "/srv/stalwart/$f" "srv/stalwart/$f"; done
fi
# The SMTP password is kept out of host.json, in a file it names.
if [[ -f "$DIR/host.json" && ! -L "$DIR/host.json" ]]; then
  pw="$(sed -n 's/.*"password-file"[[:space:]]*:[[:space:]]*"\(\/[^"\\]*\)".*/\1/p' "$DIR/host.json" | head -n 1)"
  [[ -n "$pw" && "$(stat -c %s -- "$pw" 2>/dev/null || echo 99999)" -le 8192 ]] && take "$pw" "secrets/$(basename "$pw")"
fi
mkdir -p "$WORK/config"
# Links aren't followed (tar's default), so a link in the store can't pull in another file.
tar -cf "$DEST" -C "$STORAGE" keys -C "$WORK" config
rm -rf "$WORK"
chown "$OWNER" "$DEST"
REMOTE_SCRIPT

REMOTE="$(ssh "${SSH_OPTS[@]}" "$TARGET" 'umask 077; mktemp -d /tmp/goober-keys.XXXXXXXX')"
[[ "$REMOTE" =~ ^/tmp/goober-keys\.[A-Za-z0-9]+$ ]] || { echo "unexpected staging directory: $REMOTE" >&2; REMOTE=""; exit 1; }
scp -q "${SSH_OPTS[@]}" "$STAGE/collect.sh" "$TARGET:$REMOTE/"
# A terminal, so sudo can ask for a password.
TTY=(-t); [[ -t 0 ]] || TTY=()
ssh "${TTY[@]}" "${SSH_OPTS[@]}" "$TARGET" \
  "sudo bash $REMOTE/collect.sh $(printf %q "$DIR") $(printf %q "$STORAGE") $REMOTE/keys.tar \$(id -u)"
scp -q "${SSH_OPTS[@]}" "$TARGET:$REMOTE/keys.tar" "$STAGE/keys.tar"
ssh "${SSH_OPTS[@]}" "$TARGET" "rm -rf -- $REMOTE"
REMOTE=""

# Only plain files and directories under keys/ and config/ are taken from what the server sent.
BAD="$(tar -tvf "$STAGE/keys.tar" | awk '{ name = $NF; type = substr($1, 1, 1) }
  (type != "-" && type != "d") || name !~ /^(keys|config)(\/|$)/ || name ~ /(^|\/)\.\.(\/|$)/ { print }')"
[[ -z "$BAD" ]] || { echo "✗ the archive holds more than key and config files; not unpacking it:" >&2; echo "$BAD" >&2; exit 1; }
mkdir -p "$OUT"
chmod 700 "$OUT"
tar -xf "$STAGE/keys.tar" -C "$OUT" --no-same-owner --no-same-permissions
chmod -R go= "$OUT/keys" "$OUT/config"

echo "── keys in $OUT/keys (names and sizes; the values are in the files)"
COUNT=0
while IFS= read -r -d '' f; do
  printf '   %-48s %6s bytes\n' "${f#"$OUT/keys/"}" "$(stat -c %s "$f")"
  COUNT=$((COUNT + 1))
done < <(find "$OUT/keys" -type f -print0 | sort -z)
echo "   $COUNT keys. They are secrets in plain text: keep $OUT where only you can read it."
echo "── configs in $OUT/config (some hold secrets too: Stalwart's credential, the SMTP password)"
CONFIGS=0
while IFS= read -r -d '' f; do
  printf '   %s\n' "${f#"$OUT/config/"}"
  CONFIGS=$((CONFIGS + 1))
done < <(find "$OUT/config" -type f -print0 | sort -z)
((CONFIGS)) || echo "   none found on the server"
[[ -f "$OUT/keys/system/backup_key" ]] && echo "   system/backup_key reads the S3 backups (GOOBER_BACKUP_KEY in ~/.config/goober/backup.env)."
[[ -f "$OUT/keys/system/vault_key" ]] && echo "   system/vault_key opens what the host sealed for tenants (their connections' secrets)."
exit 0

}

main "$@"
