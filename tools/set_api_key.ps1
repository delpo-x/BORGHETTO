# Stores one AI service key as a Windows user environment variable, the only
# place Borghetto reads keys from (never config, saves, logs or res://).
# The key is typed hidden, never printed, never written to a file.
# Usage:  powershell -ExecutionPolicy Bypass -File tools\set_api_key.ps1
#         powershell -ExecutionPolicy Bypass -File tools\set_api_key.ps1 -Remove

param([switch]$Remove)

$names = @("GEMINI_API_KEY", "GROQ_API_KEY", "OPENROUTER_API_KEY", "MISTRAL_API_KEY", "NVIDIA_API_KEY")

Write-Host "Servizi disponibili:"
for ($i = 0; $i -lt $names.Count; $i++) {
    $set = [Environment]::GetEnvironmentVariable($names[$i], "User")
    $state = if ([string]::IsNullOrEmpty($set)) { "non impostata" } else { "impostata" }
    Write-Host ("  {0}. {1} ({2})" -f ($i + 1), $names[$i], $state)
}
Write-Host "ANTHROPIC_API_KEY non e' in elenco: se fosse impostata, Claude Code userebbe la chiave a pagamento invece dell'abbonamento."

$pick = (Read-Host "Numero o nome del servizio (es. 5 oppure NVIDIA)").Trim()
$n = 0
if (-not [int]::TryParse($pick, [ref]$n)) {
    # Also accept the service name: "nvidia", "NVIDIA_API_KEY"...
    for ($i = 0; $i -lt $names.Count; $i++) {
        if ($names[$i] -eq $pick.ToUpper() -or $names[$i] -eq ($pick.ToUpper() + "_API_KEY")) { $n = $i + 1 }
    }
}
if ($n -lt 1 -or $n -gt $names.Count) {
    Write-Host "Scelta non valida, nessuna modifica."
    exit 1
}
$name = $names[$n - 1]

if ($Remove) {
    [Environment]::SetEnvironmentVariable($name, $null, "User")
    Write-Host "$name rimossa."
    exit 0
}

$secure = Read-Host "Incolla la chiave per $name (non viene mostrata)" -AsSecureString
$ptr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($secure)
try {
    $plain = [Runtime.InteropServices.Marshal]::PtrToStringBSTR($ptr).Trim()
    if ([string]::IsNullOrEmpty($plain)) {
        Write-Host "Chiave vuota, nessuna modifica."
        exit 1
    }
    [Environment]::SetEnvironmentVariable($name, $plain, "User")
    Write-Host ("$name salvata ({0} caratteri). Chiudi e riapri Godot o il terminale perche' la veda." -f $plain.Length)
} finally {
    [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($ptr)
    $plain = $null
}
