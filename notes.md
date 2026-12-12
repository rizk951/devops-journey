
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
