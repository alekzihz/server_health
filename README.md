# Server Health Check

`server-health-check` is a lightweight, read-only Bash diagnostic for traditional Linux servers. It is designed for Raspberry Pi OS, Debian, and Ubuntu on ARM64 or x86_64. Docker is an optional module; the check works normally without it.

## Run

```bash
chmod +x server-health-check.sh
./server-health-check.sh
./server-health-check.sh --privacy
./server-health-check.sh --output report.txt
```

Reports are written to `reports/server-health-YYYYMMDD-HHMMSS.txt` by default. Exit codes are `0` healthy, `1` warning, and `2` critical.

## Checks

Linux and uptime, CPU/load, RAM/swap, disk space, inodes, selected busy directories, Apache, Nginx, PHP, PHP-FPM, MySQL/MariaDB, failed systemd services, process totals and top consumers, listening TCP port numbers, and optional Docker status.

Absent software is reported as `NOT INSTALLED`/`INFO`; it is not an error. Thresholds are RAM/swap 75%/90%, and disk/inodes 80%/90% for warning/critical.

## Safety and privacy

Server Health Check performs read-only diagnostic checks. It does not request SSH credentials, database passwords, API keys, or private keys. It does not modify system configuration, install packages, restart services, query databases, inspect Docker containers, or automatically repair problems.

`--privacy` redacts the hostname, selected directory paths, and failed systemd service names, making reports safer to share. The tool does not send information over the network.

## Tests

```bash
./tests/test.sh
```

The optional `docker-test/` compose file is only a local lab after host-based testing is complete. Its database password is deliberately test-only; do not reuse it.
