# Day 1: Server Hardening
- Created a non-root user and a shared group with setgid (2770) on /srv/app
- SSH key-only login, root login disabled, UFW allowing SSH only
- Installed fail2ban and unattended-upgrades; verified after reboot
