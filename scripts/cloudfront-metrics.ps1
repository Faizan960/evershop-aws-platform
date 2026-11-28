param(
    [Parameter(Mandatory = $true)]
    [string]$DistributionId,
    [string]$Profile = "evershop-terraform"
)

$end = (Get-Date).ToUniversalTime().ToString("yyyy-MM-ddTHH:mm:ssZ")
$start = (Get-Date).ToUniversalTime().AddHours(-24).ToString("yyyy-MM-ddTHH:mm:ssZ")

aws cloudwatch get-metric-statistics `
    --namespace AWS/CloudFront `
    --metric-name CacheHitRate `
    --dimensions Name=DistributionId,Value=$DistributionId Name=Region,Value=Global `
    --start-time $start `
    --end-time $end `
    --period 3600 `
    --statistics Average `
    --region us-east-1 `
    --profile $Profile
