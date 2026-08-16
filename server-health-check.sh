#!/usr/bin/env bash
# Server Health Check — read-only diagnostics for Linux hosts.

set -o pipefail

VERSION="1.0.0"
PRIVACY=0
OUTPUT=""
REPORT_FILE=""
OK_COUNT=0 INFO_COUNT=0 WARNING_COUNT=0 CRITICAL_COUNT=0 SKIPPED_COUNT=0
WARNINGS=() CRITICALS=()

usage() {
  cat <<'EOF'
Usage: server-health-check.sh [--privacy] [--output FILE] [--help]

Read-only Linux server health diagnostics. A report is saved to reports/ by
default and is also printed to standard output.

Options:
  --privacy        redact identifying host and service details
  --output FILE    write the report to FILE
  --help           show this help
EOF
}

while [ "$#" -gt 0 ]; do
  case "$1" in
    --privacy) PRIVACY=1 ;;
    --output) shift; [ -n "${1:-}" ] || { echo "--output requires a file path" >&2; exit 64; }; OUTPUT=$1 ;;
    --help|-h) usage; exit 0 ;;
    *) echo "Unknown option: $1" >&2; usage >&2; exit 64 ;;
  esac
  shift
done

if [ -n "$OUTPUT" ]; then
  REPORT_FILE=$OUTPUT
else
  mkdir -p reports 2>/dev/null || { echo "Cannot create reports directory" >&2; exit 1; }
  REPORT_FILE="reports/server-health-$(date +%Y%m%d-%H%M%S).txt"
fi

mkdir -p "$(dirname "$REPORT_FILE")" 2>/dev/null || { echo "Cannot create report directory" >&2; exit 1; }
: > "$REPORT_FILE" 2>/dev/null || { echo "Cannot write report: $REPORT_FILE" >&2; exit 1; }

emit() { printf '%s\n' "$*" | tee -a "$REPORT_FILE"; }
section() { emit; emit "$1"; emit "--------------------------------"; }
command_exists() { command -v "$1" >/dev/null 2>&1; }

record() {
  local level=$1 message=$2
  case "$level" in
    OK) OK_COUNT=$((OK_COUNT + 1));;
    INFO) INFO_COUNT=$((INFO_COUNT + 1));;
    WARNING) WARNING_COUNT=$((WARNING_COUNT + 1)); WARNINGS+=("$message");;
    CRITICAL) CRITICAL_COUNT=$((CRITICAL_COUNT + 1)); CRITICALS+=("$message");;
    SKIPPED) SKIPPED_COUNT=$((SKIPPED_COUNT + 1));;
  esac
  emit "[$level] $message"
}

percent_status() {
  local pct=$1 warning=$2 critical=$3
  if [ "$pct" -ge "$critical" ] 2>/dev/null; then echo CRITICAL
  elif [ "$pct" -ge "$warning" ] 2>/dev/null; then echo WARNING
  else echo OK; fi
}

service_active() {
  # Exit 0 only when a named unit or process appears active. No changes are made.
  local svc
  for svc in "$@"; do
    if command_exists systemctl && systemctl is-active --quiet "$svc" 2>/dev/null; then return 0; fi
    if command_exists pgrep && pgrep -x "$svc" >/dev/null 2>&1; then return 0; fi
  done
  return 1
}

emit "==================================="
emit "LINUX SERVER HEALTH CHECK"
emit "==================================="
emit "Generated: $(date '+%Y-%m-%d %H:%M:%S %Z')"

section "SYSTEM"
if [ -r /etc/os-release ]; then
  # shellcheck disable=SC1091
  . /etc/os-release
  emit "OS: ${PRETTY_NAME:-${NAME:-Unknown}}"
else
  emit "OS: $(uname -s 2>/dev/null || echo Unknown)"
fi
emit "Kernel: $(uname -r 2>/dev/null || echo Unknown)"
emit "Architecture: $(uname -m 2>/dev/null || echo Unknown)"
if [ "$PRIVACY" -eq 1 ]; then emit "Hostname: [REDACTED]"; else emit "Hostname: $(hostname 2>/dev/null || echo Unknown)"; fi
if command_exists uptime; then emit "Uptime: $(uptime -p 2>/dev/null || uptime 2>/dev/null || echo Unknown)"; fi
record INFO "System information collected"

