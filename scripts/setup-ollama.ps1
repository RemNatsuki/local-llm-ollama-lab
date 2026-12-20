<#
.SYNOPSIS
  Sets the model folder, installs Ollama and downloads the Qwen3 14B abliterated model.

.NOTES
  Run in a normal (non-admin) PowerShell window:
    powershell -ExecutionPolicy Bypass -File .\scripts\setup-ollama.ps1
  Change $ModelDir or $Model below if needed.
#>

$ModelDir = "J:\AIMODEL\models"
$Model    = "huihui_ai/qwen3-abliterated:14b"

# 1. Model folder + environment variable (must happen before the first download)
New-Item -ItemType Directory -Path $ModelDir -Force | Out-Null
[Environment]::SetEnvironmentVariable("OLLAMA_MODELS", $ModelDir, "User")
$env:OLLAMA_MODELS = $ModelDir
Write-Host "OLLAMA_MODELS set to $ModelDir"

# 2. Install Ollama with the official script, if it is not already installed
if (-not (Get-Command ollama -ErrorAction SilentlyContinue)) {
    Write-Host "Installing Ollama..."
    Invoke-RestMethod https://ollama.com/install.ps1 | Invoke-Expression
    $env:Path = [Environment]::GetEnvironmentVariable("Path","User") + ";" +
                [Environment]::GetEnvironmentVariable("Path","Machine")
} else {
    Write-Host "Ollama already installed at $((Get-Command ollama).Source)"
}

# 3. Restart Ollama so the running service uses OLLAMA_MODELS
Get-Process -Name "ollama*" -ErrorAction SilentlyContinue | Stop-Process -Force
Start-Process "ollama" -ArgumentList "serve" -WindowStyle Hidden
Start-Sleep -Seconds 3

# 4. Download the model
ollama pull $Model

Write-Host "`nDone. Start chatting with:  ollama run $Model"
