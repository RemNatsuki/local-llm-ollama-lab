<#
.SYNOPSIS
  Checks the Ollama install: program path, model folder, GPU offload and port binding.

.NOTES
  Load the model first in another window (ollama run huihui_ai/qwen3-abliterated:14b), then run:
    powershell -ExecutionPolicy Bypass -File .\scripts\verify-ollama.ps1
#>

Write-Host "== Ollama program ==" -ForegroundColor Cyan
(Get-Command ollama -ErrorAction SilentlyContinue).Source
ollama --version

Write-Host "`n== Model folder (OLLAMA_MODELS) ==" -ForegroundColor Cyan
$dir = [Environment]::GetEnvironmentVariable("OLLAMA_MODELS","User")
if ($dir) {
    $dir
    $gb = (Get-ChildItem $dir -Recurse -File -ErrorAction SilentlyContinue |
           Measure-Object Length -Sum).Sum / 1GB
    "{0:N1} GB stored" -f $gb
} else {
    Write-Host "Not set - models are going to $env:USERPROFILE\.ollama\models" -ForegroundColor Yellow
}

Write-Host "`n== Installed models ==" -ForegroundColor Cyan
ollama list

Write-Host "`n== Loaded models / GPU offload (expect 100% GPU) ==" -ForegroundColor Cyan
ollama ps

Write-Host "`n== Port 11434 binding (expect 127.0.0.1 only) ==" -ForegroundColor Cyan
$listen = netstat -ano | Select-String "11434" | Select-String "LISTENING"
$listen
if ($listen -match "0\.0\.0\.0:11434") {
    Write-Host "WARNING: API is exposed on all interfaces. Check OLLAMA_HOST." -ForegroundColor Red
} elseif ($listen) {
    Write-Host "OK: API is bound to loopback only." -ForegroundColor Green
}

Write-Host "`n== GPU ==" -ForegroundColor Cyan
nvidia-smi --query-gpu=name,memory.used,memory.total --format=csv
