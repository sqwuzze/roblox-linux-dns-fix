# 🎮 Roblox on Linux: missing avatars and textures? Fix it with DNS

> 🇷🇺 **Русская версия:** [README.md](README.md)

**Symptom:** Roblox (via [Sober](https://sober.vinegarhq.org/) / Vinegar / Voidstrap)
launches and lets you log in, games open — but **avatars, thumbnails and textures don't
load**: grey circles instead of faces, empty game thumbnails, blurry or missing textures.

**Cause:** your ISP or router **mangles DNS responses** for Roblox's CDN servers
(`rbxcdn.com`). In short: the domain `tr.rbxcdn.com` (where avatars and thumbnails are
loaded from) points via CNAME to `trns1.rbxcdn.com`, and your DNS — the router, and often
even public `8.8.8.8` (Google) / `1.1.1.1` (Cloudflare) — returns an **empty answer with no
IP addresses** (a so-called NODATA). The client has nowhere to download the images from —
hence the grey avatars.

**Fix:** switch your DNS to **Quad9 (`9.9.9.9`)** — it resolves this chain correctly and
returns real IP addresses. Bonus: Quad9 also blocks known malicious domains, so it's a
security plus as well.

> ⚠️ This fix solves the **DNS** problem specifically (when Roblox server addresses don't
> resolve). If your ISP blocks Roblox traffic itself (DPI blocking — "the site just won't
> open"), DNS won't help here — you need a different tool (e.g. zapret). But in 9 out of 10
> cases on Linux the problem is exactly the DNS issue described above.

---

## ⚡ Quick fix (copy & paste)

Open a terminal and run these in order. You'll need your admin password (sudo).

**1. Find your network connection name and interface:**

```bash
nmcli -t -f NAME,DEVICE,TYPE con show --active
```

You'll see a line like `Wired connection 1:enp12s0:802-3-ethernet` or
`MyWiFi:wlan0:802-11-wireless`. Remember the **connection name** (before the first colon)
and the **interface** (between the colons, e.g. `enp12s0` or `wlan0`).

**2. Temporarily switch DNS to Quad9** (works until reboot):

```bash
sudo resolvectl dns enp12s0 9.9.9.9 149.112.112.112
sudo resolvectl flush-caches
```

> 🔁 Replace `enp12s0` with **your** interface from step 1.

**3. Check that it's fixed** — IP addresses should now appear:

```bash
resolvectl query tr.rbxcdn.com
```

If you see lines with IPs (`13.249.x.x`, `88.221.x.x`, etc.) — it worked.
**Fully close and reopen Roblox** — avatars should start loading. 🎉

**4. Make it permanent** (otherwise it resets after reboot) — see [Step 3](#-step-3-make-it-permanent).

---

## 🔍 Step 1. Confirm it's really DNS

Before changing anything, let's verify the hypothesis. In a terminal:

```bash
getent hosts tr.rbxcdn.com
```

- **The command printed nothing** (empty) → DNS can't find Roblox's servers. That's our
  problem, continue. ✅
- **It printed a line with IP addresses** → DNS is fine, the issue is something else
  (see [FAQ](#-faq)).

To see in detail what your DNS returns:

```bash
resolvectl query tr.rbxcdn.com
```

When broken, you'll see only the CNAME pointer with no IP addresses (or nothing / `NXDOMAIN`).
When working — a list of IP addresses.

> 💡 You can also check another Roblox domain: `getent hosts rbxcdn.com` or
> `getent hosts trns1.rbxcdn.com`. If all three are empty — the diagnosis is confirmed.

---

## 🛠 Step 2. Temporary fix (until reboot)

This method changes DNS "on the fly", without reconnecting the network. Downside — it
**resets after reboot** or network reconnect. Upside — it's easy to revert.

```bash
# Substitute YOUR interface from step 1:
sudo resolvectl dns enp12s0 9.9.9.9 149.112.112.112

# Flush cached (old/empty) DNS records:
sudo resolvectl flush-caches
```

Check:

```bash
resolvectl query tr.rbxcdn.com
```

IP addresses appeared? Great — restart Roblox and check the avatars.

---

## 💾 Step 3. Make it permanent

To keep Quad9 as your DNS server across reboots, we save the change in NetworkManager
(that's how network is configured on most Linux distributions: Ubuntu, Fedora, Mint, Arch, etc.).

**1. Set the DNS for your connection** (substitute your connection name from step 1):

```bash
sudo nmcli con mod "Wired connection 1" \
  ipv4.ignore-auto-dns yes \
  ipv4.dns "9.9.9.9 149.112.112.112" \
  ipv6.ignore-auto-dns yes
```

> 🔁 `"Wired connection 1"` is the **connection name** from step 1 (before the first colon).
> If the name has spaces or special characters — keep the quotes.
>
> What the parameters do:
> - `ipv4.ignore-auto-dns yes` — don't take DNS from the router (which cuts Roblox);
> - `ipv4.dns "9.9.9.9 149.112.112.112"` — use Quad9 (primary + secondary);
> - `ipv6.ignore-auto-dns yes` — don't take IPv6 DNS from the router, so all DNS goes through Quad9.

**2. Reconnect the network to apply** (the network will blink for a couple of seconds — normal):

```bash
sudo nmcli con up "Wired connection 1"
```

**3. Verify it stuck:**

```bash
nmcli -g ipv4.dns,ipv4.ignore-auto-dns con show "Wired connection 1"
```

Should print two lines: `9.9.9.9,149.112.112.112` and `yes`.

---

## ✅ Step 4. Final check

```bash
# 1. Does DNS resolve Roblox CDN?
resolvectl query tr.rbxcdn.com        # should show IP addresses

# 2. Which DNS is active now?
resolvectl status | grep -A2 "Current DNS Server"   # should be 9.9.9.9
```

Then **fully close Roblox and reopen it** — avatars, thumbnails and textures should load.

---

## ↩️ How to revert

If you want to put DNS back the way it was (to the router/ISP):

```bash
sudo nmcli con mod "Wired connection 1" \
  ipv4.ignore-auto-dns no \
  ipv4.dns "" \
  ipv6.ignore-auto-dns no
sudo nmcli con up "Wired connection 1"
```

> The temporary fix from Step 2 reverts on its own — just reboot or reconnect the network.

---

## ❓ FAQ

**Why Quad9 (`9.9.9.9`) specifically?**
It's a free, reliable DNS resolver run by the non-profit Quad9 Infrastructure Foundation
(Switzerland). Unlike your router (and sometimes even Google/Cloudflare) on your ISP, it
correctly returns full IP addresses for Roblox's CDN. It also blocks malicious domains.
Alternatives that might work: `1.0.0.1` (Cloudflare secondary), but not every one of them
fixes rbxcdn — Quad9 is verified to work reliably for Roblox.

**What if I'm not using NetworkManager?**
Most desktop distributions use NetworkManager. If you're on a server build or a different
network manager:
- Pure **systemd-resolved**: edit `/etc/systemd/resolved.conf` (line `DNS=9.9.9.9 149.112.112.112`),
  then `sudo systemctl restart systemd-resolved`.
- **connman / other**: find the DNS setting for your connection and enter `9.9.9.9`.
The idea is the same: point your DNS server to `9.9.9.9` instead of the router's.

**Will this slow down my internet?**
No. Quad9 is a public anycast resolver with servers around the world, latency is minimal.
Many people use it as their primary DNS for speed and security.

**Is this safe?**
Yes. Quad9 is a reputable resolver (non-profit organization, encrypts DNS via DoT/DoH,
supports DNSSEC). You're just changing who you ask "what's the IP of this site" from —
from your ISP's router to Quad9.

**After the fix, avatars still don't load.**
1. Make sure you fully restarted Roblox (close the process completely).
2. Check `resolvectl query tr.rbxcdn.com` — there should be IPs.
3. Flush the cache: `sudo resolvectl flush-caches`.
4. Remaining errors like `Asset (Image) ... load failed: Invalid image or texture` with
   `id=-1` or an empty `id=` are **harmless**: that's Roblox requesting avatars for
   non-existent/placeholder accounts. They're unrelated to the network and don't affect gameplay.

**Does this help other games / other blocked sites?**
This fix repairs DNS resolution. If a site/service won't open because DNS can't find its
address — Quad9 will likely help. But if your ISP blocks the traffic itself (DPI), you need
a tool like zapret — that's a different story.

**My Roblox doesn't launch at all (not just avatars).**
Then it's not DNS. Check Sober's logs: `~/.var/app/org.vinegarhq.Sober/data/sober/sober_logs/`
and look for errors there. This guide is specifically about "launches but grey avatars".

---

## 🔬 How it works (for the curious)

When Roblox wants to show an avatar, it contacts the domain `tr.rbxcdn.com`. This domain isn't
a final destination — it's a **CNAME alias**: it points to another domain, `trns1.rbxcdn.com`,
and only that one has real IP addresses (CDN servers like Akamai/CloudFront).

To download an image, the client must walk the whole chain:
`tr.rbxcdn.com` → (CNAME) → `trns1.rbxcdn.com` → (A record) → IP address → download.

The problem: the DNS server you get by default (your ISP's router) **breaks this chain** —
it returns the CNAME to the client but doesn't resolve down to the final IP addresses (it
answers empty / NODATA). Sometimes the same happens on public resolvers — it looks like the
queries are filtered on the ISP side. As a result, the client "doesn't know" which IP to go
to, and the image doesn't load.

Quad9 **resolves this chain all the way down** and returns full IP addresses. That's why
after switching DNS, the avatars appear.

You can check the chain manually:

```bash
resolvectl query tr.rbxcdn.com       # what the current DNS returns
resolvectl query trns1.rbxcdn.com    # the final domain in the chain
```

---

## 📜 Ready-made scripts

The [`scripts/`](scripts/) folder contains scripts that repeat the steps above (in case you
don't want to type commands manually). **Read carefully what they do before running.**

| Script | What it does | Risk |
|---|---|---|
| [`scripts/check-dns.sh`](scripts/check-dns.sh) | Checks whether Roblox CDN resolves and shows current DNS | ✅ read-only |
| [`scripts/fix-dns.sh`](scripts/fix-dns.sh) | Switches DNS to Quad9 (asks for confirmation) | ⚠️ changes network settings |
| [`scripts/revert-dns.sh`](scripts/revert-dns.sh) | Puts DNS back to the router (asks for confirmation) | ⚠️ changes network settings |

Run (from the repo root):

```bash
bash scripts/check-dns.sh    # safe diagnostics
bash scripts/fix-dns.sh      # apply the fix
bash scripts/revert-dns.sh   # revert
```

---

## 📄 License

[MIT](LICENSE) — use, modify, share as you like.