#!/usr/bin/env bash
# KeyRoute setup for Claude Code (macOS / Linux)
# https://github.com/KeyRoute-io/claude-code-cursor-api-guide
#
# What it does:
#   - Writes ANTHROPIC_BASE_URL and ANTHROPIC_AUTH_TOKEN into the "env" block of
#     ~/.claude/settings.json (or $CLAUDE_CONFIG_DIR/settings.json), keeping every
#     other setting untouched.
#   - Backs up an existing settings.json before changing it.
#   - --uninstall removes only what this script set and restores previous values.
#   - Optional check: one GET to https://api.keyroute.io/v1/models with your key.
#     The key is never sent anywhere else.
# No sudo, no shell profile changes.

set -euo pipefail
umask 077

BASE_URL="https://api.keyroute.io"
CONFIG_DIR="${CLAUDE_CONFIG_DIR:-$HOME/.claude}"
SETTINGS="$CONFIG_DIR/settings.json"
STATE="$CONFIG_DIR/.keyroute-setup-state.json"

usage() {
  cat <<'USAGE'
Usage:
  setup.sh               Configure Claude Code to use KeyRoute (asks for your key, input hidden)
  setup.sh --check       Only check a key against the KeyRoute API, change nothing
  setup.sh --uninstall   Undo: remove KeyRoute settings and restore previous values
  setup.sh --status      Show whether KeyRoute settings are present (key is masked)
  setup.sh --help        Show this help

Options:
  --verify               After configuring, check the key against the KeyRoute API
  --no-verify            Do not ask whether to check the key
USAGE
}

die() { printf 'Error: %s\n' "$*" >&2; exit 1; }

PY=""
for c in python3 python; do
  if command -v "$c" >/dev/null 2>&1 && "$c" -c 'import sys, json; sys.exit(0 if sys.version_info >= (3, 6) else 1)' >/dev/null 2>&1; then
    PY="$c"; break
  fi
done
[ -n "$PY" ] || die "Python 3.6+ is required (python3 not found). Install it, or configure manually as described in the README."

ACTION=install
VERIFY=ask
while [ $# -gt 0 ]; do
  case "$1" in
    --uninstall) ACTION=uninstall ;;
    --check) ACTION=check ;;
    --status) ACTION=status ;;
    --verify) VERIFY=yes ;;
    --no-verify) VERIFY=no ;;
    -h|--help) usage; exit 0 ;;
    *) usage >&2; die "unknown option: $1" ;;
  esac
  shift
done

read_key() {
  KEY=""
  if [ -r /dev/tty ] && [ -t 0 ] || { [ -r /dev/tty ] && (exec < /dev/tty) 2>/dev/null; }; then
    printf 'Paste your KeyRoute API key (sk-..., input hidden): ' > /dev/tty
    IFS= read -r -s KEY < /dev/tty || true
    printf '\n' > /dev/tty
  else
    printf 'Paste your KeyRoute API key: ' >&2
    IFS= read -r KEY || true
  fi
  # trim surrounding whitespace / CR
  KEY="$(printf '%s' "$KEY" | tr -d '\r' | sed -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//')"
  [ -n "$KEY" ] || die "no key entered; nothing changed."
  case "$KEY" in
    *[!A-Za-z0-9._-]*) die "the key contains unexpected characters; nothing changed." ;;
  esac
}

check_key() {
  command -v curl >/dev/null 2>&1 || { echo "curl not found; skipping the key check."; return 0; }
  local code body
  body="$(mktemp)"
  # Pass the header via stdin so the key does not appear in the process list.
  code="$(printf 'Authorization: Bearer %s\n' "$KEY" | curl -sS -m 20 -o "$body" -w '%{http_code}' -H @- "$BASE_URL/v1/models" || true)"
  case "$code" in
    200)
      local n
      n="$("$PY" -c 'import json,sys
try:
    d=json.load(open(sys.argv[1]))
    print(len(d.get("data", [])))
except Exception:
    print("?")' "$body")"
      echo "Key check OK: the KeyRoute API accepted the key ($n models listed for it)." ;;
    401|403)
      echo "Key check FAILED (HTTP $code): the key was rejected. Check that you copied the full key." ;;
    000|"")
      echo "Key check could not reach $BASE_URL (network error)." ;;
    *)
      echo "Key check returned HTTP $code:"
      head -c 300 "$body"; echo ;;
  esac
  rm -f "$body"
}

case "$ACTION" in
  check)
    read_key; check_key; exit 0 ;;
esac

export KR_SETTINGS="$SETTINGS" KR_STATE="$STATE" KR_BASE_URL="$BASE_URL" KR_CONFIG_DIR="$CONFIG_DIR"

