#!/usr/bin/env bash
# OddsClub — first security setup of a fresh Ubuntu 24.04 VPS. Run ONCE as root, see docs/VPS-SECURITY.md.
#
#   scp -i ~/.ssh/oddsclub_vps deploy/vps/harden.sh root@SERVER_IP:/root/
#   ssh -t -i ~/.ssh/oddsclub_vps root@SERVER_IP bash /root/harden.sh
#
# Before running: your SSH key must already let you in as root (ssh-copy-id or the provider's panel).
# Safe to run again. Keep the root window open until you have logged in as the new admin in a SECOND window.
set -euo pipefail

ADMIN_USER="${ADMIN_USER:-deploy}"     # the account you log in with (sudo)
APP_USER="oddsclub"                    # runs the site; cannot log in
APP_HOME="/srv/oddsclub"               # code
DATA_DIR="/var/lib/oddsclub/uploads"   # STORAGE_DIR when files are kept on this server
SSH_PORT="${SSH_PORT:-22}"
SWAP_SIZE="${SWAP_SIZE:-4G}"

say()  { printf '\n\033[1;32m==> %s\033[0m\n' "$*"; }
warn() { printf '\033[1;33m!!  %s\033[0m\n' "$*"; }
die()  { printf '\033[1;31mXX  %s\033[0m\n' "$*"; exit 1; }

[[ $EUID -eq 0 ]] || die "Run as root."
. /etc/os-release; [[ "$ID" == ubuntu ]] || die "Written for Ubuntu (found $ID)."
[[ -s /root/.ssh/authorized_keys ]] || die "No SSH key in /root/.ssh/authorized_keys. Add yours first, or you would be locked out."

say "1/9 System updates"
export DEBIAN_FRONTEND=noninteractive
apt-get update -q
apt-get -y -q -o Dpkg::Options::=--force-confold full-upgrade
apt-get -y -q install ufw fail2ban unattended-upgrades apt-listchanges needrestart curl ca-certificates gnupg \
  chrony logrotate
timedatectl set-timezone UTC

say "2/9 Admin user '$ADMIN_USER' (SSH + sudo) and app user '$APP_USER' (no login)"
if ! id "$ADMIN_USER" &>/dev/null; then
  adduser --disabled-password --gecos "" "$ADMIN_USER"
fi
usermod -aG sudo "$ADMIN_USER"
install -d -m 700 -o "$ADMIN_USER" -g "$ADMIN_USER" "/home/$ADMIN_USER/.ssh"
cat /root/.ssh/authorized_keys >> "/home/$ADMIN_USER/.ssh/authorized_keys"
sort -u -o "/home/$ADMIN_USER/.ssh/authorized_keys" "/home/$ADMIN_USER/.ssh/authorized_keys"
chown "$ADMIN_USER:$ADMIN_USER" "/home/$ADMIN_USER/.ssh/authorized_keys"
chmod 600 "/home/$ADMIN_USER/.ssh/authorized_keys"
if passwd -S "$ADMIN_USER" | awk '{exit !($2=="L" || $2=="NP")}'; then
  echo "Choose the password '$ADMIN_USER' types for sudo (not for SSH; SSH uses the key only):"
  passwd "$ADMIN_USER"
fi
if ! id "$APP_USER" &>/dev/null; then
  useradd --system --create-home --home-dir "$APP_HOME" --shell /usr/sbin/nologin "$APP_USER"
fi
chmod 750 "$APP_HOME"
install -d -m 750 -o "$APP_USER" -g "$APP_USER" /var/lib/oddsclub "$DATA_DIR"
install -d -m 750 -o "$APP_USER" -g "$APP_USER" /var/log/oddsclub
usermod -aG "$APP_USER" "$ADMIN_USER"     # admin can read the app's files to deploy

say "3/9 SSH: keys only, no root, only '$ADMIN_USER'"
# 00- so it wins over the provider's 50-cloud-init.conf (sshd keeps the first value it reads).
cat > /etc/ssh/sshd_config.d/00-oddsclub.conf <<EOF
Port $SSH_PORT
PermitRootLogin no
PasswordAuthentication no
KbdInteractiveAuthentication no
PermitEmptyPasswords no
PubkeyAuthentication yes
AuthenticationMethods publickey
AllowUsers $ADMIN_USER
MaxAuthTries 3
MaxSessions 4
LoginGraceTime 30
X11Forwarding no
AllowAgentForwarding no
PermitTunnel no
ClientAliveInterval 300
ClientAliveCountMax 2
EOF
sshd -t || die "SSH settings invalid; nothing reloaded."
if [[ "$SSH_PORT" != 22 ]] && systemctl is-active --quiet ssh.socket; then
  # Ubuntu 24.04 starts sshd from a socket: the port lives there.
  install -d /etc/systemd/system/ssh.socket.d
  printf '[Socket]\nListenStream=\nListenStream=%s\n' "$SSH_PORT" > /etc/systemd/system/ssh.socket.d/port.conf
  systemctl daemon-reload; systemctl restart ssh.socket