section "CPU"
CORES=$(getconf _NPROCESSORS_ONLN 2>/dev/null || nproc 2>/dev/null || echo 1)
CPU_MODEL=$(awk -F: '/model name|Hardware|^Processor/{gsub(/^ +/, "", $2); print $2; exit}' /proc/cpuinfo 2>/dev/null)
LOAD=$(awk '{print $1}' /proc/loadavg 2>/dev/null)
emit "Cores: $CORES"
[ -n "$CPU_MODEL" ] && emit "Model: $CPU_MODEL"
if [ -n "$LOAD" ] && [[ "$CORES" =~ ^[0-9]+$ ]]; then
  emit "Load average (1m): $LOAD"
  LOAD_LEVEL=$(awk -v l="$LOAD" -v c="$CORES" 'BEGIN { if (l >= c*1.5) print "CRITICAL"; else if (l >= c) print "WARNING"; else print "OK" }')
  record "$LOAD_LEVEL" "CPU load: $LOAD across $CORES core(s)"
else
  record SKIPPED "CPU load unavailable"
fi

section "MEMORY"
if command_exists free; then
  read -r MEM_TOTAL MEM_AVAILABLE SWAP_TOTAL SWAP_USED < <(free -b 2>/dev/null | awk '/^Mem:/ {m=$2; a=$7} /^Swap:/ {s=$2; u=$3} END {print m, a, s, u}')
  if [[ "${MEM_TOTAL:-}" =~ ^[0-9]+$ ]] && [ "$MEM_TOTAL" -gt 0 ]; then
    MEM_USED=$((MEM_TOTAL - MEM_AVAILABLE)); MEM_PCT=$((MEM_USED * 100 / MEM_TOTAL))
    emit "Total: $(numfmt --to=iec-i --suffix=B "$MEM_TOTAL" 2>/dev/null || echo "${MEM_TOTAL} bytes")"
    emit "Used: $(numfmt --to=iec-i --suffix=B "$MEM_USED" 2>/dev/null || echo "${MEM_USED} bytes")"
    emit "Available: $(numfmt --to=iec-i --suffix=B "$MEM_AVAILABLE" 2>/dev/null || echo "${MEM_AVAILABLE} bytes")"
    emit "Usage: ${MEM_PCT}%"
    record "$(percent_status "$MEM_PCT" 75 90)" "RAM usage: ${MEM_PCT}%"
    if [[ "${SWAP_TOTAL:-0}" =~ ^[0-9]+$ ]] && [ "$SWAP_TOTAL" -gt 0 ]; then
      SWAP_PCT=$((SWAP_USED * 100 / SWAP_TOTAL)); emit "Swap: $(numfmt --to=iec-i --suffix=B "$SWAP_USED" 2>/dev/null || echo "${SWAP_USED} bytes") used of $(numfmt --to=iec-i --suffix=B "$SWAP_TOTAL" 2>/dev/null || echo "${SWAP_TOTAL} bytes") (${SWAP_PCT}%)"
      record "$(percent_status "$SWAP_PCT" 75 90)" "Swap usage: ${SWAP_PCT}%"
    else
      emit "Swap: not configured"; record INFO "Swap is not configured"
    fi
  else record SKIPPED "Memory information unavailable"; fi
else record SKIPPED "free command not available"; fi

section "DISK"
DISK_FOUND=0
while IFS=$'\t' read -r fs mount pct; do
  [ -n "$mount" ] || continue; DISK_FOUND=1
  if [[ "$pct" =~ ^[0-9]+$ ]]; then
    emit "$mount ($fs): ${pct}%"
    record "$(percent_status "$pct" 80 90)" "Disk $mount: ${pct}%"
  else
    emit "$mount ($fs): unavailable"
    record SKIPPED "Disk usage unavailable for $mount"
  fi
done < <(df -P -x tmpfs -x devtmpfs -x squashfs 2>/dev/null | awk 'NR>1 {p=$5; sub(/%/, "", p); print $1 "\t" $6 "\t" p}')
[ "$DISK_FOUND" -eq 1 ] || record SKIPPED "Disk information unavailable"

section "INODES"
INODE_FOUND=0
while IFS=$'\t' read -r fs mount pct; do
  [ -n "$mount" ] || continue; INODE_FOUND=1
  if [[ "$pct" =~ ^[0-9]+$ ]]; then
    emit "$mount ($fs): ${pct}%"
    record "$(percent_status "$pct" 80 90)" "Inodes $mount: ${pct}%"
  else
    emit "$mount ($fs): unavailable"
    record SKIPPED "Inode usage unavailable for $mount"
  fi
done < <(df -Pi -x tmpfs -x devtmpfs -x squashfs 2>/dev/null | awk 'NR>1 {p=$5; sub(/%/, "", p); print $1 "\t" $6 "\t" p}')
[ "$INODE_FOUND" -eq 1 ] || record SKIPPED "Inode information unavailable"

