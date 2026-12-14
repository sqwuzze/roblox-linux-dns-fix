#!/usr/bin/env bash
#
# revert-dns.sh — put DNS back to automatic (router / DHCP).
# revert-dns.sh — возвращает DNS обратно на автоматический (роутер / DHCP).
#
# Undo of fix-dns.sh: removes the static Quad9 DNS and re-enables DNS from the router.
# Отмена fix-dns.sh: убирает статический DNS Quad9 и возвращает DNS от роутера.
#
# Usage / Использование:  bash scripts/revert-dns.sh
#
set -uo pipefail

echo "=================================================="
echo "  Revert DNS / Откат DNS (-> авто / роутер)"
echo "=================================================="
echo

# --- 1. Detect default interface / Определяем интерфейс ---
IFACE=$(ip route show default 2>/dev/null | awk '/default/ {print $5; exit}')
if [ -z "$IFACE" ]; then
  echo "Could not auto-detect the interface. / Не удалось определить интерфейс."
  ip -o link show 2>/dev/null | awk -F': ' '{print "  " $2}'
  printf "Enter your interface: "
  read -r IFACE
fi
[ -z "$IFACE" ] && { echo "No interface. Aborting / Выход."; exit 1; }
echo "Interface / Интерфейс: $IFACE"

# --- 2. Detect connection / Ищем подключение ---
CONN=""
HAVE_NM=0
if command -v nmcli >/dev/null 2>&1; then
  HAVE_NM=1
  CONN=$(nmcli -t -f NAME,DEVICE con show --active 2>/dev/null | awk -F: -v i="$IFACE" '$2==i {print $1; exit}')
  if [ -z "$CONN" ]; then
    echo "Active connections / Активные подключения:"
    nmcli -t -f NAME,DEVICE con show --active 2>/dev/null | sed 's/^/  /'
    printf "Enter connection name: "
    read -r CONN
  fi
fi
[ "$HAVE_NM" -eq 1 ] && echo "Connection / Подключение: \"$CONN\""

# --- 3. Confirm / Подтверждение ---
echo
echo "This will remove the static Quad9 DNS and use the router's DNS again."
echo "Это уберёт статический DNS Quad9 и снова будет использоваться DNS роутера."
printf "Proceed? [y/N]: "
read -r ans
case "$ans" in
  [yY]|[yY][eE][sS]) ;;
  *) echo "Cancelled. / Отменено."; exit 0 ;;
esac

# --- 4. Revert permanent config / Откат permanente config ---
if [ "$HAVE_NM" -eq 1 ] && [ -n "$CONN" ]; then
  echo
  echo "-> sudo nmcli con mod \"$CONN\" ipv4.ignore-auto-dns no ipv4.dns \"\" ipv6.ignore-auto-dns no"
  if sudo nmcli con mod "$CONN" ipv4.ignore-auto-dns no ipv4.dns "" ipv6.ignore-auto-dns no; then
    echo "-> sudo nmcli con up \"$CONN\""
    sudo nmcli con up "$CONN" && echo "✅ Reverted. / Откатано." \
      || echo "⚠️  con mod ok, con up failed (reconnect manually) / переподключи вручную"
  else
    echo "❌ nmcli con mod failed / сбой"
  fi
fi

# --- 5. Revert runtime override / Откат runtime ---
if command -v resolvectl >/dev/null 2>&1; then
  echo
  echo "-> sudo resolvectl revert $IFACE   (clear runtime override / чистим временные настройки)"
  sudo resolvectl revert "$IFACE" 2>/dev/null || true
fi

# --- 6. Verify / Проверка ---
echo
echo "--- Verify / Проверка ---"
if command -v resolvectl >/dev/null 2>&1; then
  resolvectl status 2>/dev/null | grep -iE "Current DNS Server|DNS Servers:" | sed 's/^/  /' | head -6 || true
fi
echo
echo "DNS is back to the router/DHCP. Note: Roblox avatars may stop loading again."
echo "DNS вернулся к роутеру/DHCP. Учти: аватарки Roblox снова могут не грузиться."