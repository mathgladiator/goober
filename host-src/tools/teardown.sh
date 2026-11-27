#!/usr/bin/env bash
# Removes goober from a server over ssh, so the machine is as it was before the first deploy:
# copies tools/server-teardown.sh there and runs it with sudo. That script's header lists
# everything it removes, and what it can't put back.
#
#   tools/teardown.sh [user@]server [--user LOGIN] [--run-as NAME] [--dry-run] [--keep-packages] [--yes]
#
# --user LOGIN and --run-as NAME are deploy.sh's: who ssh logs in as (needs sudo), and the
# system user the host runs as (default goober).
# --dry-run says what would be removed and changes nothing. Run it first.
# --keep-packages leaves the packages the deploys installed (Caddy, bubblewrap, the C toolchain).
# --yes doesn't ask; otherwise the server's name is typed there to confirm.
#
# This deletes every site's data on the server. Before it: tools/download.py for the sites'
# static content, tools/key-extract.sh for the keys, `goober-host db export` for databases, and the S3 backups, which it leaves.
set -euo pipefail

main() {

USAGE="usage: tools/teardown.sh [user@]server [--user LOGIN] [--run-as NAME] [--dry-run] [--keep-packages] [--yes]"
TARGET="${1:?$USAGE}"
[[ "$TARGET" != -* ]] || { echo "$USAGE" >&2; exit 2; }
shift
LOGIN=""
RUN_AS="goober"
PASS=()
while (($#)); do
  case "$1" in
    --user) LOGIN="${2:?$USAGE}"; shift ;;
    --user=*) LOGIN="${1#--user=}" ;;
    --run-as) RUN_AS="${2:?$USAGE}"; shift ;;
    --run-as=*) RUN_AS="${1#--run-as=}" ;;
    --dry-run|--keep-packages|--yes) PASS+=("$1") ;;
    *) echo "unknown option $1; $USAGE" >&2; exit 2 ;;
  esac
  shift
done
if [[ -n "$LOGIN" ]]; then
  [[ "$LOGIN" =~ ^[A-Za-z0-9_][A-Za-z0-9._-]*$ ]] || { echo "--user must be a login name, like customer" >&2; exit 2; }
  [[ "$TARGET" != *@* || "${TARGET%%@*}" == "$LOGIN" ]] ||
    { echo "the target says ${TARGET%%@*}@ but --user says $LOGIN; give one" >&2; exit 2; }
  TARGET="$LOGIN@${TARGET#*@}"
fi
[[ "$RUN_AS" =~ ^[a-z_][a-z0-9_-]{0,31}$ && "$RUN_AS" != root ]] ||
  { echo "--run-as must be a lowercase user name other than root, like goober" >&2; exit 2; }
HERE="$(cd "$(dirname "$0")" && pwd)"

STAGE="$(mktemp -d)"
SSH_OPTS=(-o ControlMaster=auto -o "ControlPath=$STAGE/ssh-%C" -o ControlPersist=120)
trap 'ssh "${SSH_OPTS[@]}" -O exit "$TARGET" 2>/dev/null; rm -rf "$STAGE"' EXIT

# A fresh private directory on the server, so nobody else there can swap what root runs.
# (Not named goober-deploy.*: the teardown removes those.)
REMOTE="$(ssh "${SSH_OPTS[@]}" "$TARGET" 'mktemp -d /tmp/goober-teardown.XXXXXXXX')"
[[ "$REMOTE" =~ ^/tmp/goober-teardown\.[A-Za-z0-9]+$ ]] || { echo "unexpected staging directory: $REMOTE" >&2; exit 1; }
scp -q "${SSH_OPTS[@]}" "$HERE/server-teardown.sh" "$TARGET:$REMOTE/"
status=0
ssh -t "${SSH_OPTS[@]}" "$TARGET" "sudo bash $REMOTE/server-teardown.sh --user $RUN_AS ${PASS[*]:-}; s=\$?; rm -rf $REMOTE; exit \$s" || status=$?

if [[ " ${PASS[*]:-} " != *" --dry-run "* && $status -eq 0 ]]; then
  cat <<EOF

On this machine, goober's leftovers are yours to remove when you want:
  ~/.config/goober/                         readiness lists and backup.env (the backup key)
  host-src/tools/temporal-daily.sh uninstall   the daily timer check, if you installed it
  claude mcp remove goober                  the operator endpoint registered with Claude Code
  ~/.local/opt/ (wasmtime, OpenSSL)         the build's dependencies, from install-deps.sh
EOF
fi
exit "$status"

}

main "$@"
