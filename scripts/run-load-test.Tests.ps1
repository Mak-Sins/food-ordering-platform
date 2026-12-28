$scriptDirectory = Split-Path -Parent $MyInvocation.MyCommand.Path
. (Join-Path $scriptDirectory "run-load-test.ps1") -TestMode

Describe "run-load-test parameter validation" {
    It "accepts indexed and no-index database variants" {
        { Assert-SupportedDatabaseVariant -Value "indexed" } | Should Not Throw
        { Assert-SupportedDatabaseVariant -Value "no-index" } | Should Not Throw
    }

    It "rejects unsupported database variants" {
        { Assert-SupportedDatabaseVariant -Value "baseline" } | Should Throw
    }

    It "accepts every supported multiplier" {
        foreach ($value in @(1, 5, 10, 20, 30, 40, 50)) {
            { Assert-SupportedMultiplier -Value $value } | Should Not Throw
        }
    }

    It "rejects unsupported multipliers" {
        foreach ($value in @(-1, 0, 2, 15, 51)) {
            { Assert-SupportedMultiplier -Value $value } | Should Throw
        }
    }

    It "accepts a positive duration within the configured bound" {
        { Assert-BoundedDuration -Value 300 -Maximum 3600 } | Should Not Throw
        { Assert-BoundedDuration -Value 3600 -Maximum 3600 } | Should Not Throw
    }

    It "rejects durations outside the configured bound" {
        { Assert-BoundedDuration -Value 0 -Maximum 3600 } | Should Throw
        { Assert-BoundedDuration -Value 3601 -Maximum 3600 } | Should Throw
    }
}