PYCODE_INSTALL='
import json, os, sys, shutil, tempfile, datetime, stat

settings = os.environ["KR_SETTINGS"]
state_path = os.environ["KR_STATE"]
base_url = os.environ["KR_BASE_URL"]
config_dir = os.environ["KR_CONFIG_DIR"]
key = sys.stdin.readline().rstrip("\n")
MANAGED = ["ANTHROPIC_BASE_URL", "ANTHROPIC_AUTH_TOKEN"]

def die(msg):
    sys.stderr.write("Error: " + msg + "\n"); sys.exit(1)

def load_json(path):
    with open(path, "r", encoding="utf-8") as f:
        raw = f.read()
    if raw.strip() == "":
        return {}, raw
    if raw.startswith("\ufeff"):
        raw_parse = raw[1:]
    else:
        raw_parse = raw
    try:
        data = json.loads(raw_parse)
    except ValueError as e:
        die("%s is not valid JSON (%s). Nothing was changed. Fix the file (for example remove comments or trailing commas) and run again." % (path, e))
    if not isinstance(data, dict):
        die("%s does not contain a JSON object. Nothing was changed." % path)
    return data, raw

def atomic_write(path, data):
    d = os.path.dirname(path)
    fd, tmp = tempfile.mkstemp(prefix=".settings.", suffix=".tmp", dir=d)
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as f:
            json.dump(data, f, indent=2, ensure_ascii=False)
            f.write("\n")
        os.chmod(tmp, 0o600)
        os.replace(tmp, path)
    finally:
        if os.path.exists(tmp):
            os.unlink(tmp)
    os.chmod(path, 0o600)

if not os.path.isdir(config_dir):
    os.makedirs(config_dir, mode=0o700)

existed = os.path.isfile(settings)
data = {}
if existed:
    data, _ = load_json(settings)

env = data.get("env", {})
if env is None:
    env = {}
if not isinstance(env, dict):
    die("\"env\" in %s is not a JSON object. Nothing was changed." % settings)

state = None
if os.path.isfile(state_path):
    try:
        state, _ = load_json(state_path)
    except SystemExit:
        die("state file %s is damaged. Run --uninstall after fixing it, or remove it if you no longer need restore." % state_path)

backup_path = None
if state is None:
    # First install by this script: remember the original values.
    if existed:
        ts = datetime.datetime.now().strftime("%Y%m%d-%H%M%S")
        backup_path = settings + ".keyroute-backup-" + ts
        shutil.copy2(settings, backup_path)
        os.chmod(backup_path, 0o600)
    prev = {}
    for k in MANAGED:
        if k in env:
            prev[k] = {"present": True, "value": env[k]}
        else:
            prev[k] = {"present": False}
    state = {
        "version": 1,
        "settings_existed": existed,
        "env_existed": "env" in data and data.get("env") is not None,
        "previous": prev,
        "backup": backup_path,
    }

warnings = []
if "ANTHROPIC_API_KEY" in env:
    warnings.append("settings.json env also sets ANTHROPIC_API_KEY. Two credentials can conflict; consider removing it or run /status in Claude Code.")
if os.environ.get("ANTHROPIC_API_KEY"):
    warnings.append("ANTHROPIC_API_KEY is set in your current shell environment.")
if os.environ.get("ANTHROPIC_AUTH_TOKEN") and os.environ.get("ANTHROPIC_AUTH_TOKEN") != key:
    warnings.append("ANTHROPIC_AUTH_TOKEN is exported in your current shell. A settings-file value takes precedence, but check with /status.")
if os.environ.get("ANTHROPIC_BASE_URL") and os.environ.get("ANTHROPIC_BASE_URL").rstrip("/") != base_url:
    warnings.append("ANTHROPIC_BASE_URL is exported in your current shell with a different value (%s)." % os.environ.get("ANTHROPIC_BASE_URL"))

env = dict(env)
env["ANTHROPIC_BASE_URL"] = base_url
env["ANTHROPIC_AUTH_TOKEN"] = key
data["env"] = env
state["written"] = {"ANTHROPIC_BASE_URL": base_url, "ANTHROPIC_AUTH_TOKEN": key}

atomic_write(settings, data)
atomic_write(state_path, state)

print("Configured Claude Code: " + settings)
if backup_path:
    print("Backup of your previous settings: " + backup_path)
for w in warnings:
    print("Note: " + w)
'

PYCODE_UNINSTALL='
import json, os, sys

