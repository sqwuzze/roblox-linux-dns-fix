#!/usr/bin/env bash
#
# fix-dns.sh — switch DNS to Quad9 (9.9.9.9) to fix Roblox CDN resolution.
# fix-dns.sh — переключает DNS на Quad9 (9.9.9.9), чтобы починить резолв Roblox-CDN.
#
# It will:
#   1) apply Quad9 DNS at runtime (until reboot), and
#   2) optionally make it permanent via NetworkManager (asks for confirmation).
#
# Он сделает:
#   1) временный DNS на Quad9 (до перезагрузки), и
#   2) по желанию — закрепит навсегда через NetworkManager (спросит подтверждение).
#
# Usage / Использование:  bash scripts/fix-dns.sh
#
set -uo pipefail

QUAD9="9.9.9.9 149.112.112.112"

echo "=================================================="
echo "  Roblox DNS fix / Фикс DNS для Roblox (-> Quad9)"
echo "=================================================="
echo

# --- 1. Detect default interface / Определяем интерфейс по умолчанию ---
IFACE=$(ip route show default 2>/dev/null | awk '/default/ {print $5; exit}')
if [ -z "$IFACE" ]; then
  echo "Could not auto-detect the default interface."
  echo "Не удалось автоматически определить интерфейс по умолчанию."
  echo "Available interfaces / Доступные интерфейсы:"
  ip -o link show 2>/dev/null | awk -F': ' '{print "  " $2}'
  printf "Enter your interface (e.g. enp12s0, wlan0): "
  read -r IFACE
fi
[ -z "$IFACE" ] && { echo "No interface given. Aborting / Интерфейс не задан. Выход."; exit 1; }
echo "Interface / Интерфейс:        $IFACE"

# --- 2. Detect NetworkManager connection / Ищем подключение NetworkManager ---
CONN=""
HAVE_NM=0
if command -v nmcli >/dev/null 2>&1; then
  HAVE_NM=1
  CONN=$(nmcli -t -f NAME,DEVICE con show --active 2>/dev/null | awk -F: -v i="$IFACE" '$2==i {print $1; exit}')
  if [ -z "$CONN" ]; then
    echo "Could not auto-detect the connection for '$IFACE'."
    echo "Не удалось автоматически найти подключение для '$IFACE'."
    echo "Active connections / Активные подключения:"
    nmcli -t -f NAME,DEVICE con show --active 2>/dev/null | sed 's/^/  /'
    printf "Enter connection name (exactly as above): "
    read -r CONN
  fi
fi
[ "$HAVE_NM" -eq 1 ] && echo "Connection / Подключение:    \"$CONN\""

# --- 3. Show plan & confirm / План и подтверждение ---
echo
echo "Planned changes / Что будет сделано:"
echo "  • runtime DNS -> Quad9 ($QUAD9)   [until reboot / до перезагрузки]"
if [ "$HAVE_NM" -eq 1 ]; then
  echo "  • permanent DNS via NetworkManager     [survives reboot / переживёт перезагрузку]"
  echo "    (network will blink for a second / сеть на секунду моргнёт)"
else
  echo "  • NetworkManager not found — runtime only, resets on reboot"
  echo "    (NetworkManager не найден — только временно, слетит при перезагрузке)"
fi
printf "Proceed? [y/N]: "
read -r ans
case "$ans" in
  [yY]|[yY][eE][sS]) ;;
  *) echo "Cancelled. / Отменено."; exit 0 ;;
esac

# --- 4. Apply runtime fix / Временный фикс ---
if command -v resolvectl >/dev/null 2>&1; then
  echo
  echo "-> sudo resolvectl dns $IFACE $QUAD9"
  sudo resolvectl dns "$IFACE" $QUAD9 || { echo "resolvectl failed / сбой"; exit 1; }
  echo "-> sudo resolvectl flush-caches"
  sudo resolvectl flush-caches || true
else
  echo "resolvectl not found; skipping runtime step / не найден, пропускаю."
fi

# --- 5. Make permanent / Закрепляем навсегда ---
if [ "$HAVE_NM" -eq 1 ] && [ -n "$CONN" ]; then
  echo
  echo "-> sudo nmcli con mod \"$CONN\" ipv4.ignore-auto-dns yes ipv4.dns \"$QUAD9\" ipv6.ignore-auto-dns yes"
  if sudo nmcli con mod "$CONN" ipv4.ignore-auto-dns yes ipv4.dns "$QUAD9" ipv6.ignore-auto-dns yes; then
    echo "-> sudo nmcli con up \"$CONN\""
    sudo nmcli con up "$CONN" && echo "✅ Permanent DNS set / DNS закреплён навсегда." \
      || echo "⚠️  con mod ok, but con up failed (reconnect manually) / con up не сработал (переподключи вручную)"
  else
    echo "❌ nmcli con mod failed / сбой nmcli"
  fi
fi

# --- 6. Verify / Проверка ---
echo
echo "--- Verify / Проверка ---"
if command -v resolvectl >/dev/null 2>&1; then
  resolvectl query tr.rbxcdn.com 2>/dev/null | sed 's/^/  /' | head -6 || echo "  (no result / пусто)"
fi
echo
echo "If IP addresses appeared above, fully restart Roblox."
echo "Если выше появились IP-адреса — полностью перезапусти Roblox."