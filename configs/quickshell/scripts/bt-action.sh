#!/usr/bin/env bash
set -u

action="${1:-}"
addr="${2:-}"

if [[ -z "$action" || -z "$addr" ]]; then
  echo "usage: bt-action.sh <connect|disconnect|forget|cancel> <address>" >&2
  exit 2
fi

# Validate MAC
if [[ ! "$addr" =~ ^([0-9A-Fa-f]{2}:){5}[0-9A-Fa-f]{2}$ ]]; then
  echo "invalid bluetooth address: $addr" >&2
  exit 2
fi

card="bluez_card.${addr//:/_}"

run() { timeout "${1:-15}" "${@:2}"; }

is_paired() {
  bluetoothctl info "$addr" 2>/dev/null \
    | grep -qE '^[[:space:]]*Paired: yes'
}

ensure_profile() {
  # Wait for PipeWire/BlueZ card to appear, then pick A2DP for output.
  for _ in 1 2 3 4 5 6 7 8; do
    if pactl list cards short 2>/dev/null | grep -Fq "$card"; then
      break
    fi
    sleep 1
  done
  pactl set-card-profile "$card" a2dp-sink >/dev/null 2>&1 \
    || pactl set-card-profile "$card" a2dp-sink-aac >/dev/null 2>&1 \
    || pactl set-card-profile "$card" a2dp-sink-sbc_xq >/dev/null 2>&1 \
    || pactl set-card-profile "$card" a2dp-sink-sbc >/dev/null 2>&1 \
    || true
}

bt_connect() {
  if is_paired; then
    # Paired devices only need a plain connect; Python is not required.
    run 20 bluetoothctl connect "$addr" || true
    return
  fi
  bt_connect_pair
}

bt_connect_pair() {
  # First-time pairing needs a real interactive bluetoothctl session with the
  # NoInputNoOutput agent registered (needed for JustWorks pairing on buds).
  python3 - "$addr" <<'PY'
import os, pty, select, subprocess, sys, time
addr = sys.argv[1]

master, slave = pty.openpty()
p = subprocess.Popen(
    ['bluetoothctl', '--agent', 'NoInputNoOutput'],
    stdin=slave, stdout=slave, stderr=slave, close_fds=True
)
os.close(slave)
buf = b''

def read_for(seconds=1.0):
    global buf
    end = time.time() + seconds
    while time.time() < end:
        r, _, _ = select.select([master], [], [], 0.1)
        if r:
            try:
                chunk = os.read(master, 4096)
            except OSError:
                break
            if not chunk:
                break
            buf += chunk

def send(cmd, wait=1.2):
    try:
        os.write(master, (cmd + '\n').encode())
    except OSError:
        return
    read_for(wait)

read_for(1.5)
send('power on', 0.8)
send('agent NoInputNoOutput', 0.8)
send('default-agent', 0.8)
send(f'scan off', 0.3)
send(f'trust {addr}', 1.0)
send(f'pair {addr}', 8.0)
send(f'trust {addr}', 1.0)
send(f'connect {addr}', 12.0)
# some devices need a second connect nudge after services resolve
send(f'connect {addr}', 6.0)
read_for(2.0)
try:
    os.write(master, b'quit\n')
except OSError:
    pass
try:
    p.wait(timeout=4)
except Exception:
    p.kill(); p.wait()
try:
    os.close(master)
except OSError:
    pass
text = buf.decode(errors='ignore')
# Print useful tail for debugging
lines = [l.strip() for l in text.splitlines() if l.strip()]
for l in lines[-25:]:
    print(l)
# Success if connected/bonded seen or command reports success
low = text.lower()
ok = ('connection successful' in low) or ('servicesresolved: yes' in low) or (' connected: yes' in low and addr.lower() in low)
# Check actual state as source of truth
import subprocess as sp
r = sp.run(['bluetoothctl', 'info', addr], capture_output=True, text=True)
info = r.stdout + r.stderr
connected = 'Connected: yes' in info
paired = 'Paired: yes' in info
print(f'STATE connected={connected} paired={paired}')
sys.exit(0 if connected else 1)
PY
}

case "$action" in
  connect)
    bt_connect
    rc=$?
    # make sure profile is applied even if connect took a moment
    ensure_profile
    # final state check
    info=$(bluetoothctl info "$addr" 2>/dev/null || true)
    if echo "$info" | grep -q "Connected: yes"; then
      echo "CONNECTED"
      exit 0
    fi
    # one plain retry (device may have just finished pairing)
    run 20 bluetoothctl --agent NoInputNoOutput connect "$addr" >/dev/null 2>&1 || true
    ensure_profile
    info=$(bluetoothctl info "$addr" 2>/dev/null || true)
    if echo "$info" | grep -q "Connected: yes"; then
      echo "CONNECTED"
      exit 0
    fi
    echo "FAILED to connect $addr" >&2
    echo "$info" | grep -E "Connected|Paired|Trusted|Bonded" >&2 || true
    exit ${rc:-1}
    ;;
  disconnect)
    run 10 bluetoothctl disconnect "$addr"
    ;;
  forget)
    run 10 bluetoothctl remove "$addr"
    ;;
  cancel)
    run 10 bluetoothctl cancel-pairing "$addr" || true
    ;;
  *)
    echo "unknown action: $action" >&2
    exit 2
    ;;
esac