section "BUSY DIRECTORIES"
DIR_INDEX=0
for dir in /tmp /var/tmp /var/log /var/cache /var/lib/php/sessions; do
  [ -d "$dir" ] || continue
  DIR_INDEX=$((DIR_INDEX + 1)); LABEL=$dir; [ "$PRIVACY" -eq 1 ] && LABEL="Directory #$DIR_INDEX"
  FILES=$(timeout 5 find "$dir" -xdev -maxdepth 3 -type f -printf . 2>/dev/null | wc -c)
  FIND_RC=${PIPESTATUS[0]}
  SIZE=$(timeout 5 du -shx "$dir" 2>/dev/null | awk '{print $1}')
  if [ "$FIND_RC" -eq 124 ]; then emit "$LABEL: SKIPPED (count exceeded 5 seconds)"; record SKIPPED "$LABEL file count timed out"
  else emit "$LABEL: approx. $FILES files (depth <= 3), size: ${SIZE:-unavailable}"; record INFO "$LABEL metrics collected"; fi
done
[ "$DIR_INDEX" -gt 0 ] || record INFO "No configured temporary or cache directories found"

section "APACHE"
APACHE_BIN=""; command_exists apache2 && APACHE_BIN=apache2; command_exists httpd && APACHE_BIN=${APACHE_BIN:-httpd}
if [ -z "$APACHE_BIN" ]; then emit "Installed: NO"; record INFO "Apache not installed"
else
  emit "Installed: YES"; APACHE_VERSION=$($APACHE_BIN -v 2>/dev/null | awk -F/ '/Server version/{print $2; exit}')
  [ -n "$APACHE_VERSION" ] && emit "Version: $APACHE_VERSION"
  if service_active apache2 httpd; then emit "Status: RUNNING"; record OK "Apache is running"; else emit "Status: STOPPED"; record WARNING "Apache is installed but not running"; fi
fi

section "NGINX"
if ! command_exists nginx; then emit "Installed: NO"; record INFO "Nginx not installed"
else
  emit "Installed: YES"; NGINX_VERSION=$(nginx -v 2>&1 | sed -n 's/.*nginx\/\([^ ]*\).*/\1/p'); [ -n "$NGINX_VERSION" ] && emit "Version: $NGINX_VERSION"
  if service_active nginx; then emit "Status: RUNNING"; record OK "Nginx is running"; else emit "Status: STOPPED"; record WARNING "Nginx is installed but not running"; fi
fi

section "PHP"
if ! command_exists php; then emit "Installed: NO"; record INFO "PHP not installed"
else
  PHP_VERSION=$(php -r 'echo PHP_VERSION;' 2>/dev/null); emit "Installed: YES"; emit "Version: ${PHP_VERSION:-unknown}"
  PHP_SETTINGS=$(php -r 'foreach (["memory_limit","max_execution_time","upload_max_filesize","post_max_size","max_input_time"] as $k) echo "$k=".ini_get($k)."\n";' 2>/dev/null)
  [ -n "$PHP_SETTINGS" ] && emit "$PHP_SETTINGS"
  record OK "PHP is installed"
fi

section "PHP-FPM"
FPM_UNITS=()
if command_exists systemctl; then mapfile -t FPM_UNITS < <(systemctl list-unit-files 'php*-fpm.service' --no-legend 2>/dev/null | awk '{print $1}'); fi
if [ "${#FPM_UNITS[@]}" -eq 0 ] && command_exists pgrep && pgrep -f '[p]hp-fpm' >/dev/null 2>&1; then emit "Status: RUNNING"; record OK "PHP-FPM process is running"
elif [ "${#FPM_UNITS[@]}" -eq 0 ]; then emit "Installed: NO"; record INFO "PHP-FPM not installed"
else
  for unit in "${FPM_UNITS[@]}"; do if service_active "$unit"; then emit "$unit: RUNNING"; record OK "PHP-FPM is running"; else emit "$unit: STOPPED"; record WARNING "PHP-FPM is installed but not running"; fi; done
fi

section "DATABASE"
DB_BIN=""; for candidate in mariadb mysql mysqld mariadbd; do command_exists "$candidate" && { DB_BIN=$candidate; break; }; done
if [ -z "$DB_BIN" ]; then emit "Installed: NO"; record INFO "MySQL/MariaDB not installed"
else
  emit "Installed: YES"; DB_VERSION=$($DB_BIN --version 2>/dev/null | sed -n '1p'); [ -n "$DB_VERSION" ] && emit "Version: $DB_VERSION"
  if service_active mariadb mysql mysqld; then emit "Status: RUNNING"; record OK "Database service is running"; else emit "Status: STOPPED"; record WARNING "Database software is installed but service is not running"; fi
