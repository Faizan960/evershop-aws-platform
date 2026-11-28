param(
    [string]$Profile = "evershop-terraform",
    [string]$Region = "ap-south-1",
    [string]$DbHost = "evershop-mysql-lab.cdo4guykesa4.ap-south-1.rds.amazonaws.com",
    [int]$Port = 3306,
    [string]$DbUser = "evershop_app"
)

$ErrorActionPreference = "Stop"

Write-Host "Generating temporary RDS IAM auth token for $DbUser@$DbHost..."
$token = aws rds generate-db-auth-token `
    --hostname $DbHost `
    --port $Port `
    --region $Region `
    --username $DbUser `
    --profile $Profile

if (-not $token) {
    throw "Failed to generate RDS IAM auth token."
}

Write-Host "IAM auth token generated successfully (length: $($token.Length) chars). Token value is not printed for security."
