# Starts the fa23-bai-052 Jenkins Controller and Agent in Docker.
#   1. Creates .env (admin login + GitHub repository URL) if it does not exist.
#   2. Builds and starts the Controller and waits until it is ready.
#   3. Reads the Agent's connection secret from the Controller.
#   4. Starts the Agent, which then connects to the Controller.
# Run from the project folder:
#   powershell -ExecutionPolicy Bypass -File jenkins\setup.ps1
param(
    [string]$RepoUrl = 'https://github.com/GITHUB_USERNAME/fa23-bai-052-jenkins-assignment.git'
)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
Set-Location $root
$envFile = Join-Path $root '.env'
$agentName = 'fa23-bai-052-linux'

function Read-EnvFile {
    $values = [ordered]@{}
    if (Test-Path $envFile) {
        foreach ($line in Get-Content $envFile) {
            if ($line -match '^\s*([A-Za-z_][A-Za-z0-9_]*)=(.*)$') { $values[$Matches[1]] = $Matches[2] }
        }
    }
    return $values
}

function Write-EnvFile($values) {
    $lines = foreach ($key in $values.Keys) { "$key=$($values[$key])" }
    # ASCII without a byte-order mark, so Docker Compose reads it cleanly.
    [System.IO.File]::WriteAllLines($envFile, [string[]]$lines, (New-Object System.Text.ASCIIEncoding))
}

# 1. .env with a generated admin password for this local Jenkins only.
$config = Read-EnvFile
if (-not $config.Contains('JENKINS_ADMIN_ID')) { $config['JENKINS_ADMIN_ID'] = 'admin' }
if (-not $config.Contains('JENKINS_ADMIN_PASSWORD')) {
    $chars = [char[]]'abcdefghijkmnpqrstuvwxyzABCDEFGHJKLMNPQRSTUVWXYZ23456789'
    $config['JENKINS_ADMIN_PASSWORD'] = -join (1..20 | ForEach-Object { $chars | Get-Random })
}
if (-not $config.Contains('REPO_URL')) { $config['REPO_URL'] = $RepoUrl }
if (-not $config.Contains('AGENT_SECRET')) { $config['AGENT_SECRET'] = '' }
Write-EnvFile $config
Write-Host "Jenkins login is in .env (JENKINS_ADMIN_ID / JENKINS_ADMIN_PASSWORD). Repository: $($config['REPO_URL'])"

# 2. Controller.
Write-Host 'Building and starting the Jenkins Controller...'
docker compose up -d --build jenkins-controller
if ($LASTEXITCODE -ne 0) { throw 'Could not start the Controller.' }

$pair = "$($config['JENKINS_ADMIN_ID']):$($config['JENKINS_ADMIN_PASSWORD'])"
$headers = @{ Authorization = 'Basic ' + [Convert]::ToBase64String([Text.Encoding]::ASCII.GetBytes($pair)) }

Write-Host 'Waiting for Jenkins to be ready on http://localhost:8080 ...'
$deadline = (Get-Date).AddMinutes(5)
$jnlp = $null
while ((Get-Date) -lt $deadline) {
    try {
        $jnlp = Invoke-WebRequest -UseBasicParsing -Headers $headers -Uri "http://localhost:8080/computer/$agentName/jenkins-agent.jnlp" -TimeoutSec 10
        break
    } catch {
        Start-Sleep -Seconds 5
    }
}
if (-not $jnlp) { throw 'Jenkins did not become ready in 5 minutes. Check: docker logs fa23-bai-052-jenkins-controller' }

# 3. Agent secret (the first <argument> in the agent's connection file).
$content = $jnlp.Content
# Jenkins serves this file as application/x-java-jnlp-file, which PowerShell returns as bytes.
if ($content -is [byte[]]) { $content = [Text.Encoding]::UTF8.GetString($content) }
$secret = ([xml]$content).jnlp.'application-desc'.argument[0]
if (-not $secret) { throw 'Could not read the Agent secret from Jenkins.' }
$config['AGENT_SECRET'] = $secret
Write-EnvFile $config

# 4. Agent.
Write-Host 'Building and starting the Jenkins Agent...'
docker compose up -d --build jenkins-agent
if ($LASTEXITCODE -ne 0) { throw 'Could not start the Agent.' }

Write-Host 'Waiting for the Agent to connect...'
$deadline = (Get-Date).AddMinutes(2)
$online = $false
while ((Get-Date) -lt $deadline) {
    try {
        $node = Invoke-RestMethod -Headers $headers -Uri "http://localhost:8080/computer/$agentName/api/json?tree=offline"
        if (-not $node.offline) { $online = $true; break }
    } catch { }
    Start-Sleep -Seconds 3
}

docker ps --filter 'name=fa23-bai-052' --format 'table {{.Names}}\t{{.Status}}\t{{.Ports}}'
if ($online) {
    Write-Host "Agent $agentName is connected. Open http://localhost:8080 and sign in with the login from .env."
} else {
    Write-Warning "Agent $agentName has not connected yet. Check: docker logs fa23-bai-052-jenkins-agent"
}