fi
systemctl restart ssh

say "4/9 Firewall: SSH open, web only from Cloudflare, everything else closed"
CF4=$(curl -fsS --max-time 15 https://www.cloudflare.com/ips-v4) || die "Could not fetch Cloudflare's IP list."
CF6=$(curl -fsS --max-time 15 https://www.cloudflare.com/ips-v6) || die "Could not fetch Cloudflare's IP list."
ufw --force reset >/dev/null
ufw default deny incoming
ufw default allow outgoing
ufw limit "$SSH_PORT"/tcp comment 'ssh (rate limited)'
for net in $CF4 $CF6; do
  ufw allow proto tcp from "$net" to any port 80,443 comment 'cloudflare'
done
ufw --force enable
cp "$0" /usr/local/sbin/oddsclub-harden 2>/dev/null || true

say "5/9 fail2ban (bans IPs that keep failing SSH)"
cat > /etc/fail2ban/jail.d/oddsclub.local <<EOF
[DEFAULT]
backend = systemd
bantime = 1h
findtime = 10m
maxretry = 5
bantime.increment = true

[sshd]
enabled = true
port = $SSH_PORT

[recidive]
enabled = true
EOF
systemctl enable --now fail2ban
systemctl restart fail2ban

say "6/9 Automatic security updates (reboot at 04:30 UTC when needed)"
cat > /etc/apt/apt.conf.d/20auto-upgrades <<'EOF'
APT::Periodic::Update-Package-Lists "1";
APT::Periodic::Unattended-Upgrade "1";
APT::Periodic::AutocleanInterval "7";
EOF
cat > /etc/apt/apt.conf.d/52oddsclub-upgrades <<'EOF'
Unattended-Upgrade::Remove-Unused-Dependencies "true";
Unattended-Upgrade::Automatic-Reboot "true";
Unattended-Upgrade::Automatic-Reboot-Time "04:30";
EOF
systemctl enable --now unattended-upgrades

say "7/9 Kernel network hardening"
cat > /etc/sysctl.d/90-oddsclub.conf <<'EOF'
net.ipv4.conf.all.rp_filter = 1
net.ipv4.conf.default.rp_filter = 1
net.ipv4.conf.all.accept_redirects = 0
net.ipv4.conf.default.accept_redirects = 0
net.ipv6.conf.all.accept_redirects = 0
net.ipv6.conf.default.accept_redirects = 0
net.ipv4.conf.all.send_redirects = 0
net.ipv4.conf.all.accept_source_route = 0
net.ipv6.conf.all.accept_source_route = 0
net.ipv4.tcp_syncookies = 1
net.ipv4.icmp_echo_ignore_broadcasts = 1
kernel.kptr_restrict = 2
kernel.dmesg_restrict = 1
fs.protected_symlinks = 1
fs.protected_hardlinks = 1
vm.swappiness = 10
EOF
sysctl --system >/dev/null

say "8/9 Swap ($SWAP_SIZE) so a build can't run the server out of memory"
if ! swapon --show | grep -q .; then
  fallocate -l "$SWAP_SIZE" /swapfile && chmod 600 /swapfile && mkswap /swapfile >/dev/null && swapon /swapfile
  grep -q '^/swapfile' /etc/fstab || echo '/swapfile none swap sw 0 0' >> /etc/fstab
fi

say "9/9 Logs capped at 500 MB"
install -d /etc/systemd/journald.conf.d
printf '[Journal]\nSystemMaxUse=500M\n' > /etc/systemd/journald.conf.d/size.conf
systemctl restart systemd-journald

say "Done"
cat <<EOF
Check now, in a NEW terminal on your Mac (keep this one open until it works):
  ssh -i ~/.ssh/oddsclub_vps -p $SSH_PORT $ADMIN_USER@<SERVER_IP>
  sudo -v                       # your new sudo password
Root login and passwords are now refused. If you get locked out, use the provider's web console (VNC).

Firewall:
$(ufw status | head -5)
  ... + Cloudflare ranges on 80/443 (re-run 'sudo oddsclub-harden' to refresh the list)
EOF
[[ -f /var/run/reboot-required ]] && warn "A reboot is needed for the updates: sudo reboot"
exit 0
