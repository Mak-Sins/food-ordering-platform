[CmdletBinding()]
param(
    [int]$Multiplier,

    [int]$DurationSeconds = 300,

    [string]$GeneratorUrl = "http://127.0.0.1:8091",

    [string]$PrometheusUrl = "http://127.0.0.1:9090",

    [string]$ComposeFile = "compose.yaml",

    [string]$LoadTestComposeFile = "compose.load-test.yaml",

    [int]$MaximumDurationSeconds = 3600,

    [switch]$TestMode
)

$script:SupportedMultipliers = @(1, 5, 10, 20, 30, 40, 50)

function Assert-SupportedMultiplier {
    param([Parameter(Mandatory = $true)][int]$Value)

    if ($script:SupportedMultipliers -notcontains $Value) {
        throw "Unsupported multiplier '$Value'. Supported values: $($script:SupportedMultipliers -join ', ')."
    }
}

function Assert-BoundedDuration {
    param(
        [Parameter(Mandatory = $true)][int]$Value,
        [Parameter(Mandatory = $true)][int]$Maximum
    )

    if ($Value -lt 1 -or $Value -gt $Maximum) {
        throw "Duration must be between 1 and $Maximum seconds."
    }
}

function Invoke-GeneratorRateRequest {
    param(
        [Parameter(Mandatory = $true)][string]$BaseUrl,
        [Parameter(Mandatory = $true)][int]$Value
    )

    $body = @{
        multiplier = $Value
    } | ConvertTo-Json -Compress

    $response = Invoke-RestMethod `
        -Method Put `
        -Uri "$($BaseUrl.TrimEnd('/'))/control/generation-rate" `
        -ContentType "application/json" `
        -Body $body `
        -TimeoutSec 10

    if ($null -eq $response -or $response.multiplier -ne $Value) {
        throw "Generator did not confirm multiplier $Value."
    }

    return $response
}

function Test-LoadTestDependencies {
    param(
        [Parameter(Mandatory = $true)][string]$BaseUrl,
        [Parameter(Mandatory = $true)][string]$PrometheusBaseUrl,
        [Parameter(Mandatory = $true)][string[]]$ComposeArgs
    )

    if ($null -eq (Get-Command docker -ErrorAction SilentlyContinue)) {
        throw "Docker is unavailable. Start Docker Desktop and retry."
    }

    & docker compose version *> $null
    if ($LASTEXITCODE -ne 0) {
        throw "Docker Compose is unavailable."
    }

    $runningServicesOutput = & docker compose @ComposeArgs --profile demo ps --status running --services
    if ($LASTEXITCODE -ne 0) {
        throw "Could not inspect the running Compose services."
    }
    $runningServices = @($runningServicesOutput | ForEach-Object { $_.Trim() } | Where-Object { $_ })

    $requiredServices = @(
        "prometheus",
        "rabbitmq",
        "router-service",
        "online-order-service",
        "in-store-order-service",
        "delivery-service",
        "courier-simulator",
        "order-generator"
    )
    $missingServices = @($requiredServices | Where-Object { $runningServices -notcontains $_ })
    if ($missingServices.Count -gt 0) {
        throw "Required Compose services are not running: $($missingServices -join ', '). Start the demo and load-test stack first."
    }

    try {
        Invoke-RestMethod -Uri "$($PrometheusBaseUrl.TrimEnd('/'))/-/ready" -Method Get -TimeoutSec 10 *> $null
    } catch {
        throw "Prometheus is unavailable at $($PrometheusBaseUrl.TrimEnd('/'))."
    }

    try {
        $metrics = Invoke-WebRequest -Uri "$($BaseUrl.TrimEnd('/'))/metrics" -Method Get -TimeoutSec 10
        if ($metrics.StatusCode -ne 200 -or -not $metrics.Content.Contains("order_generator_generation_multiplier")) {
            throw "Generator metrics endpoint did not contain generation multiplier data."
        }
    } catch {
        throw "Order Generator metrics are unavailable at $($BaseUrl.TrimEnd('/'))/metrics."
    }
}

function Invoke-BoundedLoadTest {
    param(
        [Parameter(Mandatory = $true)][int]$Value,
        [Parameter(Mandatory = $true)][int]$Duration,
        [Parameter(Mandatory = $true)][scriptblock]$SetRate,
        [Parameter(Mandatory = $true)][scriptblock]$WaitForRun,
        [Parameter(Mandatory = $true)][scriptblock]$ResetRate
    )

    $startedAt = [DateTimeOffset]::UtcNow
    $completedAt = $null
    $interrupted = $false
    $errorMessage = $null

    try {
        & $SetRate 1
        & $SetRate $Value
        & $WaitForRun $Duration
    } catch [System.OperationCanceledException] {
        $interrupted = $true
        $errorMessage = $_.Exception.Message
    } catch {
        $errorMessage = $_.Exception.Message
    } finally {
        try {
            & $ResetRate 1
        } catch {
            throw "Load test could not reset the generator to 1x: $($_.Exception.Message)"
        }
        $completedAt = [DateTimeOffset]::UtcNow
    }

    if ($null -ne $errorMessage) {
        if ($interrupted) {
            throw "Load test interrupted; generator reset to 1x. $errorMessage"
        }
        throw "Load test failed; generator reset to 1x. $errorMessage"
    }

    return [ordered]@{
        multiplier = $Value
        durationSeconds = $Duration
        startedAtUtc = $startedAt.ToString("o")
        endedAtUtc = $completedAt.ToString("o")
        resetMultiplier = 1
    }
}

function Start-BoundedWait {
    param(
        [Parameter(Mandatory = $true)][int]$Duration,
        [Parameter(Mandatory = $true)][DateTimeOffset]$StartedAt
    )

    $script:Cancelled = $false
    $cancelHandler = {
        param($sender, $eventArgs)
        $eventArgs.Cancel = $true
        $script:Cancelled = $true
    }
    [Console]::CancelKeyPress += $cancelHandler

    try {
        $deadline = $StartedAt.AddSeconds($Duration)
        while ([DateTimeOffset]::UtcNow -lt $deadline) {
            if ($script:Cancelled) {
                throw [System.OperationCanceledException]::new("Control+C received.")
            }
            $remaining = [Math]::Ceiling(($deadline - [DateTimeOffset]::UtcNow).TotalSeconds)
            Write-Host ("Running {0}x load test; {1} seconds remaining." -f $Multiplier, [Math]::Max(0, $remaining))
            Start-Sleep -Seconds 1
        }
    } finally {
        [Console]::CancelKeyPress -= $cancelHandler
    }
}

if (-not $TestMode) {
    Assert-SupportedMultiplier -Value $Multiplier
    Assert-BoundedDuration -Value $DurationSeconds -Maximum $MaximumDurationSeconds

    $composeArgs = @("-f", $ComposeFile)
    if (-not [string]::IsNullOrWhiteSpace($LoadTestComposeFile) -and (Test-Path $LoadTestComposeFile)) {
        $composeArgs += @("-f", $LoadTestComposeFile)
    }

    Test-LoadTestDependencies `
        -BaseUrl $GeneratorUrl `
        -PrometheusBaseUrl $PrometheusUrl `
        -ComposeArgs $composeArgs

    $setRate = {
        param([int]$Value)
        Invoke-GeneratorRateRequest -BaseUrl $GeneratorUrl -Value $Value
    }
    $waitForRun = {
        param([int]$Duration)
        Start-BoundedWait -Duration $Duration -StartedAt ([DateTimeOffset]::UtcNow)
    }
    $resetRate = {
        param([int]$Value)
        Invoke-GeneratorRateRequest -BaseUrl $GeneratorUrl -Value $Value
    }

    $result = Invoke-BoundedLoadTest `
        -Value $Multiplier `
        -Duration $DurationSeconds `
        -SetRate $setRate `
        -WaitForRun $waitForRun `
        -ResetRate $resetRate

    $result | ConvertTo-Json -Depth 4
}
