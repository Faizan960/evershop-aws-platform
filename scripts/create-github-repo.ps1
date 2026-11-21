$ErrorActionPreference = 'Stop'
$repo = 'evershop-aws-platform'
gh auth status
gh repo create $repo --private --source . --remote origin --push
