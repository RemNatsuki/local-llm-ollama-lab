# Local LLM Lab: Qwen3 (Abliterated) on Windows with Ollama

Running an uncensored ("abliterated") build of Alibaba's open-weight **Qwen3** language model entirely on my own hardware. Nothing leaves the machine: no cloud API, no account, no telemetry from the model itself.

> **Why this project:** practice installing and managing a local service, GPU drivers, environment variables, a local REST API, and container-based front ends, and lock all of it down to localhost.

## Results at a Glance

| Check | Result |
|---|---|
| Model | Qwen3 14B (abliterated), Q4 quantized, 9.0 GB download |
| GPU offload | **100% GPU** (9.4 GB loaded on a 12 GB RTX 4070 Ti) |
| Speed | **46.55 tokens/s** generation |
| Model storage | `J:\AIMODEL\models` (off the C: drive) |
| Network exposure | API bound to **127.0.0.1 only** |

## Skills Demonstrated
- Installing and configuring a Windows background service from PowerShell
- User environment variables (`setx`, `[Environment]::GetEnvironmentVariable`)
- GPU resource sizing (VRAM vs. system RAM) and verification with `ollama ps` / `nvidia-smi`
- Local REST API testing with `Invoke-RestMethod`
- Port and binding verification with `netstat`
- Troubleshooting a failed install step and documenting the fix

---

