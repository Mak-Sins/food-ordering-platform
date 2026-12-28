[CmdletBinding()]
param(
    [int]$Multiplier,

    [int]$DurationSeconds = 300,

    [string]$GeneratorUrl = "http://127.0.0.1:8091",

    [string]$PrometheusUrl = "http://127.0.0.1:9090",

    [string]$ComposeFile = "compose.yaml",

    [string]$LoadTestComposeFile = "compose.load-test.yaml",

    [string]$DatabaseVariant = "indexed",

    [int]$MaximumDurationSeconds = 3600,

    [string]$SummaryDirectory = "load-test-results",

    [string]$OperatorNote = "",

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

function Assert-SupportedDatabaseVariant {
    param([Parameter(Mandatory = $true)][string]$Value)

    if ($Value -notin @("indexed", "no-index")) {
        throw "Unsupported database variant '$Value'. Supported values: indexed, no-index."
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

function Invoke-PrometheusQuery {
    param(
        [Parameter(Mandatory = $true)][string]$PrometheusBaseUrl,
        [Parameter(Mandatory = $true)][string]$Query,
        [DateTimeOffset]$Time
    )

    $uri = "$($PrometheusBaseUrl.TrimEnd('/'))/api/v1/query"
    $separator = "?"
    if ($Time) {
        $uri += "?query=$([uri]::EscapeDataString($Query))&time=$($Time.ToUnixTimeSeconds())"
    } else {
        $uri += "?query=$([uri]::EscapeDataString($Query))"
    }

    try {
        $response = Invoke-RestMethod -Uri $uri -Method Get -TimeoutSec 15
    } catch {
        return [ordered]@{
            status = "missing"
            reason = "Prometheus query failed: $($_.Exception.Message)"
            series = @()
        }
    }

    if ($null -eq $response -or $response.status -ne "success") {
        return [ordered]@{
            status = "missing"
            reason = "Prometheus returned no successful result."
            series = @()
        }
    }

    return [ordered]@{
        status = "ok"
        reason = $null
        series = @($response.data.result)
    }
}

function Get-PrometheusSumValue {
    param(
        [Parameter(Mandatory = $true)][string]$PrometheusBaseUrl,
        [Parameter(Mandatory = $true)][string]$Query,
        [Parameter(Mandatory = $true)][DateTimeOffset]$Time
    )

    $result = Invoke-PrometheusQuery -PrometheusBaseUrl $PrometheusBaseUrl -Query $Query -Time $Time
    if ($result.status -ne "ok" -or $result.series.Count -eq 0) {
        return $null
    }

    $sum = 0.0
    $found = $false
    foreach ($series in $result.series) {
        if ($null -ne $series.value -and $series.value.Count -ge 2) {
            $value = 0.0
            if ([double]::TryParse([string]$series.value[1], [ref]$value)) {
                $sum += $value
                $found = $true
            }
        }
    }

    if (-not $found) {
        return $null
    }
    return $sum
}

function Get-PrometheusCounterDelta {
    param(
        [Parameter(Mandatory = $true)][string]$PrometheusBaseUrl,
        [Parameter(Mandatory = $true)][string]$Query,
        [Parameter(Mandatory = $true)][DateTimeOffset]$StartTime,
        [Parameter(Mandatory = $true)][DateTimeOffset]$EndTime
    )

    $start = Get-PrometheusSumValue -PrometheusBaseUrl $PrometheusBaseUrl -Query $Query -Time $StartTime
    $end = Get-PrometheusSumValue -PrometheusBaseUrl $PrometheusBaseUrl -Query $Query -Time $EndTime
    if ($null -eq $start -or $null -eq $end) {
        return $null
    }
    $delta = $end - $start
    if ($delta -lt 0) {
        return $null
    }
    return $delta
}

function Get-PrometheusRangeMaximum {
    param(
        [Parameter(Mandatory = $true)][string]$PrometheusBaseUrl,
        [Parameter(Mandatory = $true)][string]$Query,
        [Parameter(Mandatory = $true)][DateTimeOffset]$StartTime,
        [Parameter(Mandatory = $true)][DateTimeOffset]$EndTime
    )

    $uri = "$($PrometheusBaseUrl.TrimEnd('/'))/api/v1/query_range" +
        "?query=$([uri]::EscapeDataString($Query))" +
        "&start=$($StartTime.ToUnixTimeSeconds())" +
        "&end=$($EndTime.ToUnixTimeSeconds())" +
        "&step=1"

    try {
        $response = Invoke-RestMethod -Uri $uri -Method Get -TimeoutSec 20
    } catch {
        return $null
    }
    if ($null -eq $response -or $response.status -ne "success") {
        return $null
    }

    $maximum = $null
    foreach ($series in @($response.data.result)) {
        foreach ($point in @($series.values)) {
            $value = 0.0
            if ($point.Count -ge 2 -and [double]::TryParse([string]$point[1], [ref]$value)) {
                if ($null -eq $maximum -or $value -gt $maximum) {
                    $maximum = $value
                }
            }
        }
    }
    return $maximum
}

function Convert-MissingMetric {
    param(
        [AllowNull()][object]$Value,
        [string]$Reason = "Metric unavailable or no samples in the run window."
    )

    if ($null -eq $Value) {
        return [ordered]@{
            status = "missing"
            value = $null
            reason = $Reason
        }
    }
    return [ordered]@{
        status = "ok"
        value = [double]$Value
        reason = $null
    }
}

function New-LoadTestSummary {
    param(
        [Parameter(Mandatory = $true)][string]$PrometheusBaseUrl,
        [Parameter(Mandatory = $true)][int]$Multiplier,
        [Parameter(Mandatory = $true)][DateTimeOffset]$StartTime,
        [Parameter(Mandatory = $true)][DateTimeOffset]$EndTime,
        [string]$OperatorNote = "",
        [string]$DatabaseVariant = "indexed"
    )

    $duration = [Math]::Max(0, [int][Math]::Ceiling(($EndTime - $StartTime).TotalSeconds))
    $generatorPublished = Get-PrometheusCounterDelta `
        -PrometheusBaseUrl $PrometheusBaseUrl `
        -Query "order_generator_published_orders_total" `
        -StartTime $StartTime -EndTime $EndTime
    $generatorAttempts = Get-PrometheusCounterDelta `
        -PrometheusBaseUrl $PrometheusBaseUrl `
        -Query "order_generator_publish_attempts_total" `
        -StartTime $StartTime -EndTime $EndTime
    $deliveriesCompleted = Get-PrometheusCounterDelta `
        -PrometheusBaseUrl $PrometheusBaseUrl `
        -Query "deliveries_completed_total" `
        -StartTime $StartTime -EndTime $EndTime

    $queueReadyStart = Get-PrometheusSumValue -PrometheusBaseUrl $PrometheusBaseUrl -Query 'sum(rabbitmq_detailed_queue_messages_ready)' -Time $StartTime
    $queueReadyEnd = Get-PrometheusSumValue -PrometheusBaseUrl $PrometheusBaseUrl -Query 'sum(rabbitmq_detailed_queue_messages_ready)' -Time $EndTime
    $queueUnackedStart = Get-PrometheusSumValue -PrometheusBaseUrl $PrometheusBaseUrl -Query 'sum(rabbitmq_detailed_queue_messages_unacknowledged)' -Time $StartTime
    $queueUnackedEnd = Get-PrometheusSumValue -PrometheusBaseUrl $PrometheusBaseUrl -Query 'sum(rabbitmq_detailed_queue_messages_unacknowledged)' -Time $EndTime

    $queueReadyDelta = $null
    $queueUnackedDelta = $null
    if ($null -ne $queueReadyStart -and $null -ne $queueReadyEnd) { $queueReadyDelta = $queueReadyEnd - $queueReadyStart }
    if ($null -ne $queueUnackedStart -and $null -ne $queueUnackedEnd) { $queueUnackedDelta = $queueUnackedEnd - $queueUnackedStart }

    $latencyMetrics = [ordered]@{}
    $latencyQueries = [ordered]@{
        physicalDeliveryP95 = 'histogram_quantile(0.95, sum by (le) (rate(delivery_duration_seconds_bucket[1m])))'
        physicalDeliveryP99 = 'histogram_quantile(0.99, sum by (le) (rate(delivery_duration_seconds_bucket[1m])))'
        waitingP95 = 'histogram_quantile(0.95, sum by (le) (rate(delivery_waiting_time_seconds_bucket[1m])))'
        waitingP99 = 'histogram_quantile(0.99, sum by (le) (rate(delivery_waiting_time_seconds_bucket[1m])))'
        driverSelectionP95 = 'histogram_quantile(0.95, sum by (le) (rate(driver_selection_duration_seconds_bucket[1m])))'
        driverSelectionP99 = 'histogram_quantile(0.99, sum by (le) (rate(driver_selection_duration_seconds_bucket[1m])))'
        assignmentP95 = 'histogram_quantile(0.95, sum by (le) (rate(delivery_assignment_duration_seconds_bucket[1m])))'
        assignmentP99 = 'histogram_quantile(0.99, sum by (le) (rate(delivery_assignment_duration_seconds_bucket[1m])))'
        dbQueryP95 = 'histogram_quantile(0.95, sum by (le) (rate(db_query_duration_seconds_bucket[1m])))'
        dbQueryP99 = 'histogram_quantile(0.99, sum by (le) (rate(db_query_duration_seconds_bucket[1m])))'
    }
    foreach ($entry in $latencyQueries.GetEnumerator()) {
        $value = Get-PrometheusSumValue -PrometheusBaseUrl $PrometheusBaseUrl -Query $entry.Value -Time $EndTime
        $latencyMetrics[$entry.Key] = Convert-MissingMetric -Value $value
    }

    $cpuMaximum = Get-PrometheusRangeMaximum `
        -PrometheusBaseUrl $PrometheusBaseUrl `
        -Query 'max(docker_container_cpu_usage_percent)' `
        -StartTime $StartTime -EndTime $EndTime
    $memoryMaximum = Get-PrometheusRangeMaximum `
        -PrometheusBaseUrl $PrometheusBaseUrl `
        -Query 'max(docker_container_mem_usage)' `
        -StartTime $StartTime -EndTime $EndTime
    $throttlingMaximum = Get-PrometheusRangeMaximum `
        -PrometheusBaseUrl $PrometheusBaseUrl `
        -Query '100 * sum by (com_docker_compose_service) (rate(docker_container_cpu_throttling_throttled_periods[5m])) / clamp_min(sum by (com_docker_compose_service) (rate(docker_container_cpu_throttling_periods[5m])), 1e-9)' `
        -StartTime $StartTime -EndTime $EndTime

    $databaseCallRate = Get-PrometheusSumValue `
        -PrometheusBaseUrl $PrometheusBaseUrl `
        -Query 'sum(rate(pg_stat_statements_calls_total[5m]))' `
        -Time $EndTime
    $lockWaiters = Get-PrometheusSumValue `
        -PrometheusBaseUrl $PrometheusBaseUrl `
        -Query 'sum(pg_lock_waits_waiting)' `
        -Time $EndTime
    $courierProgressTimestamp = Get-PrometheusSumValue `
        -PrometheusBaseUrl $PrometheusBaseUrl `
        -Query 'courier_simulator_last_progress_timestamp_seconds' `
        -Time $EndTime
    $courierSecondsSinceProgress = $null
    if ($null -ne $courierProgressTimestamp -and $courierProgressTimestamp -gt 0) {
        $courierSecondsSinceProgress = [Math]::Max(0, ($EndTime.ToUnixTimeSeconds() - $courierProgressTimestamp))
    }

    $generatedRate = $null
    $processedRate = $null
    if ($null -ne $generatorPublished -and $duration -gt 0) { $generatedRate = $generatorPublished / $duration }
    if ($null -ne $deliveriesCompleted -and $duration -gt 0) { $processedRate = $deliveriesCompleted / $duration }

    return [ordered]@{
        schemaVersion = 1
        startedAtUtc = $StartTime.ToString("o")
        endedAtUtc = $EndTime.ToString("o")
        durationSeconds = $duration
        selectedMultiplier = $Multiplier
        databaseVariant = $DatabaseVariant
        operatorNote = $OperatorNote
        resetMultiplier = 1
        throughput = [ordered]@{
            generatorPublishedOrders = Convert-MissingMetric -Value $generatorPublished
            generatorPublishAttempts = Convert-MissingMetric -Value $generatorAttempts
            generatorConfirmedOrdersPerSecond = Convert-MissingMetric -Value $generatedRate
            completedDeliveries = Convert-MissingMetric -Value $deliveriesCompleted
            completedDeliveriesPerSecond = Convert-MissingMetric -Value $processedRate
        }
        queues = [ordered]@{
            readyStart = Convert-MissingMetric -Value $queueReadyStart
            readyEnd = Convert-MissingMetric -Value $queueReadyEnd
            readyDelta = Convert-MissingMetric -Value $queueReadyDelta
            unacknowledgedStart = Convert-MissingMetric -Value $queueUnackedStart
            unacknowledgedEnd = Convert-MissingMetric -Value $queueUnackedEnd
            unacknowledgedDelta = Convert-MissingMetric -Value $queueUnackedDelta
        }
        stageLatencySeconds = $latencyMetrics
        resources = [ordered]@{
            maxContainerCpuPercent = Convert-MissingMetric -Value $cpuMaximum
            maxContainerMemoryBytes = Convert-MissingMetric -Value $memoryMaximum
            maxContainerCpuThrottlePercent = Convert-MissingMetric -Value $throttlingMaximum
        }
        database = [ordered]@{
            statementCallsPerSecond = Convert-MissingMetric -Value $databaseCallRate
            lockWaiters = Convert-MissingMetric -Value $lockWaiters
        }
        courier = [ordered]@{
            lastProgressTimestampUnix = Convert-MissingMetric -Value $courierProgressTimestamp
            secondsSinceProgressAtEnd = Convert-MissingMetric -Value $courierSecondsSinceProgress
        }
        missingMetricPolicy = "Missing measurements remain explicit and are never converted to successful zero values."
    }
}

function Save-LoadTestSummary {
    param(
        [Parameter(Mandatory = $true)][object]$Summary,
        [Parameter(Mandatory = $true)][string]$Directory
    )

    $resolvedDirectory = if ([System.IO.Path]::IsPathRooted($Directory)) {
        $Directory
    } else {
        Join-Path (Get-Location) $Directory
    }
    New-Item -ItemType Directory -Path $resolvedDirectory -Force | Out-Null
    $timestamp = ([DateTimeOffset]::UtcNow).ToString("yyyyMMddTHHmmssfffffff'Z'")
    $path = Join-Path $resolvedDirectory "load-test-$timestamp.json"
    $Summary | ConvertTo-Json -Depth 8 | Set-Content -Path $path -Encoding UTF8
    return $path
}

function Add-GrafanaLoadTestAnnotation {
    param(
        [Parameter(Mandatory = $true)][string]$Url,
        [Parameter(Mandatory = $true)][DateTimeOffset]$Time,
        [Parameter(Mandatory = $true)][string]$Text,
        [Parameter(Mandatory = $true)][string]$TagsJson,
        [string]$Token,
        [string]$Username,
        [string]$Password
    )

    $body = @{
        time = $Time.ToUnixTimeMilliseconds()
        timeEnd = $Time.ToUnixTimeMilliseconds()
        text = $Text
        tags = @($TagsJson.Split(",") | ForEach-Object { $_.Trim() } | Where-Object { $_ })
    }

    $headers = @{ Accept = "application/json" }
    $parameters = @{
        Method = "Post"
        Uri = "$($Url.TrimEnd('/'))/api/annotations"
        ContentType = "application/json"
        Body = ($body | ConvertTo-Json -Compress)
        Headers = $headers
        TimeoutSec = 10
    }

    if (-not [string]::IsNullOrWhiteSpace($Token)) {
        $parameters.Headers["Authorization"] = "Bearer $Token"
    } elseif (-not [string]::IsNullOrWhiteSpace($Username) -and
            -not [string]::IsNullOrWhiteSpace($Password)) {
        $parameters.Credential = [System.Management.Automation.PSCredential]::new(
            $Username,
            (ConvertTo-SecureString $Password -AsPlainText -Force)
        )
    } else {
        throw "Grafana credentials are not configured."
    }

    $response = Invoke-RestMethod @parameters
    if ($null -eq $response -or
        ($null -eq $response.id -and [string]::IsNullOrWhiteSpace([string]$response.message))) {
        throw "Grafana rejected the annotation request."
    }
    return $response
}

function Get-GrafanaAnnotationStatus {
    param(
        [Parameter(Mandatory = $true)][int]$Multiplier,
        [Parameter(Mandatory = $true)][DateTimeOffset]$StartTime,
        [Parameter(Mandatory = $true)][DateTimeOffset]$EndTime,
        [string]$OperatorNote = ""
    )

    $grafanaUrl = [Environment]::GetEnvironmentVariable("GRAFANA_URL")
    $grafanaToken = [Environment]::GetEnvironmentVariable("GRAFANA_SERVICE_ACCOUNT_TOKEN")
    $grafanaUsername = [Environment]::GetEnvironmentVariable("GRAFANA_USERNAME")
    $grafanaPassword = [Environment]::GetEnvironmentVariable("GRAFANA_PASSWORD")

    if ([string]::IsNullOrWhiteSpace($grafanaUrl)) {
        return [ordered]@{
            status = "not-configured"
            reason = "GRAFANA_URL is not configured."
        }
    }

    $hasToken = -not [string]::IsNullOrWhiteSpace($grafanaToken)
    $hasBasic = -not [string]::IsNullOrWhiteSpace($grafanaUsername) -and
        -not [string]::IsNullOrWhiteSpace($grafanaPassword)
    if (-not $hasToken -and -not $hasBasic) {
        return [ordered]@{
            status = "not-configured"
            reason = "Grafana credentials are not configured."
        }
    }

    $note = if ([string]::IsNullOrWhiteSpace($OperatorNote)) { "" } else { " Note: $OperatorNote" }
    $startText = "Load test started: ${Multiplier}x.$note"
    $endText = "Load test ended: ${Multiplier}x.$note"

    try {
        Add-GrafanaLoadTestAnnotation `
            -Url $grafanaUrl -Time $StartTime -Text $startText -TagsJson "load-test,$($Multiplier)x" `
            -Token $grafanaToken -Username $grafanaUsername -Password $grafanaPassword
        Add-GrafanaLoadTestAnnotation `
            -Url $grafanaUrl -Time $EndTime -Text $endText -TagsJson "load-test,$($Multiplier)x" `
            -Token $grafanaToken -Username $grafanaUsername -Password $grafanaPassword
    } catch {
        return [ordered]@{
            status = "failed"
            reason = $_.Exception.Message
        }
    }

    return [ordered]@{
        status = "created"
        reason = $null
    }
}

function Invoke-BoundedLoadTest {
    param(
        [Parameter(Mandatory = $true)][int]$Value,
        [Parameter(Mandatory = $true)][int]$Duration,
        [Parameter(Mandatory = $true)][scriptblock]$SetRate,
        [Parameter(Mandatory = $true)][scriptblock]$WaitForRun,
        [Parameter(Mandatory = $true)][scriptblock]$ResetRate,
        [scriptblock]$CollectSummary,
        [scriptblock]$SaveSummary
    )

    $startedAt = [DateTimeOffset]::UtcNow
    $completedAt = $null
    $interrupted = $false
    $errorMessage = $null
    $summaryPath = $null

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
        if ($null -ne $CollectSummary -and $null -ne $SaveSummary) {
            try {
                $summary = & $CollectSummary $startedAt $completedAt
                $summaryPath = & $SaveSummary $summary
            } catch {
                Write-Warning "Run summary could not be collected or saved: $($_.Exception.Message)"
            }
        }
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
        summaryPath = $summaryPath
    }
}

function Start-BoundedWait {
    param(
        [Parameter(Mandatory = $true)][int]$Duration,
        [Parameter(Mandatory = $true)][DateTimeOffset]$StartedAt
    )

    $deadline = $StartedAt.AddSeconds($Duration)
    while ([DateTimeOffset]::UtcNow -lt $deadline) {
        $remaining = [Math]::Ceiling(($deadline - [DateTimeOffset]::UtcNow).TotalSeconds)
        Write-Host ("Running {0}x load test; {1} seconds remaining." -f $Multiplier, [Math]::Max(0, $remaining))
        Start-Sleep -Seconds 1
    }
}

if (-not $TestMode) {
    Assert-SupportedMultiplier -Value $Multiplier
    Assert-BoundedDuration -Value $DurationSeconds -Maximum $MaximumDurationSeconds
    Assert-SupportedDatabaseVariant -Value $DatabaseVariant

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
    $collectSummary = {
        param([DateTimeOffset]$StartTime, [DateTimeOffset]$EndTime)
        $summary = New-LoadTestSummary `
            -PrometheusBaseUrl $PrometheusUrl `
            -Multiplier $Multiplier `
            -StartTime $StartTime `
            -EndTime $EndTime `
            -OperatorNote $OperatorNote `
            -DatabaseVariant $DatabaseVariant
        $summary["grafanaAnnotations"] = Get-GrafanaAnnotationStatus `
            -Multiplier $Multiplier `
            -StartTime $StartTime `
            -EndTime $EndTime `
            -OperatorNote $OperatorNote
        return $summary
    }
    $saveSummary = {
        param([object]$Summary)
        Save-LoadTestSummary -Summary $Summary -Directory $SummaryDirectory
    }

    $result = Invoke-BoundedLoadTest `
        -Value $Multiplier `
        -Duration $DurationSeconds `
        -SetRate $setRate `
        -WaitForRun $waitForRun `
        -ResetRate $resetRate `
        -CollectSummary $collectSummary `
        -SaveSummary $saveSummary

    $result | ConvertTo-Json -Depth 4
}
