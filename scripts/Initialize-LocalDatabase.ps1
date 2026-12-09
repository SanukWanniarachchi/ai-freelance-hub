param(
    [string]$Server = '(localdb)\MSSQLLocalDB',
    [ValidatePattern('^SkillCircuit_[A-Za-z0-9_]{1,80}$')]
    [string]$Database = 'SkillCircuit_Dev'
)

$ErrorActionPreference = 'Stop'
$databaseFolder = Join-Path (Split-Path -Parent $PSScriptRoot) 'db'

function Invoke-Script([string]$file) {
    Write-Host "Running $([IO.Path]::GetFileName($file))"
    & sqlcmd -S $Server -d $Database -E -C -I -b -l 10 -i $file
    if ($LASTEXITCODE -ne 0) { throw "SQL setup failed in $file." }
}

& sqlcmd -S $Server -d master -E -C -I -b -l 10 -Q "IF DB_ID(N'$Database') IS NOT NULL THROW 51000, 'Choose a new database name. Setup preserves existing databases.', 1; CREATE DATABASE [$Database];"
if ($LASTEXITCODE -ne 0) { throw 'Could not create the isolated database.' }

foreach ($group in @('schema', 'objects', 'seed')) {
    $folder = Join-Path $databaseFolder $group
    foreach ($file in (Get-ChildItem -LiteralPath $folder -Filter '*.sql' | Sort-Object Name)) {
        Invoke-Script $file.FullName
    }
}

Write-Host "Database $Database is ready."
