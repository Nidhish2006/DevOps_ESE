param(
    [string]$DeploymentPlan = (Join-Path $env:LOCALAPPDATA 'CampusStack/dev-web-plan-3c57twtv/dev-web.tfplan')
)

$ErrorActionPreference = 'Stop'
$env:AWS_PROFILE = 'campusstack-operator'
$env:TF_WORKSPACE = 'dev'

$infra = Join-Path $PSScriptRoot '../infra'
$planJson = terraform "-chdir=$infra" show -json "$DeploymentPlan"
if ($LASTEXITCODE -ne 0) { throw 'Unable to read the saved Dev website plan.' }
$inputs = ($planJson | ConvertFrom-Json).variables
if ($inputs.environment.value -ne 'dev' -or [string]$inputs.rehearsal_website.value -ne 'true') {
    throw 'Select the saved Dev website plan.'
}

$arn = aws sts get-caller-identity --query Arn --output text
if ($LASTEXITCODE -ne 0 -or $arn -notmatch ':assumed-role/CampusStackOperator/') {
    throw 'The terminal must authenticate as CampusStackOperator.'
}

foreach ($name in 'account_id', 'artifact_bucket', 'release_sha', 'region', 'owner', 'infrastructure_demo', 'rehearsal_website') {
    $value = $inputs.$name.value
    if ($value -is [bool]) { $value = $value.ToString().ToLowerInvariant() }
    [Environment]::SetEnvironmentVariable("TF_VAR_$name", [string]$value, 'Process')
}

Write-Output 'Dev rehearsal profile, workspace and deployed release selected for this terminal.'
