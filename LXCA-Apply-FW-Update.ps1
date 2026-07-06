function WaitToEndTasks ()
{
    param (
        [Parameter(Mandatory = $true)]
        [System.Management.Automation.Job[]]$Tasks
    )
    $counter = 0
    $sleepSeconds = 10
    $isActive = $true
    while ($isActive -eq $true)
    {
        $isActive = $false
        foreach ($job in $Tasks)
        {
            if (($job.State -eq "Running") -or ($job.State -eq "NotStarted"))
            {
                $isActive = $true
            }
        }
        if ($isActive -eq $true)
        {
            Write-Host ("Elapsed $($counter * $sleepSeconds) secs ... Sleeping...")
            $counter++
            Start-Sleep -Seconds $sleepSeconds
        }
    }
    Write-Host ("Task completed in $(($counter  * $sleepSeconds) / 60) Minutes")
}

$cred = Get-Credential -Message "Enter your LXCA credentials with supervisor role assigned!"

# Enter the IP address of your LXCA appliance here:
$LXCAip = ""

Write-Host "Connecting to LXCA Appliance at $LXCAip ..."

$connection = Connect-LXCA $LXCAip -Credential $cred -SkipCertificateCheck

if($connection)
{
    Write-Host "###################" -ForegroundColor White -BackgroundColor Red
    Write-Host "  Welcome to LXCA  " -ForegroundColor White -BackgroundColor Red
    Write-Host "###################" -ForegroundColor White -BackgroundColor Red
}

# Enter UUID from LXCA here:
$servers = @("")
$policies = Get-LXCAUpdateCompliancePolicy

# Select desired policy 
$policy = ($policies | Where-Object {$_.Name -like 'VX-25.1'})
$jobs = @()

foreach ($server in $servers)
{
    # Assign the compliance policy to the server and apply the update package to the server with force flag
    $systemCompliance = Join-LXCAUpdateCompliancePolicy -Policy $policy -SystemUuid $server -SystemType RackServer
    $jobs += Install-LXCAUpdatePackage -Compliance $systemCompliance -UpdateRule NotCompliantOnly -ActivationMode Immediate -OnErrorMode ContinueOnError -AsJob -ForceUpdate $true
}

# wait for all tasks to end:
WaitToEndTasks -Tasks $jobs

#check the state of the ended jobs
foreach ($job in $jobs)
{
    Write-Host $($job.Output | Format-List)
    Write-Host "JobState: $($job.JobStateInfo)"
    <# Sample output for a failed task:
        Uuid : 3015DE7E2B6011E881940A94EF5F5B65
        Type : RackServer
        TotalTasks : 4
        TotalSuccess : 3
        TotalFailed : 1
        Result : Failed
        Message : An error occurred while performing the firmware update to the primary management controller.
        Components : {System Readiness Check, System Prerequisites, XCC (Primary), Finalize}
    #>
}

Write-Host "`nDisconnecting from LXCA now !" -ForegroundColor Red

Disconnect-LXCA -Connection $connection -Verbose