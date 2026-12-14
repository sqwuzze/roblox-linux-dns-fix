#!/usr/bin/env bash
#
# check-dns.sh — read-only diagnostics: does Roblox CDN resolve?
# check-dns.sh — диагностика (только чтение): резолвится ли Roblox-CDN?
#
# This script changes NOTHING. It only checks your DNS.
# Этот скрипт НИЧЕГО не меняет. Он только проверяет DNS.
#
# Usage / Использование:  bash scripts/check-dns.sh
#
set -uo pipefail

# Roblox domains that MUST have A records (the CDN chain that breaks + main site).
# Note: the apex `rbxcdn.com` and `client.roblox.com` have NO A record by design
# (they only serve CNAMEs), so they are intentionally NOT tested here.
DOMAINS="tr.rbxcdn.com trns1.rbxcdn.com assetgame.roblox.com www.roblox.com"
total=$(printf '%s\n' $DOMAINS | wc -w)

echo "=================================================="
echo "  Roblox DNS check / Проверка DNS для Roblox"
echo "=================================================="
echo

# 1. Current DNS servers
echo "--- Current DNS / Текущий DNS ---"
if command -v resolvectl >/dev/null 2>&1; then
  resolvectl status 2>/dev/null \
    | grep -iE "Current DNS Server|DNS Servers:" \
    | sed 's/^/  /' | head -8 || echo "  (no data / нет данных)"
else
  echo "  resolvectl not available / недоступен; /etc/resolv.conf:"
  grep -E '^nameserver' /etc/resolv.conf 2>/dev/null | sed 's/^/  /' || echo "  (empty / пусто)"
fi
echo

# 2. Test each domain (what apps actually see via system DNS)
echo "--- Resolution test / Тест резолва ---"
broken=0
for d in $DOMAINS; do
  if out=$(getent hosts "$d" 2>/dev/null) && [ -n "$out" ]; then
    ip=$(printf '%s\n' "$out" | awk '{print $1; exit}')
    printf '  [ OK ] %-22s -> %s\n' "$d" "$ip"
  else
    printf '  [FAIL] %-22s -> NOT RESOLVED / не резолвится\n' "$d"
    broken=$((broken + 1))
  fi
done
echo

# 3. Verdict
echo "--- Verdict / Вердикт ---"
if [ "$broken" -eq 0 ]; then
  echo "  ✅ DNS works. Roblox CDN resolves fine."
  echo "  ✅ DNS работает. Roblox-CDN резолвится нормально."
  echo "  If avatars still don't load, it's NOT a DNS problem."
  echo "  Если аватарки не грузятся — дело НЕ в DNS."
  exit 0
else
  echo "  ❌ DNS does NOT resolve $broken of $total Roblox domains."
  echo "  ❌ DNS НЕ резолвит $broken из $total доменов Roblox."
  echo
  echo "  This is exactly the problem this repo fixes."
  echo "  Это та самая проблема, которую чинит этот репозиторий."
  echo "  Apply the fix / Применить фикс:  bash scripts/fix-dns.sh"
  exit 1
fi