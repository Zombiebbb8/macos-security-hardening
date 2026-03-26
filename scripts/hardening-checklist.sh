#!/bin/bash
# macOS Security Hardening Checklist
# Author: Gabriel Aladegbemi
# Date: March 25, 2026
# Usage: sudo bash hardening-checklist.sh
#
# This script checks common macOS security settings and flags issues.
# It does NOT make changes automatically — it reports what needs attention.

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

echo "============================================"
echo "  macOS Security Hardening Checklist"
echo "  $(date)"
echo "============================================"
echo ""

# Check if running as root
if [ "$EUID" -ne 0 ]; then
  echo -e "${RED}[!] Run this script with sudo${NC}"
  exit 1
fi

echo "--- Disk Encryption ---"
if fdesetup status | grep -q "On"; then
  echo -e "${GREEN}[OK] FileVault is enabled${NC}"
else
  echo -e "${RED}[FAIL] FileVault is NOT enabled${NC}"
fi

echo ""
echo "--- Firewall ---"
FW_STATUS=$(/usr/libexec/ApplicationFirewall/socketfilterfw --getglobalstate 2>/dev/null)
if echo "$FW_STATUS" | grep -q "enabled"; then
  echo -e "${GREEN}[OK] Application Firewall is enabled${NC}"
else
  echo -e "${RED}[FAIL] Application Firewall is NOT enabled${NC}"
fi

echo ""
echo "--- System Integrity Protection ---"
SIP_STATUS=$(csrutil status 2>/dev/null)
if echo "$SIP_STATUS" | grep -q "enabled"; then
  echo -e "${GREEN}[OK] SIP is enabled${NC}"
else
  echo -e "${RED}[FAIL] SIP is NOT enabled${NC}"
fi

echo ""
echo "--- SSH Configuration ---"
SSHD_CONFIG="/etc/ssh/sshd_config"
if [ -f "$SSHD_CONFIG" ]; then
  # Check PermitRootLogin
  if grep -q "^PermitRootLogin no" "$SSHD_CONFIG"; then
    echo -e "${GREEN}[OK] SSH root login is disabled${NC}"
  else
    echo -e "${RED}[FAIL] SSH root login may be allowed${NC}"
  fi

  # Check Protocol
  if grep -q "^Protocol 2" "$SSHD_CONFIG"; then
    echo -e "${GREEN}[OK] SSH Protocol 2 enforced${NC}"
  else
    echo -e "${YELLOW}[WARN] SSH Protocol not explicitly set to 2${NC}"
  fi

  # Check MaxAuthTries
  MAX_AUTH=$(grep "^MaxAuthTries" "$SSHD_CONFIG" | awk '{print $2}')
  if [ -n "$MAX_AUTH" ] && [ "$MAX_AUTH" -le 3 ]; then
    echo -e "${GREEN}[OK] MaxAuthTries set to $MAX_AUTH${NC}"
  else
    echo -e "${YELLOW}[WARN] MaxAuthTries is ${MAX_AUTH:-default (6)}${NC}"
  fi
else
  echo -e "${YELLOW}[INFO] No sshd_config found${NC}"
fi

echo ""
echo "--- Home Directory Permissions ---"
for dir in /Users/*/; do
  user=$(basename "$dir")
  if [ "$user" = "Shared" ] || [ "$user" = "Guest" ]; then
    continue
  fi
  perms=$(stat -f "%Lp" "$dir" 2>/dev/null)
  if [ "$perms" -le 750 ] 2>/dev/null; then
    echo -e "${GREEN}[OK] $dir permissions: $perms${NC}"
  else
    echo -e "${YELLOW}[WARN] $dir permissions: $perms (should be 750 or less)${NC}"
  fi
done

echo ""
echo "--- Hostname in /etc/hosts ---"
HOSTNAME=$(hostname -s 2>/dev/null)
if grep -q "$HOSTNAME" /etc/hosts 2>/dev/null; then
  echo -e "${GREEN}[OK] Hostname '$HOSTNAME' found in /etc/hosts${NC}"
else
  echo -e "${YELLOW}[WARN] Hostname not mapped in /etc/hosts${NC}"
fi

echo ""
echo "--- DNS Configuration ---"
RESOLVERS=$(scutil --dns 2>/dev/null | grep "nameserver\[" | awk '{print $3}' | sort -u)
RESOLVER_COUNT=$(echo "$RESOLVERS" | wc -l | tr -d ' ')
if [ "$RESOLVER_COUNT" -ge 2 ]; then
  echo -e "${GREEN}[OK] $RESOLVER_COUNT DNS resolvers configured${NC}"
else
  echo -e "${YELLOW}[WARN] Only $RESOLVER_COUNT DNS resolver configured (recommend 2+)${NC}"
fi

echo ""
echo "--- Listening Ports ---"
echo "Open ports on this machine:"
lsof -i -P -n 2>/dev/null | grep LISTEN | awk '{print $1, $9}' | sort -u | head -20

echo ""
echo "--- Stale LaunchDaemons ---"
echo "Review these for unused services:"
STALE_CANDIDATES=(
  "com.oracle.java"
  "com.examsoft"
  "com.logmein"
  "org.chromium.chromoting"
  "com.parallels.toolbox"
)
for candidate in "${STALE_CANDIDATES[@]}"; do
  if ls /Library/LaunchDaemons/ 2>/dev/null | grep -q "$candidate"; then
    echo -e "${YELLOW}[WARN] Found: $candidate (consider removing)${NC}"
  fi
done

echo ""
echo "--- Software Updates ---"
UPDATES=$(softwareupdate -l 2>&1)
if echo "$UPDATES" | grep -q "No new software available"; then
  echo -e "${GREEN}[OK] System is up to date${NC}"
else
  echo -e "${YELLOW}[WARN] Updates available:${NC}"
  echo "$UPDATES" | grep "Label:" | head -5
fi

echo ""
echo "--- Rootkit Scanner ---"
if command -v rkhunter &>/dev/null; then
  echo -e "${GREEN}[OK] rkhunter is installed${NC}"
else
  echo -e "${YELLOW}[WARN] No rootkit scanner found (install rkhunter)${NC}"
fi

echo ""
echo "============================================"
echo "  Checklist complete"
echo "============================================"