## Table of Contents
1. [Lab Hardware](#1-lab-hardware)
2. [What "Abliterated" Means](#2-what-abliterated-means)
3. [Choosing a Model Size](#3-choosing-a-model-size)
4. [Install](#4-install)
5. [Download and Run the Model](#5-download-and-run-the-model)
6. [Verify GPU Offload](#6-verify-gpu-offload)
7. [Use the Local API](#7-use-the-local-api)
8. [Optional: Browser UI with Open WebUI](#8-optional-browser-ui-with-open-webui)
9. [Security Hardening](#9-security-hardening)
10. [Troubleshooting](#10-troubleshooting)
11. [Management and Uninstall](#11-management-and-uninstall)
12. [Lessons Learned](#12-lessons-learned)

---

## 1. Lab Hardware

| Component | Spec |
|---|---|
| GPU | NVIDIA GeForce RTX 4070 Ti (12 GB VRAM) |
| System RAM | 32 GB |
| OS | Windows 11 (64-bit) |
| Runtime | Ollama |
| Model | `huihui_ai/qwen3-abliterated:14b` (~9 GB, Q4 quantized) |
| Model storage | `J:\AIMODEL\models` (kept off the C: drive) |

### Where things live
| Item | Location | Size |
|---|---|---|
| Ollama program | `C:\Users\<you>\AppData\Local\Programs\Ollama` | ~1–2 GB |
| Model weights | `J:\AIMODEL\models` (set by `OLLAMA_MODELS`) | ~9 GB |
| Config and logs | `C:\Users\<you>\.ollama`, `%LOCALAPPDATA%\Ollama` | a few MB |

The large files (the models) live on J:. The program stayed in its default per-user folder (see Step 4.4).

> If your card is the **4070 Ti SUPER**, it has 16 GB VRAM, so a slightly bigger model fits. Check with `nvidia-smi` (Step 4.1).

---

## 2. What "Abliterated" Means

Stock instruct models are trained to refuse certain requests. **Abliteration** finds the internal direction in the model's activations that drives those refusals and removes it from the weights. The result answers more directly but:

- It is **not smarter.** Accuracy can drop slightly compared with the original.
- It has **no safety filter**, so outputs can be wrong, offensive, or confidently made up. Treat answers as unverified.
- The base model is Apache-2.0 licensed. The abliterated builds are community uploads (here, by `huihui-ai`), not official Qwen releases.

---

## 3. Choosing a Model Size

Rule of thumb: the model file plus 1–3 GB for context should fit in **VRAM**. Anything that spills into system RAM runs on the CPU and slows down a lot.

| Ollama tag | Download | Fits in 12 GB VRAM? | Notes |
|---|---|---|---|
| `huihui_ai/qwen3-abliterated:8b` | 5.0 GB | ✅ Easily | Fastest; good for quick Q&A |
| **`huihui_ai/qwen3-abliterated:14b`** | **9.0 GB** | ✅ **Yes** | **Chosen: best quality that stays fully on the GPU** |
| `huihui_ai/qwen3-abliterated:30b` | 19 GB | ⚠️ Partly | MoE model; splits across GPU and RAM, usable but slower |
| `huihui_ai/qwen3-abliterated:32b` | 20 GB | ❌ No | Mostly CPU, slow |

**Newer generations:** abliterated builds of Qwen3.5 / Qwen3.6 also exist (`huihui_ai/qwen3.5-abliterated`, `huihui_ai/qwen3.6-abliterated`). Their headline 27B size is ~16 GB+ at Q4, which is too big for 12 GB VRAM. Check each repo's **Tags** tab on ollama.com for smaller sizes before switching. These need a recent Ollama (0.17.5 or later).

---

## 4. Install

### 4.1 Update the NVIDIA driver and confirm the GPU
1. Update through **NVIDIA App** (or GeForce Experience) to the latest Game Ready or Studio driver.
2. Confirm in PowerShell:
   ```powershell
   nvidia-smi
   ```
   Expected: the GPU name, driver version, and total memory (`12282MiB` ≈ 12 GB).

### 4.2 Create the model folder
```powershell
New-Item -ItemType Directory -Path "J:\AIMODEL\models" -Force
```

### 4.3 Point model storage at J: (do this before downloading any model)
By default Ollama saves models to `C:\Users\<you>\.ollama\models`. Set a user environment variable so they go to J: instead:
```powershell
setx OLLAMA_MODELS "J:\AIMODEL\models"
```
`setx` only applies to **new** windows. Close PowerShell and open a new one.

### 4.4 Install Ollama
I used Ollama's official PowerShell install script:
```powershell
irm https://ollama.com/install.ps1 | iex
```
```
>>> Downloading Ollama for Windows...
>>> Installing Ollama...
>>> Install complete. Run 'ollama' from the command line.
```
![Install script output](screenshots/02-install-script.png)

The script downloads the installer to a temp folder and installs to the default per-user location. No `OllamaSetup.exe` is left in Downloads.

When setup finishes, **quit Ollama from the tray icon (right-click → Quit) and start it again** so the running service picks up `OLLAMA_MODELS`.

> **Alternative: install the program on J: too.** Download `OllamaSetup.exe` from **ollama.com/download** in a browser, then run `.\OllamaSetup.exe /DIR="J:\AIMODEL\Ollama"` from the Downloads folder. I skipped this because the program is small. The models are what need the space.

### 4.5 Verify the install locations
Open a new PowerShell window:
```powershell
(Get-Command ollama).Source
[Environment]::GetEnvironmentVariable("OLLAMA_MODELS","User")
```
Result:
```
C:\Users\astud\AppData\Local\Programs\Ollama\ollama.exe
J:\AIMODEL\models
```
Ollama runs as a background app (llama icon in the system tray) and listens on `http://127.0.0.1:11434`.

> Note: a small config/log folder (`C:\Users\<you>\.ollama` and `%LOCALAPPDATA%\Ollama`) is still created on C:. These hold settings, keys and logs, only a few MB.

---

## 5. Download and Run the Model

```powershell
# Download (~9 GB, saved under J:\AIMODEL\models)
ollama pull huihui_ai/qwen3-abliterated:14b

# Confirm it landed on J:
Get-ChildItem J:\AIMODEL\models

# Start an interactive chat
ollama run huihui_ai/qwen3-abliterated:14b
```

Useful commands inside the chat:

| Command | Effect |
|---|---|
| `/set nothink` | Turn off Qwen3's "thinking" pass for faster, shorter replies |
| `/set think` | Turn the reasoning pass back on (better for multi-step problems) |
| `/set system "You are a concise IT help desk assistant."` | Set a system prompt for this session |
| `/bye` | Exit |

First run:

![First test prompt with Qwen3's thinking pass](screenshots/04-first-test-prompt.png)

---

![Ollama path, OLLAMA_MODELS variable, model pull and J: drive folder](screenshots/03-model-pull-to-J-drive.png)

Result: the 9.0 GB download completed (`verifying sha256 digest ... success`), and `J:\AIMODEL\models` contains the `blobs` and `manifests` folders, confirming the model is stored on J:.

## 6. Verify GPU Offload

In a second PowerShell window while the model is loaded:
```powershell
ollama ps
```
Expected `PROCESSOR` column: **`100% GPU`**. Something like `40%/60% CPU/GPU` means the model is spilling into RAM. Use a smaller tag or shorter context.

Watch VRAM live:
```powershell
nvidia-smi -l 1
```

### Results
```
NAME                              SIZE      PROCESSOR    CONTEXT    RUNNER
huihui_ai/qwen3-abliterated:14b   9.4 GB    100% GPU     4096       llamacpp
```
The whole model (9.4 GB loaded, including a 4,096-token context window) fits in the 12 GB of VRAM. Nothing spills into system RAM.

**Speed test** (`ollama run huihui_ai/qwen3-abliterated:14b --verbose`, prompt: *"What is the capital of California?"*):

| Metric | Value |
|---|---|
| Generation speed (eval rate) | **46.55 tokens/s** |
| Prompt processing rate | 51.34 tokens/s |
| Tokens generated | 136 (including the reasoning pass) |
| Total response time | 3.25 s |

About 46 tokens/s is faster than most people read, so chat feels instant. The answer (Sacramento, capital since 1854) was correct.

![ollama ps showing 100% GPU and netstat bound to 127.0.0.1](screenshots/05-gpu-and-netstat-check.png)

![Verbose speed test showing 46.55 tokens/s](screenshots/06-verbose-speed-test.png)

---

## 7. Use the Local API

Ollama exposes a REST API, so scripts and other apps can use the model.

```powershell
$body = @{
  model  = "huihui_ai/qwen3-abliterated:14b"
  prompt = "Explain the difference between a switch and a router in two sentences."
  stream = $false
} | ConvertTo-Json

(Invoke-RestMethod -Uri "http://127.0.0.1:11434/api/generate" -Method Post -Body $body -ContentType "application/json").response
```

List installed models over the API:
```powershell
Invoke-RestMethod http://127.0.0.1:11434/api/tags
```

---

## 8. Optional: Browser UI with Open WebUI

For a ChatGPT-style interface with chat history. Requires **Docker Desktop** (WSL 2 backend).

```powershell
docker run -d `
  -p 127.0.0.1:3000:8080 `
  --add-host=host.docker.internal:host-gateway `
  -v open-webui:/app/backend/data `
  --name open-webui `
  --restart always `
  ghcr.io/open-webui/open-webui:main
```

Open **http://localhost:3000**, create the local admin account (stored only in the Docker volume), and pick the Qwen model from the dropdown.

> Note the `127.0.0.1:` prefix on the port mapping. Without it, Docker publishes the UI to every network interface on the machine.

> *Not set up yet in this lab. A possible next step.*

---

## 9. Security Hardening

An uncensored model with an open API is something you don't want reachable from your network.

| Check | How | Expected |
|---|---|---|
| Ollama only on loopback | `netstat -ano \| findstr 11434` | `127.0.0.1:11434 ... LISTENING` (**not** `0.0.0.0`) |
| `OLLAMA_HOST` not widened | `echo $env:OLLAMA_HOST` | Empty, or `127.0.0.1` |
| Open WebUI only on loopback | `netstat -ano \| findstr 3000` | `127.0.0.1:3000` |
| No inbound firewall rule | Windows Defender Firewall → Inbound Rules | No rule allowing port 11434 or 3000 |
| Model source trusted | Pulled only from known publishers' pages | Checked |

### Verified result
```
PS> netstat -ano | findstr 11434
  TCP    127.0.0.1:11434    0.0.0.0:0          LISTENING      22360
  TCP    127.0.0.1:11434    127.0.0.1:61443    ESTABLISHED    22360
  TCP    127.0.0.1:61443    127.0.0.1:11434    ESTABLISHED    16588
```
- The **local address** is `127.0.0.1:11434`, so the API is bound to loopback only. ✅ (The `0.0.0.0:0` in the *foreign* column is normal for any listening socket and means "no remote peer yet".)
- The two `ESTABLISHED` lines are the `ollama run` client (PID 16588) talking to the server (PID 22360), both on the same machine.

**Why it matters:** Ollama's API has **no authentication**. If `OLLAMA_HOST=0.0.0.0` were set, anyone on the LAN could use the GPU, download or delete models, or run prompts.

---

## 10. Troubleshooting

| Symptom | Likely cause | Fix |
|---|---|---|
| `ollama` not recognized | PATH not refreshed | Reopen PowerShell, or sign out and back in |
| Very slow replies, `ollama ps` shows CPU | Model too big for VRAM | Use the `8b` tag; close games or other GPU apps |
| Out-of-memory error on load | Other apps using VRAM | Check `nvidia-smi` for other processes |
| Long "thinking" before every answer | Qwen3 reasoning mode | `/set nothink` |
| Open WebUI shows no models | Container can't reach Ollama | Confirm Ollama is running; keep the `--add-host` flag |
| Model downloaded to C: anyway | Ollama was running before `OLLAMA_MODELS` was set | Quit Ollama from the tray, reopen it, then `ollama rm` and re-pull. Or move `C:\Users\<you>\.ollama\models\*` into `J:\AIMODEL\models` |
| `.\OllamaSetup.exe` "not recognized" | Installer not in the current folder (or the install script was used, which leaves no installer behind) | `Get-ChildItem $env:USERPROFILE\Downloads -Filter "Ollama*"` to check. If Ollama is already installed, skip this step |
| Models "disappear" | J: drive disconnected or letter changed | Reconnect the drive or keep the letter fixed in Disk Management |

---

## 11. Management and Uninstall

```powershell
ollama list                                    # installed models
ollama rm huihui_ai/qwen3-abliterated:14b      # delete a model
ollama pull huihui_ai/qwen3-abliterated:14b    # update to latest upload
```

Full removal:
1. **Settings → Apps → Installed apps → Ollama → Uninstall** (removes the program from `AppData\Local\Programs\Ollama`).
2. Remove the Open WebUI container, if used:
   ```powershell
   docker rm -f open-webui; docker volume rm open-webui
   ```
3. Delete the models and leftover config:
   ```powershell
   Remove-Item -Recurse "J:\AIMODEL\models"
   Remove-Item -Recurse "$env:USERPROFILE\.ollama"
   [Environment]::SetEnvironmentVariable("OLLAMA_MODELS", $null, "User")
   ```

---

## 12. Lessons Learned

![Installer not recognized error](screenshots/01-installer-not-found.png)

- **Set `OLLAMA_MODELS` before the first download.** `setx` only affects new processes, so Ollama has to be restarted after setting it, or the 9 GB download lands on C: anyway.
- **The install script and the installer behave differently.** `irm https://ollama.com/install.ps1 | iex` installs to the default folder and leaves no `OllamaSetup.exe` behind, which is why `.\OllamaSetup.exe /DIR=...` then failed with "not recognized". Moving only the models was enough to keep the large files off C:.
- **Size the model to VRAM, not system RAM.** The 14B model at Q4 uses 9.4 GB loaded and runs 100% on the 12 GB GPU at about 46 tokens/s. A larger model that spills into RAM would be much slower.
- **Read `netstat` carefully.** `0.0.0.0` in the *foreign* column of a LISTENING socket is normal. The local address is what shows exposure.
- **Qwen3 "thinks" by default.** The visible reasoning pass adds tokens and time. `/set nothink` gives faster replies for simple questions.
- **"Uncensored" doesn't mean "accurate."** Abliteration removes refusals, not mistakes. Answers still need checking.

---

## Repository Contents
```
local-llm-ollama-lab/
├── README.md
├── .gitignore
├── scripts/
│   ├── setup-ollama.ps1     # sets OLLAMA_MODELS, installs Ollama, pulls the model
│   └── verify-ollama.ps1    # checks path, model folder, GPU offload and port binding
└── screenshots/             # evidence from each step
```

### References
- Ollama: https://ollama.com
- Model page: https://ollama.com/huihui_ai/qwen3-abliterated
- Source weights: https://huggingface.co/huihui-ai/Qwen3-14B-abliterated
- Abliteration explained: https://huggingface.co/blog/mlabonne/abliteration
- Open WebUI: https://github.com/open-webui/open-webui