settings = os.environ["KR_SETTINGS"]
state_path = os.environ["KR_STATE"]
MANAGED = ["ANTHROPIC_BASE_URL", "ANTHROPIC_AUTH_TOKEN"]

def die(msg):
    sys.stderr.write("Error: " + msg + "\n"); sys.exit(1)

if not os.path.isfile(state_path):
    print("Nothing to undo: this script has not configured " + settings + " (no state file).")
    print("If you configured Claude Code manually, remove ANTHROPIC_BASE_URL and ANTHROPIC_AUTH_TOKEN from the env block yourself.")
    sys.exit(0)

with open(state_path, "r", encoding="utf-8") as f:
    state = json.load(f)

if not os.path.isfile(settings):
    os.remove(state_path)
    print("settings.json no longer exists; removed the setup state file.")
    sys.exit(0)

with open(settings, "r", encoding="utf-8") as f:
    raw = f.read()
try:
    data = json.loads(raw.lstrip("\ufeff")) if raw.strip() else {}
except ValueError as e:
    die("%s is not valid JSON (%s). Nothing was changed." % (settings, e))
if not isinstance(data, dict):
    die("%s does not contain a JSON object. Nothing was changed." % settings)

env = data.get("env") or {}
if not isinstance(env, dict):
    die("\"env\" in %s is not a JSON object. Nothing was changed." % settings)
env = dict(env)
written = state.get("written", {})
prev = state.get("previous", {})
kept = []
for k in MANAGED:
    if k in env and k in written and env[k] != written[k]:
        kept.append(k)
        continue
    p = prev.get(k, {"present": False})
    if p.get("present"):
        env[k] = p.get("value")
    else:
        env.pop(k, None)

if env or state.get("env_existed"):
    data["env"] = env
else:
    data.pop("env", None)

if not data and not state.get("settings_existed"):
    os.remove(settings)
    print("Removed " + settings + " (it did not exist before setup).")
else:
    tmp = settings + ".keyroute-tmp"
    fd = os.open(tmp, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600)
    with os.fdopen(fd, "w", encoding="utf-8") as f:
        json.dump(data, f, indent=2, ensure_ascii=False)
        f.write("\n")
    os.replace(tmp, settings)
    os.chmod(settings, 0o600)
    print("Restored " + settings)

os.remove(state_path)
if state.get("backup"):
    print("Your original backup is kept at: " + state["backup"])
for k in kept:
    print("Note: %s was changed after setup, so it was left as is." % k)
'

PYCODE_STATUS='
import json, os
settings = os.environ["KR_SETTINGS"]
state_path = os.environ["KR_STATE"]
print("Settings file: " + settings + ("" if os.path.isfile(settings) else " (does not exist)"))
if os.path.isfile(settings):
    try:
        with open(settings, encoding="utf-8") as f:
            data = json.loads(f.read().lstrip("\ufeff") or "{}")
        env = data.get("env") or {}
        print("  ANTHROPIC_BASE_URL:   " + str(env.get("ANTHROPIC_BASE_URL", "(not set)")))
        t = env.get("ANTHROPIC_AUTH_TOKEN")
        print("  ANTHROPIC_AUTH_TOKEN: " + ((t[:6] + "..." + t[-4:]) if isinstance(t, str) and len(t) > 12 else ("(set)" if t else "(not set)")))
        if env.get("ANTHROPIC_API_KEY"):
            print("  ANTHROPIC_API_KEY:    (set)")
    except Exception as e:
        print("  Could not parse settings.json: %s" % e)
print("Configured by setup script: " + ("yes" if os.path.isfile(state_path) else "no"))
'

case "$ACTION" in
  install)
    read_key
    printf '%s\n' "$KEY" | "$PY" -c "$PYCODE_INSTALL"
    do_verify=no
    if [ "$VERIFY" = yes ]; then do_verify=yes
    elif [ "$VERIFY" = ask ] && [ -r /dev/tty ] && (exec < /dev/tty) 2>/dev/null; then
      printf 'Check the key against the KeyRoute API now? [y/N] ' > /dev/tty
      ans=""; IFS= read -r ans < /dev/tty || true
      case "$ans" in y|Y|yes|YES) do_verify=yes ;; esac
    fi
    if [ "$do_verify" = yes ]; then check_key; fi
    cat <<DONE

Next: open a new terminal, run  claude  and then  /status .
The "Anthropic base URL" line should show $BASE_URL.
Undo anytime:  setup.sh --uninstall
DONE
    ;;
  uninstall)
    "$PY" -c "$PYCODE_UNINSTALL" ;;
  status)
    "$PY" -c "$PYCODE_STATUS" ;;
esac
