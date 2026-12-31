# SHADOW PANAL

**SHADOW** panel — game/bot server management panel with file manager,
terminal, backups and user management. Same design, working and features
as the panel it was customised from, with SHADOW name and logo
(`public/shadow-logo.png`, login image `public/shadow-panal.png`,
favicon `public/favicon.png`).

## One-click install (Ubuntu 24.04 x86_64, root or sudo)

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/realway1/SHADOW-PANAL/main/install.sh)
```

> The installer clones into `~/SHADOW-PANEL` (override with `INSTALL_DIR`,
> repo with `REPO_URL`, port with `PANEL_PORT`).

The installer does everything in order:

1. `apt-get update` + base tools (curl, git, unzip, iproute2)
2. Node.js 20 LTS (NodeSource)
3. PM2 (global)
4. cloudflared (x86_64 binary to `/usr/local/bin`)
5. Clone/update this repo into `~/SHADOW-PANEL`, `npm install`, `npm run build`
6. Create `.env` from `.env.example`, generate a real `JWT_SECRET`,
   then prompt for the owner username/password (`npm run createuser`)
7. Start with PM2 as `shadow-panel`, `pm2 save`, check `http://localhost:6767`

## Requirements

- Linux server (Ubuntu/Debian), x86_64, root or sudo, terminal/SSH access
- 2 GB+ RAM, 20 GB+ disk (more for more bots/servers)
- Free port **6767**, outbound internet
- Docker is **not** required (`ENABLE_DOCKER="false"` by default)

## Configuration

Config lives in `.env` (created from `.env.example`, `chmod 600`):

| Variable | Meaning |
|---|---|
| `PORT` | Panel port (default `6767`) |
| `JWT_SECRET` | Login-token secret; installer generates a random one |
| `GEMINI_API_KEY` | Optional, server-side only |
| `ENABLE_DOCKER` / `DOCKER_SOCKET_PATH` | Optional Docker runtime |
| `SHADOW_OWNER_USER` / `SHADOW_OWNER_PASS` | Optional owner bootstrap on every start; leave unset and use `npm run createuser` |

Owner/admin account: `npm run createuser` prompts **Username:** and
**Password:** and stores only a bcrypt hash in `.data/users.json`.
Panel data (users, servers, settings) lives in `.data/` — back that up,
never commit it.

## Cloudflare tunnel (your domain)

1. Cloudflare Zero Trust → Networks → Tunnels → create a tunnel
2. Public hostname: `panel.<your-domain>` → `http://localhost:6767`
3. On the server, paste **your own** tunnel token yourself:

```bash
cloudflared service install <YOUR_TUNNEL_TOKEN>
```

Never share the tunnel token, admin password, or any token in chat.

## Useful commands

```bash
pm2 logs shadow-panel      # panel logs
pm2 restart shadow-panel   # restart panel
curl -I http://localhost:6767
```

## Credits

Original panel source: **JTG Panel** by **Jishnu (JishnuTheGamer)**
- Upstream: https://github.com/JishnuTheGamer/Jtg
- Base commit: `06d40ea`

Customised SHADOW PANAL build (name, logo, login, fixes) prepared for Shadow.
