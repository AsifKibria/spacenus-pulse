# SSH via Cloudflare Tunnel Setup Guide

## Current Status

✅ Cloudflare Tunnel is running
✅ Domain `ssh.ana.farm` is configured in tunnel config
❓ Cloudflare Zero Trust needs to be set up

---

## Step-by-Step Setup

### Part 1: Enable SSH on Server (Run as root)

```bash
# 1. Install OpenSSH Server (if not installed)
sudo apt update
sudo apt install -y openssh-server

# 2. Enable and start SSH service
sudo systemctl enable ssh
sudo systemctl start ssh

# 3. Verify SSH is running
sudo systemctl status ssh

# 4. Test SSH locally
ssh localhost
# (Press Ctrl+C to exit after it asks for password)
```

---

### Part 2: Configure Cloudflare Zero Trust

#### 1. Go to Cloudflare Zero Trust Dashboard
Open: **https://one.dash.cloudflare.com/**

#### 2. Create a Team (if first time)
- Click **"Get started"** or **"Sign up"**
- Choose a team name: `ana-farm` (or any name)
- Select the **FREE** plan (supports up to 50 users)
- Click **"Proceed to dashboard"**

#### 3. Set up an Access Application for SSH

**a) Navigate to Applications:**
- In the left sidebar: **Access → Applications**
- Click **"Add an application"**

**b) Choose Application Type:**
- Select **"Self-hosted"**

**c) Configure Application:**
Fill in these details:

| Field | Value |
|-------|-------|
| **Application name** | `SSH Server` |
| **Session Duration** | `24 hours` |
| **Application domain** | |
| - Subdomain | `ssh` |
| - Domain | `ana.farm` |

Click **"Next"**

**d) Create Access Policy:**

| Field | Value |
|-------|-------|
| **Policy name** | `Allow Team Members` |
| **Action** | `Allow` |
| **Session duration** | `24 hours` |

**Include rule:**
- **Selector**: `Emails`
- **Value**: Add your email addresses (comma-separated)
  - Example: `asif@example.com, colleague@example.com`

Click **"Next"**, then **"Add application"**

#### 4. Enable SSH Short-lived Certificates (Optional but recommended)

**a) Go to:** **Access → Service Auth → SSH**

**b) Click:** **"Generate certificate"**

**c) Copy the public key** and add it to the server:

```bash
# On the server, run as root:
mkdir -p /etc/ssh/ca
cat > /etc/ssh/ca/cloudflare.pub <<'EOF'
[PASTE THE PUBLIC KEY HERE]
EOF

# Add to SSH config
echo "TrustedUserCAKeys /etc/ssh/ca/cloudflare.pub" | sudo tee -a /etc/ssh/sshd_config

# Restart SSH
sudo systemctl restart ssh
```

---

### Part 3: Test SSH Access

#### On Your Mac:

**1. Install cloudflared (if not done):**
```bash
brew install cloudflare/cloudflare/cloudflared
```

**2. Try to SSH:**
```bash
cloudflared access ssh --hostname ssh.ana.farm
```

This will:
- Open your browser for authentication
- Log you into Cloudflare
- Establish SSH connection

**3. Or use direct SSH command:**
```bash
ssh -o ProxyCommand='cloudflared access ssh --hostname %h' spacenus@ssh.ana.farm
```

**4. For easier access, add to `~/.ssh/config`:**
```bash
cat >> ~/.ssh/config <<'EOF'

Host ana-server
    HostName ssh.ana.farm
    User spacenus
    ProxyCommand cloudflared access ssh --hostname %h
EOF
```

Then simply: `ssh ana-server`

---

## Troubleshooting

### Error: "websocket: bad handshake"

**This means Cloudflare Access is not configured yet.**

Solutions:
1. ✅ Complete Part 2 (Cloudflare Zero Trust setup)
2. ✅ Make sure you added your email to the Access Policy
3. ✅ Wait 1-2 minutes after creating the policy

### Error: "Connection refused"

**SSH service not running on server.**

Fix:
```bash
sudo systemctl start ssh
sudo systemctl status ssh
```

### Error: "Permission denied"

**SSH authentication failed.**

Fix:
```bash
# Test if SSH works locally first
ssh spacenus@localhost

# Check SSH logs
sudo tail -f /var/log/auth.log
```

### Can't access Cloudflare Zero Trust Dashboard

Make sure you're logged into the same Cloudflare account that owns `ana.farm` domain.

---

## Alternative: Simpler SSH Setup

If Cloudflare SSH is too complex, here are alternatives:

### Option 1: Tailscale (Recommended - Much Simpler)

**On server:**
```bash
curl -fsSL https://tailscale.com/install.sh | sh
sudo tailscale up
```

**On Mac:**
```bash
brew install tailscale
sudo tailscale up
# Login with same account

# Then SSH normally
ssh spacenus@100.x.x.x  # Tailscale IP
```

✅ Works from anywhere
✅ Zero configuration
✅ Free
✅ Takes 2 minutes

### Option 2: SSH + Dashboard (Current Setup)

✅ Dashboard works from anywhere: `https://dashboard.ana.farm`
⚠️ SSH only from local network: `ssh spacenus@10.100.200.50`

Most GPU work can be done via Dashboard anyway!

---

## Quick Reference

### Cloudflare SSH Access Flow:

```
Your Mac → cloudflared → Cloudflare Access (Auth) → Cloudflare Tunnel → Server SSH
```

### Required Components:

| Component | Status |
|-----------|--------|
| SSH Server | ⚠️ Need to verify |
| Cloudflare Tunnel | ✅ Running |
| Cloudflare Access (Zero Trust) | ❌ Not configured yet |
| cloudflared on Mac | ✅ Installed |

---

## Next Steps

1. **Run on server as root:**
   ```bash
   sudo apt install -y openssh-server
   sudo systemctl enable ssh
   sudo systemctl start ssh
   ```

2. **Set up Cloudflare Zero Trust:**
   - Go to: https://one.dash.cloudflare.com/
   - Follow Part 2 instructions above

3. **Test connection:**
   ```bash
   cloudflared access ssh --hostname ssh.ana.farm
   ```

---

## Support Links

- **Cloudflare Zero Trust Docs:** https://developers.cloudflare.com/cloudflare-one/
- **SSH Setup Guide:** https://developers.cloudflare.com/cloudflare-one/connections/connect-networks/use-cases/ssh/
- **Troubleshooting:** https://developers.cloudflare.com/cloudflare-one/faq/

---

Created: October 7, 2025
Server: spacenus-pulse
Domain: ana.farm
