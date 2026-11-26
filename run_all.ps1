$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$root = Split-Path -Parent $MyInvocation.MyCommand.Path
$psql = 'C:\Program Files\PostgreSQL\16\bin\psql.exe'
$originalPassword = $env:PGPASSWORD
$promptedForPassword = $false

if (-not (Test-Path -LiteralPath $psql)) {
    throw "psql was not found at $psql"
}

if ([string]::IsNullOrWhiteSpace($env:PGPASSWORD)) {
    $securePassword = Read-Host 'PostgreSQL password for postgres' -AsSecureString
    $passwordPointer = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($securePassword)
    try {
        $env:PGPASSWORD = [Runtime.InteropServices.Marshal]::PtrToStringBSTR($passwordPointer)
    }
    finally {
        [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($passwordPointer)
        $securePassword.Dispose()
    }
    $promptedForPassword = $true
}

try {
    $connectionArgs = @('-X', '-w', '-h', 'localhost', '-p', '5432', '-U', 'postgres')
    $databaseExists = & $psql @connectionArgs -d 'postgres' -At -c "SELECT 1 FROM pg_database WHERE datname = 'support_tickets_db';"
    if ($LASTEXITCODE -ne 0) {
        throw "Could not check for support_tickets_db (psql exit code $LASTEXITCODE)."
    }

    if (($databaseExists | Out-String).Trim() -ne '1') {
        & $psql @connectionArgs -d 'postgres' -v 'ON_ERROR_STOP=1' -c 'CREATE DATABASE support_tickets_db;'
        if ($LASTEXITCODE -ne 0) {
            throw "Could not create support_tickets_db (psql exit code $LASTEXITCODE)."
        }
    }

    $scriptNames = @(
        '01_schema.sql',
        '02_seed.sql',
        '03_queries.sql',
        '04_transaction.sql',
        '05_index.sql'
    )

    foreach ($scriptName in $scriptNames) {
        $scriptPath = Join-Path $root (Join-Path 'sql' $scriptName)
        if (-not (Test-Path -LiteralPath $scriptPath)) {
            throw "SQL script not found: $scriptPath"
        }

        Write-Host "`n== Running $scriptName =="
        $scriptArgs = @(
            '-X', '-w', '-h', 'localhost', '-p', '5432', '-U', 'postgres',
            '-d', 'support_tickets_db', '-P', 'pager=off', '-f', $scriptPath
        )
        if ($scriptName -ne '04_transaction.sql') {
            $scriptArgs += @('-v', 'ON_ERROR_STOP=1')
        }

        & $psql @scriptArgs
        if ($LASTEXITCODE -ne 0) {
            throw "$scriptName failed (psql exit code $LASTEXITCODE)."
        }
    }
}
finally {
    if ($promptedForPassword) {
        Remove-Item Env:PGPASSWORD -ErrorAction SilentlyContinue
    }
}
