param(
    [Parameter(Mandatory = $true)]
    [string]$AsgName,
    [ValidateSet("TerminateInstance", "AzEvacuation")]
    [string]$Mode = "TerminateInstance",
    [string]$TargetAz = "ap-south-1a",
    [string]$Profile = "evershop-terraform",
    [string]$Region = "ap-south-1",
    [switch]$Execute
)

$ErrorActionPreference = "Stop"

$instancesJson = aws autoscaling describe-auto-scaling-groups `
    --auto-scaling-group-names $AsgName `
    --profile $Profile --region $Region `
    --query "AutoScalingGroups[0].Instances"

$instances = $instancesJson | ConvertFrom-Json
if (-not $instances -or $instances.Count -eq 0) {
    Write-Host "No active instances found in ASG $AsgName."
    exit 0
}

if ($Mode -eq "TerminateInstance") {
    $target = $instances[0].InstanceId
    Write-Host "Target instance for controlled termination: $target"
    if ($Execute) {
        aws autoscaling terminate-instance-in-auto-scaling-group `
            --instance-id $target `
            --no-should-decrement-desired-capacity `
            --profile $Profile --region $Region
    } else {
        Write-Host "[DRY-RUN] Pass -Execute to terminate $target and verify ASG replacement."
    }
} elseif ($Mode -eq "AzEvacuation") {
    $azInstances = $instances | Where-Object { $_.AvailabilityZone -eq $TargetAz }
    Write-Host "Found $($azInstances.Count) instance(s) in $TargetAz."
    if ($Execute) {
        foreach ($inst in $azInstances) {
            aws autoscaling terminate-instance-in-auto-scaling-group `
                --instance-id $inst.InstanceId `
                --no-should-decrement-desired-capacity `
                --profile $Profile --region $Region
        }
    } else {
        Write-Host "[DRY-RUN] Pass -Execute to simulate AZ evacuation of $TargetAz."
    }
}
