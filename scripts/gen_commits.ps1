param(
    [int]$N = 40
)

$ErrorActionPreference = "Stop"

$Services = @(
    "adservice", "cartservice", "checkoutservice", "currencyservice",
    "emailservice", "frontend", "paymentservice", "productcatalogservice",
    "recommendationservice", "shippingservice"
)

$ErrorActionPreference = "Continue"
git checkout -B bench
if ($LASTEXITCODE -ne 0) { throw "Ошибка при переключении на ветку bench" }
$ErrorActionPreference = "Stop"

for ($i = 1; $i -le $N; $i++) {
    $r = Get-Random -Minimum 0 -Maximum 100
    if ($r -lt 10) {
        $kind = "shared"
        if (-not (Test-Path "protos")) {
            New-Item -ItemType Directory -Path "protos" -Force | Out-Null
        }
        Add-Content -Path "protos/demo.proto" -Value "// bench $i"
    }
    else {
        $r = Get-Random -Minimum 0 -Maximum 100
        if ($r -lt 60) { $k = 1 }
        elseif ($r -lt 85) { $k = 2 }
        elseif ($r -lt 95) { $k = 3 }
        else { $k = 5 }
        
        $kind = $k
        $selectedServices = $Services | Get-Random -Count $k
        $unixTime = [DateTimeOffset]::UtcNow.ToUnixTimeSeconds()

        foreach ($s in $selectedServices) {
            if (Test-Path "src/$s/Dockerfile") { 
                $d = "src/$s" 
            } elseif (Test-Path "src/$s/src") { 
                $d = "src/$s/src" 
            } else { 
                $d = "src/$s" 
            }
            
            if (-not (Test-Path $d)) {
                New-Item -ItemType Directory -Path $d -Force | Out-Null
            }
            Set-Content -Path "$d/.bench" -Value "$i $unixTime"
        }
    }

    $ErrorActionPreference = "Continue"
    git add -A
    git commit -qm "bench #$i kind=$kind"
    if ($LASTEXITCODE -ne 0) { throw "Ошибка git commit" }

    git push -q origin bench
    if ($LASTEXITCODE -ne 0) { throw "Ошибка git push" }
    $ErrorActionPreference = "Stop"

    Write-Host "[$i/$N] kind=$kind pushed, waiting..."
    Start-Sleep -Seconds 20

    while ($true) {
        $ErrorActionPreference = "Continue"
        $runs = gh run list --branch bench --status in_progress --status queued --json databaseId -q '.[].databaseId'
        $ErrorActionPreference = "Stop"
        if ([string]::IsNullOrWhiteSpace($runs)) { break }
        Start-Sleep -Seconds 15
    }
}
