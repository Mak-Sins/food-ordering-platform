$scriptDirectory = Split-Path -Parent $MyInvocation.MyCommand.Path
. (Join-Path $scriptDirectory "run-load-test.ps1") -TestMode

Describe "run-load-test parameter validation" {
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

        { Invoke-BoundedLoadTest `
            -Value 50 `
            -Duration 60 `
            -SetRate $setRate `
            -WaitForRun $waitForRun `
            -ResetRate $resetRate } | Should Throw

        @($calls) | Should Be @(1, 50, 1)
    }
}
