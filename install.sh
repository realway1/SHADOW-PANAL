#!/usr/bin/env bash
# ============================================================
#  SHADOW PANAL - one-click installer
#  Ubuntu 24.04 x86_64 (root or sudo)
#
#  One-click command:
#    bash <(curl -fsSL https://raw.githubusercontent.com/realway1/SHADOW-PANAL/main/install.sh)
# ============================================================
set -e

REPO_URL="${REPO_URL:-https://github.com/realway1/SHADOW-PANAL.git}"
INSTALL_DIR="${INSTALL_DIR:-$HOME/SHADOW-PANEL}"
PANEL_PORT="${PANEL_PORT:-6767}"

echo "=============================================="
echo "  SHADOW PANAL installer"
echo "=============================================="

# --- sudo fallback -------------------------------------------------
SUDO=""
if [ "$(id -u)" -ne 0 ]; then
  if command -v sudo >/dev/null 2>&1; then
    SUDO="sudo"
  else
    echo "ERROR: run as root or install sudo first." >&2
    exit 1
  fi
fi

# --- 1. System packages ---------------------------------------------
echo "[1/8] Updating package list..."
$SUDO apt-get update -y

echo "[2/8] Installing base tools (curl, git, unzip, iproute2)..."
$SUDO apt-get install -y ca-certificates curl gnupg git unzip iproute2

# --- 2. Node.js 20 LTS ----------------------------------------------
if command -v node >/dev/null 2>&1 && node -v | grep -q '^v20\.'; then
  echo "[3/8] Node.js $(node -v) already installed, skipping."
else
  echo "[3/8] Installing Node.js 20 LTS (NodeSource)..."
  curl -fsSL https://deb.nodesource.com/setup_20.x | $SUDO -E bash -
  $SUDO apt-get install -y nodejs
fi
echo "      node $(node -v) / npm $(npm -v)"

# --- 3. PM2 ----------------------------------------------------------
echo "[4/8] Installing PM2..."
$SUDO npm install -g pm2
echo "      pm2 $(pm2 -v)"

# --- 4. Cloudflared (x86_64) -----------------------------------------
echo "[5/8] Installing cloudflared..."
ARCH="$(uname -m)"
if [ "$ARCH" != "x86_64" ]; then
  echo "ERROR: this installer expects x86_64, found $ARCH." >&2
  exit 1
fi
$SUDO curl -L https://github.com/cloudflare/cloudflared/releases/latest/download/cloudflared-linux-amd64 -o /usr/local/bin/cloudflared
$SUDO chmod +x /usr/local/bin/cloudflared
cloudflared --version || true

# --- 5. Panel source --------------------------------------------------
echo "[6/8] Getting SHADOW PANAL source into $INSTALL_DIR ..."
if [ -d "$INSTALL_DIR/.git" ]; then
  git -C "$INSTALL_DIR" pull --ff-only
elif [ -f "$INSTALL_DIR/package.json" ]; then
  echo "      Existing panel folder found, keeping it (no clone)."
else
  git clone "$REPO_URL" "$INSTALL_DIR"
fi
cd "$INSTALL_DIR"

# Logo ships as base64 text in the repo; restore the PNGs before build.
if [ -f public/shadow-logo.png.b64 ]; then
  base64 -d public/shadow-logo.png.b64 > public/shadow-logo.png
  cp public/shadow-logo.png public/shadow-panal.png
  cp public/shadow-logo.png public/favicon.png
fi

echo "      Installing panel packages (npm install)..."
npm install

if node -e "process.exit(require('./package.json').scripts.build ? 0 : 1)"; then
  echo "      Building panel (npm run build)..."
  npm run build
fi

# --- 6. Configuration (.env) ------------------------------------------
echo "[7/8] Configuring panel..."
if [ ! -f .env ]; then
  cp .env.example .env
fi
# Generate a real JWT secret if it is still the placeholder.
if grep -q '^JWT_SECRET=change-this' .env; then
  SECRET="$(head -c 48 /dev/urandom | od -An -tx1 | tr -d ' \n')"
  sed -i "s|^JWT_SECRET=.*|JWT_SECRET=$SECRET|" .env
  echo "      JWT_SECRET generated and saved in .env"
fi
sed -i "s|^PORT=.*|PORT=$PANEL_PORT|" .env
# Local runtime by default so bots actually run on hosts without Docker.
grep -q '^DEFAULT_RUNTIME=' .env || echo 'DEFAULT_RUNTIME=local' >> .env
grep -q '^ENABLE_DOCKER=' .env || echo 'ENABLE_DOCKER="false"' >> .env
mkdir -p .data
python3 -c "import json,os; p='.data/settings.json'; s=json.load(open(p)) if os.path.exists(p) else {}; s.setdefault('defaultRuntime','local'); json.dump(s,open(p,'w'),indent=2)" 2>/dev/null || true
chmod 600 .env

# Owner account: created interactively (username + password prompts).
# The password is hashed into .data/users.json, never stored in plain text.
if [ -t 0 ]; then
  echo "      Create the owner (admin) account now:"
  npm run createuser
else
  echo "      NOTE: no interactive terminal, owner not created yet."
  echo "      Run this after install:  cd $INSTALL_DIR && npm run createuser"
fi

# --- 7. Start with PM2 -------------------------------------------------
echo "[8/8] Starting SHADOW PANAL with PM2..."
pm2 delete shadow-panel >/dev/null 2>&1 || true
PORT="$PANEL_PORT" NODE_ENV=production pm2 start npm --name shadow-panel -- start
pm2 save

sleep 3
echo
echo "Checking http://localhost:$PANEL_PORT ..."
curl -sI "http://localhost:$PANEL_PORT" | head -n 1 || echo "Panel not answering yet - check: pm2 logs shadow-panel"
ss -tlnp 2>/dev/null | grep ":$PANEL_PORT" || true

echo
echo "=============================================="
echo "  SHADOW PANAL installed."
echo "  Local URL : http://localhost:$PANEL_PORT"
echo "  Logs      : pm2 logs shadow-panel"
echo "  Restart   : pm2 restart shadow-panel"
echo
echo "  Next step - Cloudflare tunnel (your domain):"
echo "    1. Cloudflare Zero Trust -> Networks -> Tunnels -> create tunnel"
echo "    2. Public hostname: panel.<your-domain> -> http://localhost:$PANEL_PORT"
echo "    3. Run the tunnel with YOUR token, pasted by you in this terminal:"
echo "         cloudflared service install <YOUR_TUNNEL_TOKEN>"
echo "       Never share that token in chat with anyone."
echo "=============================================="
