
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
## Day 6: troubleshooting (5 breaks)
- Break 1, wrong permissions on app.py: systemctl showed status=2; the real cause was in the app's own log line, `Permission denied (Errno 13)`. Fix: chmod 644. Verified as the service user with `sudo -u appsvc cat`.
- Break 2, port in use: systemctl showed status=1; the log had `OSError: [Errno 98] Address already in use`. `ss -tlnp` showed the owner PID. Fix: stop the other process, reset-failed, restart.
- Break 2 detail: 127.0.0.0:8080 did not conflict with 127.0.0.1:8080. A conflict needs the same address and port.
- Break 3, bad /etc/hosts entry: getent returned the fake IP, dig @8.8.8.8 returned the real one. Local resolution was the problem. Fix: remove the line.
- Break 4, HTTPS blocked by ufw (simulated): curl to 443 timed out while ss showed nginx on 0.0.0.0:443. Listening does not mean reachable. Fix: remove the deny rule and confirm ALLOW IN with ufw status numbered.
- Break 4 detail: from the host, curl -I returned 501 for HEAD. The app only defines do_GET, so the connection reached the app; the 501 is the app's answer, not a firewall failure.
- Break 5, inode exhaustion (tmpfs, 50 inodes, simulated): df -h showed free space, df -i showed 100%. Removing 10 files dropped inodes to 80%; creating 10 new files brought them back to 100%. Cleanup: unmount and rmdir.
- Lesson: a full disk and a full inode table look different. df -h shows space, df -i shows inodes.
## Day 7: Docker Compose
- Compose stack: webapp (expose only), nginx (ports 8081:80), db (postgres with volume)
- expose vs ports: expose is for other containers only; ports publishes to the host
- Service names as hostnames: nginx proxies to http://webapp:8080 over the compose network
- Volume dbdata: down keeps data, down -v deletes it
- depends_on with condition: service_healthy gives db -> webapp -> nginx startup order
- nginx healthcheck failed with localhost (IPv6 ::1 tried first); fixed by using 127.0.0.1
- Lesson: read the health log before guessing the cause
- Broke upstream name to wrongname: nginx exited (1), log "host not found in upstream"; config errors stop startup
- Stopped webapp: nginx returned 502, log showed connect() failed (113 Host is unreachable); nginx healthcheck went unhealthy, then healthy again after webapp restarted
## Day 8: GitHub Actions
- day7-compose.yml: runs docker compose up --wait on a clean runner; password comes from a GitHub Secret; cleanup with down -v
- ci.yml: hadolint lint, build tagged with the commit sha, test the built image with a retry loop, push to GHCR only from main
- Broke it: "Invalid container name" came from a stray character in the YAML; cat -A showed it
- Lesson: build once, test that same image, push that same image

## Day 9: Terraform on Azure
- Flow: init -> plan -> apply -> destroy. plan previews, apply executes and updates the state
- Created a resource group with the azurerm provider
- az login with a device code from the VM was blocked by security defaults (AADSTS530035)
- State records what Terraform manages; tfstate and .terraform/ are in .gitignore
- Drift: a tag added in the portal showed up in plan as `"owner" = "rizk" -> null`; fixed by adding it to the code
- Variables make the same code reusable (location, env); outputs return values such as the resource group name
- destroy removed the resource group and apply recreated it from the same code
