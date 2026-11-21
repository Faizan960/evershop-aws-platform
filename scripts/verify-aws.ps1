$ErrorActionPreference = 'Stop'
Write-Host 'AWS CLI:'
aws --version
Write-Host 'Active identity:'
aws sts get-caller-identity
Write-Host 'Default region:'
aws configure get region