Describe "run-load-test reset safety" {
    It "resets to 1x after a normal run" {
        $calls = New-Object System.Collections.ArrayList
        $setRate = { param([int]$Value) [void]$calls.Add($Value) }
        $waitForRun = { param([int]$Duration) }
        $resetRate = { param([int]$Value) [void]$calls.Add($Value) }

        $result = Invoke-BoundedLoadTest `
            -Value 30 `
            -Duration 60 `
            -SetRate $setRate `
            -WaitForRun $waitForRun `
            -ResetRate $resetRate

        @($calls) | Should Be @(1, 30, 1)
        $result.resetMultiplier | Should Be 1
    }

    It "resets to 1x when the run is interrupted" {
        $calls = New-Object System.Collections.ArrayList
        $setRate = { param([int]$Value) [void]$calls.Add($Value) }
        $waitForRun = { param([int]$Duration) throw [System.OperationCanceledException]::new("Control+C received.") }
        $resetRate = { param([int]$Value) [void]$calls.Add($Value) }

        { Invoke-BoundedLoadTest `
            -Value 40 `
            -Duration 60 `
            -SetRate $setRate `
            -WaitForRun $waitForRun `
            -ResetRate $resetRate } | Should Throw

        @($calls) | Should Be @(1, 40, 1)
    }

    It "resets to 1x when setting the selected rate fails" {
        $calls = New-Object System.Collections.ArrayList
        $setRate = {
            param([int]$Value)
            [void]$calls.Add($Value)
            if ($Value -eq 50) {
                throw "generator rejected selected rate"
            }
        }
        $waitForRun = { param([int]$Duration) throw "wait should not run" }
        $resetRate = { param([int]$Value) [void]$calls.Add($Value) }

        $caught = $null
        try {
            Invoke-BoundedLoadTest `
                -Value 50 `
                -Duration 60 `
                -SetRate $setRate `
                -WaitForRun $waitForRun `
                -ResetRate $resetRate
        } catch {
            $caught = $_.Exception.Message
        }

        $caught | Should Match "generator reset to 1x"
        @($calls) | Should Be @(1, 50, 1)
    }
}

Describe "run-load-test summary missing-metric policy" {
    It "marks missing measurements instead of converting them to zero" {
        $missing = Convert-MissingMetric -Value $null
        $missing.status | Should Be "missing"
        $missing.value | Should BeNullOrEmpty
        $missing.reason | Should Match "Metric unavailable"

        $present = Convert-MissingMetric -Value 42
        $present.status | Should Be "ok"
        $present.value | Should Be 42
        $present.reason | Should BeNullOrEmpty
    }

    It "saves a timestamped JSON summary" {
        $tempDirectory = Join-Path $env:TEMP ("load-test-summary-" + [guid]::NewGuid().ToString("N"))
        $summary = [ordered]@{
            schemaVersion = 1
            selectedMultiplier = 30
            throughput = [ordered]@{
                generatorConfirmedOrdersPerSecond = Convert-MissingMetric -Value $null
            }
        }

        $path = Save-LoadTestSummary -Summary $summary -Directory $tempDirectory
        Test-Path $path | Should Be $true
        $document = Get-Content $path -Raw | ConvertFrom-Json
        $document.selectedMultiplier | Should Be 30
        $document.throughput.generatorConfirmedOrdersPerSecond.status | Should Be "missing"

        Remove-Item -Recurse -Force $tempDirectory
    }
}

Describe "run-load-test Grafana annotation fallback" {
    It "reports no Grafana annotation when credentials are absent" {
        $environmentNames = @(
            "GRAFANA_URL",
            "GRAFANA_SERVICE_ACCOUNT_TOKEN",
            "GRAFANA_USERNAME",
            "GRAFANA_PASSWORD"
        )
        $saved = @{}
        foreach ($name in $environmentNames) {
            $saved[$name] = [Environment]::GetEnvironmentVariable($name)
            [Environment]::SetEnvironmentVariable($name, $null)
        }

        try {
            $status = Get-GrafanaAnnotationStatus `
                -Multiplier 30 `
                -StartTime ([DateTimeOffset]::UtcNow) `
                -EndTime ([DateTimeOffset]::UtcNow)

            $status.status | Should Be "not-configured"
            $status.reason | Should Match "GRAFANA_URL"
        } finally {
            foreach ($name in $environmentNames) {
                [Environment]::SetEnvironmentVariable($name, $saved[$name])
            }
        }
    }

    It "reports credential fallback without exposing credentials" {
        $savedUrl = [Environment]::GetEnvironmentVariable("GRAFANA_URL")
        $savedToken = [Environment]::GetEnvironmentVariable("GRAFANA_SERVICE_ACCOUNT_TOKEN")
        $savedUsername = [Environment]::GetEnvironmentVariable("GRAFANA_USERNAME")
        $savedPassword = [Environment]::GetEnvironmentVariable("GRAFANA_PASSWORD")

        [Environment]::SetEnvironmentVariable("GRAFANA_URL", "http://127.0.0.1:3000")
        [Environment]::SetEnvironmentVariable("GRAFANA_SERVICE_ACCOUNT_TOKEN", $null)
        [Environment]::SetEnvironmentVariable("GRAFANA_USERNAME", $null)
        [Environment]::SetEnvironmentVariable("GRAFANA_PASSWORD", $null)

        try {
            $status = Get-GrafanaAnnotationStatus `
                -Multiplier 40 `
                -StartTime ([DateTimeOffset]::UtcNow) `
                -EndTime ([DateTimeOffset]::UtcNow)

            $status.status | Should Be "not-configured"
            $status.reason | Should Match "credentials"
        } finally {
            [Environment]::SetEnvironmentVariable("GRAFANA_URL", $savedUrl)
            [Environment]::SetEnvironmentVariable("GRAFANA_SERVICE_ACCOUNT_TOKEN", $savedToken)
            [Environment]::SetEnvironmentVariable("GRAFANA_USERNAME", $savedUsername)
            [Environment]::SetEnvironmentVariable("GRAFANA_PASSWORD", $savedPassword)
        }
    }
}
