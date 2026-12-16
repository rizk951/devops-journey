
# Day 1: Server Hardening
- Created a non-root user and a shared group with setgid (2770) on /srv/app
- SSH key-only login, root login disabled, UFW allowing SSH only
- Installed fail2ban and unattended-upgrades; verified after reboot
## Day 2: processes and systemd

### Processes
- Inspect: `ps aux --sort=-%mem | head -5`, `pgrep -u deploy -a`, `pstree -p`, `htop`
- Every process has a PID and a parent (PPID); everything descends from systemd (PID 1)
- `pgrep` searches processes by name itself; `grep` filters piped text
  (`ps aux | pgrep x` is pointless, `ps aux | grep x` is correct)
- Signals: `kill -15` (SIGTERM) asks the process to exit cleanly (try first);
  `kill -9` (SIGKILL) is killed by the kernel with no cleanup (last resort)
- `sleep 900 &` runs a job in the background; `Terminated` / `Killed` shows which signal ended it

### systemd service
- Wrote heartbeat.sh and heartbeat.service (User=deploy, Restart=on-failure)
- `daemon-reload` makes systemd re-read unit files; `enable` = start at boot,
  `start` = start now (`enable --now` does both)
- Logs: `systemctl status heartbeat`, `journalctl -u heartbeat -n 20 --no-pager`
- Get the PID from systemd instead of typing it: `systemctl show -p MainPID --value heartbeat`
- kill -9 -> restarted automatically (counts as failure)
- kill -15 -> stayed dead (clean exit); use Restart=always to restart in every case
- Ubuntu 24.04 starts sshd through ssh.socket (socket activation); never stop it on a remote server

### Troubleshooting
- Broke it twice: wrong path in ExecStart, and missing +x. Both gave status=203/EXEC
- Diagnosis order: journalctl -u -> does the file exist -> has +x -> shebang correct
- Restart loop hit the start limit ("repeated too quickly"); fixed with `reset-failed`
- A restart only reveals a broken config; the break happens when the file or path changes

## Day 3: networking and DNS
- Layers: IP/route -> DNS -> firewall -> port -> app. Test from near to far
- ip a / ip r: eth0 10.97.0.79/24, default via 10.97.0.1 (DHCP); same-subnet traffic goes direct
- ping gateway -> ping 8.8.8.8 -> ping name: isolates local network vs internet vs DNS
- dig: NXDOMAIN = server answered, name doesn't exist; "no servers could be reached" = DNS server not answering
- dig @8.8.8.8 bypasses the local resolver; getent hosts shows what the system really uses
- Correction: dig returned the /etc/hosts entry too, because it queried the local systemd-resolved stub
- Python http.server on 8080: timeout while UFW blocked it, 200 after `ufw allow`, refused after the server was killed
- Timeout = packets dropped (firewall/routing); refused = host reachable but nothing listening
- `ss -tlnp` shows listeners, but UFW can still block a port that is listening
- netcheck.sh runs the diagnosis in order
## Day 4: Nginx reverse proxy
- App listens on 127.0.0.1:8080 only; Nginx exposes :80
- Dedicated system user `appsvc` (nologin, no sudo); NoNewPrivileges + PrivateTmp
- `nginx -t` before `reload` (reload keeps connections, restart drops them)
- 502 Bad Gateway = Nginx is fine, the upstream is down (error.log: connect() failed 111)
- Localhost-bound app: "refused" from outside with ufw open, "timeout" once ufw blocks the port
- Firewall cleanup: duplicate rules (80 and 80/tcp); keep protocol explicit
## Day 5: disks, LVM and TLS
- lsblk, df -h, df -i, findmnt: root is ext4 on sda1, 13% used
- Find what ate the space: du -xhd1 / then go down; /var was the biggest
- LVM: PV -> VG -> LV; lvextend -r grows LV and filesystem together, online
- Always check `findmnt` before writing: files written to an unmounted dir land on the root fs
- Self-signed cert with subjectAltName; curl fails without -k or --cacert
- nginx -t caught a wrong key path before reload; 80 redirects (301) to 443
