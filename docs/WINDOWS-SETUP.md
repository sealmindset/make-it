# Windows Setup Guide for Claude Code + /make-it

This guide gets Claude Code and /make-it skills running on your Windows computer. No technical experience required.

---

## Automated Setup (Recommended)

The install script handles everything: Node.js, Git, Azure CLI, a container runtime, Claude Code, and all configuration.

**If you already have Docker Desktop, you are done with containers** -- the script detects it, installs nothing over it, and does not ask you to restart. Rancher Desktop is only installed when *neither* runtime is present; either one satisfies /make-it. If Rancher Desktop does get installed, the script needs one restart, saves progress, and picks up where it left off.

### First Run

1. Click the **Start** button, type **PowerShell**, and click **Windows PowerShell**
2. Copy and paste these two commands, pressing Enter after each:

```powershell
Set-ExecutionPolicy -Scope Process Bypass
irm https://raw.githubusercontent.com/sealmindset/make-it/main/install.ps1 | iex
```

3. Follow the on-screen prompts
4. If you configured an enterprise gateway (see Step 4 below), a browser opens for Azure sign-in -- **use your corporate/work account** (the same one you use for email and Teams). A default install never asks.

### If the Script Says "Restart Required"

Rancher Desktop needs a restart to finish installing. Here is what to do:

1. Restart your computer
2. After restarting, open **Rancher Desktop** from the Start menu and wait for it to finish starting (you'll see a green icon near the clock)
3. Open **PowerShell** again
4. Run the same two commands:

```powershell
Set-ExecutionPolicy -Scope Process Bypass
irm https://raw.githubusercontent.com/sealmindset/make-it/main/install.ps1 | iex
```

The script picks up where it left off -- it does not reinstall things that are already done.

### When It Finishes

The script shows a verification checklist and your daily workflow instructions. You are ready to go.

---

## Your Daily Workflow

Every time you want to use Claude Code, open PowerShell and run:

```powershell
Set-ExecutionPolicy -Scope Process Bypass
cd ~\Documents\GitHub
claude
```

On an enterprise gateway, add `az login` before `cd` -- Azure tokens expire after
roughly an hour or two, so this is a daily step for those installs only.

Inside Claude Code:

```
/make-it          Build a new app from scratch
/try-it           Test your app in the browser
/resume-it        Continue working on your app
/retrofit-it      Upgrade an existing app
/make-it update   Update to the latest version of the skills (also installs or updates /issue-it)
```

> **Note:** Azure login tokens expire after about 1-2 hours. If Claude Code suddenly stops responding or shows errors, close it, run `az login` again in PowerShell, and restart `claude`.

---

## Manual Setup (If You Prefer Step-by-Step)

If you prefer to install each piece yourself instead of using the automated script, follow these 6 steps. They match what the script does automatically.

### Before You Start

- You will need **administrator access** on your computer *only if* a container runtime has to be installed (Rancher Desktop and WSL). Already have Docker Desktop? Not needed.
- The entire setup takes about 20-30 minutes
- **You must restart your computer once** -- but only if Rancher Desktop gets installed in Step 1. With Docker Desktop already present, no restart happens.
- Every time you open a new PowerShell window, **run this command first**:

```powershell
Set-ExecutionPolicy -Scope Process Bypass
```

> **Why?** Windows blocks scripts by default. This temporarily allows them for just this window.

### How to Open PowerShell

1. Click the **Start** button (or press the Windows key)
2. Type **PowerShell**
3. Click **Windows PowerShell**

> **When a step says "Open PowerShell as Administrator":** Right-click **Windows PowerShell** and choose **Run as administrator**, then click **Yes** when prompted.

### Step 1 of 6: Install Required Software

Install all software first, then restart once for Rancher Desktop. **Skip the Rancher Desktop command and the restart entirely if you already have Docker Desktop** -- either runtime works, and installing both gains you nothing.

```powershell
Set-ExecutionPolicy -Scope Process Bypass

# Node.js (runtime for Claude Code)
winget install OpenJS.NodeJS.LTS

# Git for Windows (version control + git-bash shell)
winget install Git.Git

# Azure CLI (connects to your organization's AI service)
winget install Microsoft.AzureCLI

# Container runtime -- SKIP THIS if Docker Desktop is already installed.
# Rancher Desktop (runs your apps in containers -- no paid license required)
winget install suse.RancherDesktop

# GitHub CLI (optional -- push code and create pull requests)
winget install GitHub.cli
```

> **If `winget` is not available** (older Windows 10): Install each tool manually from its website -- Node.js from https://nodejs.org, Git from https://git-scm.com, Azure CLI from https://aka.ms/installazurecliwindows, Rancher Desktop from https://rancherdesktop.io/

**Restart your computer** (required for Rancher Desktop -- skip if you already had Docker Desktop and did not install Rancher).

After restarting:

1. Open **Rancher Desktop** from the Start menu
2. Wait for it to finish starting (you'll see a green icon near the clock)
3. On the first launch, Rancher Desktop will ask you to configure settings:
   - **Container Engine:** Choose **dockerd (moby)** -- this makes it work the same way as Docker
   - **Kubernetes:** Turn this **off** (you don't need it)
   - Click **Accept** or **OK** to save

> **If you see errors about WSL 2:** Open **PowerShell as Administrator** and run `wsl --install`, then restart your computer again.

Open a new PowerShell window and verify everything installed:

```powershell
Set-ExecutionPolicy -Scope Process Bypass
node --version
git --version
az --version
docker --version
docker compose version
```

You should see version numbers for each command.

### Step 2 of 6: Configure Git-Bash Path

Claude Code needs to know where git-bash is on your computer. Find it by running:

```powershell
Get-Command git | Select-Object -ExpandProperty Source
```

You will see a path like:

```
C:\Users\YourName\AppData\Local\Programs\Git\cmd\git.exe
```

Take that path and replace `\cmd\git.exe` at the end with `\bin\bash.exe`:

```
C:\Users\YourName\AppData\Local\Programs\Git\bin\bash.exe
```

Now tell Claude Code where it is. Replace the path below with **your actual bash.exe path**:

```powershell
[System.Environment]::SetEnvironmentVariable("CLAUDE_CODE_GIT_BASH_PATH", "C:\Users\YourName\AppData\Local\Programs\Git\bin\bash.exe", "User")
```

**Close PowerShell and open a new one** for this to take effect.

### Step 3 of 6: Install Claude Code

```powershell
Set-ExecutionPolicy -Scope Process Bypass
npm install -g @anthropic-ai/claude-code
```

Verify:

```powershell
claude --version
```

### Step 4 of 6: Configure an Enterprise Gateway (optional)

**Skip this step unless your organization runs Claude Code behind its own Azure
AI Foundry gateway.** A normal install talks to Anthropic directly and needs
neither of the files below. The installer skips this step too unless you set
`MAKEIT_FOUNDRY_BASE_URL` before running it:

```powershell
$env:MAKEIT_FOUNDRY_BASE_URL = "https://your-gateway.example.com/anthropic"
Set-ExecutionPolicy -Scope Process Bypass
irm https://raw.githubusercontent.com/sealmindset/make-it/main/install.ps1 | iex
```

Your gateway operator gives you that URL and, if the deployment names differ
from the defaults, the values for `MAKEIT_OPUS_MODEL`, `MAKEIT_SONNET_MODEL`
and `MAKEIT_HAIKU_MODEL`.

The rest of this step is the manual equivalent. First, find your Windows username:

```powershell
$env:USERNAME
```

Replace `YourName` in the steps below with the value this prints.

#### Create the token helper script

Create `C:\Users\YourName\.claude\get-claude-token.ps1` with this content:

```powershell
$ErrorActionPreference = "Stop"
try {
    $token = (az account get-access-token --resource "https://cognitiveservices.azure.com" --query accessToken -o tsv) 2>$null
    if (-not $token) { throw "empty token" }
    [Console]::Out.Write($token.Trim())
} catch {
    [Console]::Error.WriteLine("ERROR: Run 'az login' before starting Claude Code.")
    exit 1
}
```

> **Tip:** If Notepad adds `.txt` to the filename, rename it to remove the `.txt`. In File Explorer, check "File name extensions" under the **View** tab.

#### Create the settings file

If you already have a `settings.json`, **add these keys to it** -- do not replace
the file, or you lose whatever else is in it. (The installer merges for this
reason.) Replace `YourName` with your actual username, the gateway URL with your
organization's, and the model values with your gateway's deployment names:

```json
{
  "apiKeyHelper": "powershell -NoProfile -ExecutionPolicy Bypass -File C:\\Users\\YourName\\.claude\\get-claude-token.ps1",
  "env": {
    "CLAUDE_CODE_USE_FOUNDRY": "1",
    "ANTHROPIC_FOUNDRY_BASE_URL": "https://your-gateway.example.com/anthropic",
    "ANTHROPIC_DEFAULT_OPUS_MODEL": "claude-opus-5",
    "ANTHROPIC_DEFAULT_SONNET_MODEL": "claude-sonnet-5",
    "ANTHROPIC_DEFAULT_HAIKU_MODEL": "claude-haiku-4-5"
  }
}
```

**Double-check:** The `apiKeyHelper` line must have your real username with double backslashes (`\\`).

#### Log in to Azure

```powershell
az login
```

A browser window will open. **Sign in with your corporate/work account** (the same one you use for email and Teams). Then verify the token works:

```powershell
az account get-access-token --resource "https://cognitiveservices.azure.com" --query accessToken -o tsv
```

You should see a long string of letters and numbers (the token).

### Step 5 of 6: Install /make-it Skills

```powershell
Set-ExecutionPolicy -Scope Process Bypass
irm https://raw.githubusercontent.com/sealmindset/make-it/main/install.ps1 | iex
```

You should see a list of installed skills when it finishes.

### Step 6 of 6: Verify Everything Works

**Close PowerShell and open a new one:**

```powershell
Set-ExecutionPolicy -Scope Process Bypass
az login
cd ~\Documents\GitHub
claude
```

Inside Claude Code, type `/make-it` -- you should see the skill activate.

Verify these are all working:

| Component | How to Check |
|-----------|-------------|
| Node.js | `node --version` shows a version number |
| Git | `git --version` shows a version number |
| Azure CLI | `az account show` shows your subscription |
| Docker | `docker --version` shows a version number |
| Claude Code | `claude --version` shows a version number |
| Git-bash path | Claude Code starts without "CLAUDE_CODE_GIT_BASH_PATH" error |
| Token script | `powershell -NoProfile -ExecutionPolicy Bypass -File "$env:USERPROFILE\.claude\get-claude-token.ps1"` prints a token |
| Settings file | `Get-Content "$env:USERPROFILE\.claude\settings.json"` shows your username (not `YourName`) |
| Skills | `/make-it` activates inside Claude Code |

---

## Troubleshooting

### winget fails with "Data required by the source is missing" or "Failed when searching source"

A network security tool (like Zscaler, Netskope, or GlobalProtect) is interfering with winget's ability to download package information.

**Fix:**

1. **Pause your security tool** -- look for its icon near the clock in the bottom-right corner of your screen. Right-click it and choose **Disable** or **Pause**, then pick the longest time option.
2. Reset the winget package index:

```powershell
winget source reset --force
winget source update
```

3. Try the install command again
4. **Re-enable your security tool** when you're done installing

> **Can't pause it yourself?** You may need to ask your IT department to temporarily disable it, or request an exception for winget downloads.

### "Running scripts is disabled on this system"

Run this first in every new PowerShell window:

```powershell
Set-ExecutionPolicy -Scope Process Bypass
```

### "claude is not recognized"

Node.js is not installed or not in your PATH.

1. Close and reopen PowerShell
2. Run `Set-ExecutionPolicy -Scope Process Bypass`
3. Try `node --version` -- if this also fails, reinstall Node.js (Step 1)

### "Claude Code was unable to find CLAUDE_CODE_GIT_BASH_PATH"

The path does not match where bash.exe actually is. Find the real path:

```powershell
Get-ChildItem -Path "C:\Program Files", "C:\Program Files (x86)", "$env:LOCALAPPDATA\Programs" -Recurse -Filter "bash.exe" -ErrorAction SilentlyContinue | Select-Object FullName
```

Look for a result containing `\Git\bin\bash.exe` (ignore `\WinSxS\` results -- those are something else). Then set it:

```powershell
[System.Environment]::SetEnvironmentVariable("CLAUDE_CODE_GIT_BASH_PATH", "paste-your-actual-path-here", "User")
```

Close and reopen PowerShell.

### "401 Azure AD JWT not present"

Claude Code could not get a valid security token. Work through these checks:

**Check 1: Are you logged in to Azure?**

```powershell
Set-ExecutionPolicy -Scope Process Bypass
az login
az account get-access-token --resource "https://cognitiveservices.azure.com" --query accessToken -o tsv
```

The second command should print a long string. If it shows an error, your account may not have Cognitive Services access -- contact your Azure administrator.

**Check 2: Does settings.json have your real username?**

```powershell
$env:USERNAME
Get-Content "$env:USERPROFILE\.claude\settings.json"
```

The `apiKeyHelper` path must contain your real username, not the `YourName` placeholder.

**Check 3: Does the token script exist?**

```powershell
Test-Path "$env:USERPROFILE\.claude\get-claude-token.ps1"
```

If `False`, go back to Step 4 and create it.

**Check 4: Does the token script work on its own?**

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "$env:USERPROFILE\.claude\get-claude-token.ps1"
```

Should print ONLY a long token string -- no warnings or extra text.

**Check 5: Restart Claude Code**

Close Claude Code, run `az login`, then start `claude` again.

### Container runtime errors

Make sure Rancher Desktop is running (green icon near the clock). If it shows WSL errors:

1. Open **PowerShell as Administrator**
2. Run `wsl --install`
3. Restart your computer

### "docker" command not found after installing Rancher Desktop

Rancher Desktop provides the `docker` command, but it might not be in your PATH yet.

1. Close and reopen PowerShell
2. Try `docker --version` again
3. If still not found, open Rancher Desktop and check that the container engine is set to **dockerd (moby)** (not containerd)
4. If the issue persists, restart your computer

### Already have Docker Desktop installed?

If you already have Docker Desktop installed, the setup script will detect it and skip the container runtime step. Both Docker Desktop and Rancher Desktop provide the same `docker` command, so either one works. **You do not need to uninstall Docker Desktop** -- but be aware that Docker Desktop requires a paid license for enterprises, while Rancher Desktop is free.