fi

section "SYSTEMD"
if command_exists systemctl && systemctl --failed --no-legend --plain >/dev/null 2>&1; then
  mapfile -t FAILED_UNITS < <(systemctl --failed --no-legend --plain 2>/dev/null | awk '{print $1}')
  emit "Failed services: ${#FAILED_UNITS[@]}"
  if [ "${#FAILED_UNITS[@]}" -gt 0 ]; then
    if [ "$PRIVACY" -eq 1 ]; then emit "Service names: [REDACTED]"; else printf '%s\n' "${FAILED_UNITS[@]}" | tee -a "$REPORT_FILE"; fi
    record WARNING "${#FAILED_UNITS[@]} failed systemd service(s)"
  else record OK "No failed systemd services"; fi
else emit "SKIPPED: systemd is unavailable or inaccessible"; record SKIPPED "Cannot inspect systemd services"; fi

section "PROCESSES"
if command_exists ps; then
  PROCESS_COUNT=$(ps -e --no-headers 2>/dev/null | wc -l); emit "Total processes: $PROCESS_COUNT"; record INFO "Process count: $PROCESS_COUNT"
  emit "Top CPU (command, CPU%):"; ps -eo comm=,pcpu= --sort=-pcpu 2>/dev/null | head -n 5 | tee -a "$REPORT_FILE"
  emit "Top memory (command, MEM%):"; ps -eo comm=,pmem= --sort=-pmem 2>/dev/null | head -n 5 | tee -a "$REPORT_FILE"
else record SKIPPED "ps command unavailable"; fi

section "LISTENING PORTS"
if command_exists ss; then
  PORTS=$(ss -lntH 2>/dev/null | awk '{a=$4; sub(/^.*:/, "", a); if (a ~ /^[0-9]+$/) print a}' | sort -nu | uniq)
  if [ -n "$PORTS" ]; then printf '%s\n' "$PORTS" | tee -a "$REPORT_FILE"; record INFO "Listening TCP ports collected"; else record INFO "No listening TCP ports found"; fi
else record SKIPPED "ss command unavailable"; fi

section "DOCKER (OPTIONAL)"
if ! command_exists docker; then emit "Not installed."; record INFO "Docker not installed"
elif ! docker info >/dev/null 2>&1; then emit "Installed: YES"; emit "Daemon: NOT RUNNING OR INACCESSIBLE"; record INFO "Docker daemon not running or inaccessible"
else
  RUNNING=$(docker ps -q 2>/dev/null | wc -l); STOPPED=$(docker ps -aq --filter status=exited 2>/dev/null | wc -l); RESTARTING=$(docker ps -q --filter status=restarting 2>/dev/null | wc -l)
  emit "Installed: YES"; emit "Daemon: RUNNING"; emit "Running: $RUNNING"; emit "Stopped: $STOPPED"; emit "Restarting: $RESTARTING"
  if [ "$RESTARTING" -gt 0 ]; then record WARNING "Docker restarting containers: $RESTARTING"; else record OK "Docker daemon is running"; fi
fi

emit; emit "==================================="; emit "SERVER HEALTH SUMMARY"; emit "==================================="
emit "OK:       $OK_COUNT"; emit "INFO:     $INFO_COUNT"; emit "WARNING:  $WARNING_COUNT"; emit "CRITICAL: $CRITICAL_COUNT"; emit "SKIPPED:  $SKIPPED_COUNT"
if [ "${#CRITICALS[@]}" -gt 0 ]; then emit; emit "CRITICAL"; printf '%s\n' "${CRITICALS[@]}" | tee -a "$REPORT_FILE"; fi
if [ "${#WARNINGS[@]}" -gt 0 ]; then emit; emit "WARNINGS"; printf '%s\n' "${WARNINGS[@]}" | tee -a "$REPORT_FILE"; fi
if [ "$CRITICAL_COUNT" -gt 0 ]; then OVERALL=CRITICAL; EXIT_CODE=2
elif [ "$WARNING_COUNT" -gt 0 ]; then OVERALL=WARNING; EXIT_CODE=1
else OVERALL=HEALTHY; EXIT_CODE=0; fi
emit; emit "Overall status: $OVERALL"; emit "Report saved: $REPORT_FILE"
exit "$EXIT_CODE"
