
## Break 1: wrong permissions on app.py
- Symptom: webapp failed; http://localhost redirected (301), HTTPS returned 502
- Diagnosis: systemctl status -> journalctl -u webapp -n 30 -> "can't open file ... Errno 13 Permission denied"
- Root cause: chmod 000 on /opt/webapp/app.py; the service user (appsvc) could not read it
- Fix: chmod 644, systemctl reset-failed, restart
- Lesson: read the app's own log line, not only systemd's; test as the service user (sudo -u appsvc)
## Break 2: port already in use
- Symptom: webapp failed to start (status=1/FAILURE) and restarted in a loop
- Diagnosis: journalctl -> "OSError: [Errno 98] Address already in use" at app.py line 18; ss -tlnp | grep 8080 -> another python3 (pid 8506)
- Root cause: another process was already listening on 127.0.0.1:8080
- Fix: stop that process, reset-failed, restart webapp
- Lesson: a conflict needs the same address AND port (127.0.0.0:8080 did not conflict); ss shows the owner PID, ps aux does not
## Break 3: Wrong Entry in /etc/hosts

- Symptom: Unable to connect to google.com.
- Root cause: Incorrect IP mapping in /etc/hosts.
- Diagnosis: getent returned 1.2.3.4.
- DNS check: dig @8.8.8.8 returned a different IP.
- Error: curl exit code 28 (Connection timeout).
- Fix: Removed incorrect entry from /etc/hosts.
- Verification: getent returned Google's IPv6 address.
- HTTP test: Returned 301 Moved Permanently.
- HTTPS test: Returned 301 Moved.
- Lesson: Compare system name resolution with direct DNS queries.
## Break 4: Firewall Blocking HTTPS (Port 443)

- **Scenario:** Nginx is running and listening on port 443, but external HTTPS connections to the VM fail.
- **Symptom:** `curl -k -m 5 https://10.97.0.79` returns `Connection timed out`.
- **Diagnosis:**
  - `sudo ss -tlnp | grep :443` confirms Nginx is listening on `0.0.0.0:443`.
  - `sudo ufw status numbered` reveals a `DENY IN` rule for `443/tcp`.
- **Root Cause:** UFW firewall blocks incoming HTTPS traffic on port 443.
- **Simulation:** Added a deny rule using `sudo ufw insert 1 deny 443/tcp`.
- **Fix:** Removed the deny rule using `sudo ufw delete deny 443/tcp`.
- **Verification:** `sudo ufw status numbered` confirmed ALLOW IN on 443/tcp.
- From the host, `curl -k -m 5 -I https://10.97.0.79` reached Nginx and returned `501 Unsupported method ('HEAD')`.
- This confirms HTTPS connectivity. The 501 response indicates that the application does not support HEAD; it is not a firewall failure.
- **Lesson:** A service can be running and listening on a port while the firewall still blocks external connections.
## Break 5: Inode Exhaustion

- **Scenario:** The filesystem has free disk space, but cannot create new files.
- **Simulation:** Mounted a tmpfs filesystem with a 50 MB size limit and 50 inodes:
  `sudo mount -t tmpfs -o size=50M,nr_inodes=50 tmpfs /mnt/small`
- **Symptom:** Creating more files failed with `No space left on device`.
- **Diagnosis:**
  - `df -h /mnt/small` showed 0% disk space used.
  - `df -i /mnt/small` showed 100% inode usage and 0 free inodes.
- **Root Cause:** The filesystem ran out of available inodes, not disk space.
- **Fix:** Removed unnecessary files using `sudo rm /mnt/small/f{1..10}`.
- **Verification:** Inode usage dropped to 80%, freeing 10 inodes. Successfully created 10 new files, and inode usage returned to 100%.
- **Cleanup:** Unmounted the tmpfs filesystem and removed `/mnt/small`.
- **Lesson:** A filesystem can have free disk space but still reject new files when all inodes are exhausted. Use `df -i` to diagnose inode exhaustion.
