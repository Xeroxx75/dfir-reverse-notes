<#
.SYNOPSIS
    Parsing modulaire d'une image Windows montée en lecture seule.

.DESCRIPTION
    Profile Core : NTFS, registre, exécution, EVTX, LNK, Jump Lists, corbeille.
    Profile Full : Core + SRUM, Windows Timeline, navigateurs et exports complémentaires.

    Le script ne modifie pas la preuve montée. Les bases nécessitant une réparation doivent
    être copiées puis réparées séparément.
#>

[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [string]$CaseRoot,

    [Parameter(Mandatory)]
    [string]$MountRoot,

    [Parameter(Mandatory)]
    [string]$ToolsRoot,

    [ValidateSet('Core', 'Full')]
    [string]$Profile = 'Core',

    [string]$RECmdBatch,

    [switch]$DryRun
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$MountRoot = $MountRoot.TrimEnd('\')
$Exports = Join-Path $CaseRoot '03_Exports'
$Parsed = Join-Path $CaseRoot '04_Parsed'
$Logs = Join-Path $Parsed '_Logs'
$ManifestPath = Join-Path $Parsed 'manifest.csv'

$OutputFolders = @(
    '01_NTFS\MFT', '01_NTFS\USN', '01_NTFS\LogFile', '01_NTFS\Boot', '01_NTFS\SDS',
    '02_Registry\RECmd', '02_Registry\ShellBags',
    '03_Execution\Prefetch', '03_Execution\Amcache', '03_Execution\ShimCache',
    '03_Execution\RecentFileCache', '03_Execution\WindowsTimeline',
    '04_EventLogs\EvtxECmd',
    '05_UserActivity\LNK', '05_UserActivity\JumpLists', '05_UserActivity\RecycleBin',
    '05_UserActivity\Browsers', '05_UserActivity\Caches',
    '06_SystemActivity\SRUM', '06_SystemActivity\ScheduledTasks', '06_SystemActivity\WER',
    '06_SystemActivity\Defender', '06_SystemActivity\PowerShell', '06_SystemActivity\Installation',
    '07_Network\Firewall', '07_Network\WLAN', '07_Network\RDP',
    '08_Server\SUM', '08_Server\IIS',
    '09_Specialized\BITS', '09_Specialized\Search', '09_Specialized\Cloud', '09_Specialized\USB',
    '10_Detection', '_Logs'
)

if (-not $DryRun) {
    foreach ($relative in $OutputFolders) {
        New-Item -ItemType Directory -Force -Path (Join-Path $Parsed $relative) | Out-Null
    }
    New-Item -ItemType Directory -Force -Path $Exports | Out-Null
}

$Manifest = [System.Collections.Generic.List[object]]::new()

function Add-Manifest {
    param(
        [string]$Artifact,
        [string]$Source,
        [string]$Tool,
        [string]$Output,
        [string]$Status,
        [string]$Message = ''
    )
    $Manifest.Add([pscustomobject]@{
        Timestamp = (Get-Date).ToString('s')
        Artifact  = $Artifact
        Source    = $Source
        Tool      = $Tool
        Output    = $Output
        Status    = $Status
        Message   = $Message
    })

    if (-not $DryRun) {
        # Écriture incrémentale : le manifest reste disponible même si une
        # étape ultérieure provoque une erreur non prévue.
        $Manifest | Export-Csv -Path $ManifestPath -NoTypeInformation -Encoding UTF8
    }
}

function Find-Tool {
    param([Parameter(Mandatory)][string]$Name)
    $candidate = Get-ChildItem -Path $ToolsRoot -Filter $Name -File -Recurse -ErrorAction SilentlyContinue |
        Select-Object -First 1
    if ($candidate) { return $candidate.FullName }
    return $null
}

function Test-ParserSource {
    param([Parameter(Mandatory)][string]$Source)

    # Les flux NTFS nommés utilisés par MFTECmd (par exemple
    # $UsnJrnl:$J et $Secure:$SDS) ne sont pas des chemins ordinaires.
    # Test-Path peut lever NotSupportedException sur ces chemins alors
    # que MFTECmd sait les ouvrir. On laisse donc le parseur les valider.
    if ($Source -match '^[A-Za-z]:\\.+:[^\\]+$') {
        return $true
    }

    try {
        return [bool](Test-Path -LiteralPath $Source -ErrorAction Stop)
    }
    catch {
        return $false
    }
}

function Invoke-Parser {
    param(
        [Parameter(Mandatory)][string]$Artifact,
        [Parameter(Mandatory)][string]$Source,
        [Parameter(Mandatory)][string]$ToolName,
        [Parameter(Mandatory)][string]$Output,
        [Parameter(Mandatory)][string[]]$Arguments
    )

    if (-not (Test-ParserSource -Source $Source)) {
        Add-Manifest $Artifact $Source $ToolName $Output 'Skipped' 'Source absente ou inaccessible'
        return
    }

    $tool = Find-Tool $ToolName
    if (-not $tool) {
        Add-Manifest $Artifact $Source $ToolName $Output 'Skipped' 'Outil introuvable'
        return
    }

    $safeName = ($Artifact -replace '[^A-Za-z0-9_-]', '_')
    $log = Join-Path $Logs "$safeName.log"
    $commandLine = '"{0}" {1}' -f $tool, (($Arguments | ForEach-Object { '"' + $_ + '"' }) -join ' ')

    if ($DryRun) {
        Write-Host "[DryRun] $commandLine"
        Add-Manifest $Artifact $Source $tool $Output 'DryRun' $commandLine
        return
    }

    try {
        "COMMAND: $commandLine" | Set-Content -Path $log -Encoding UTF8
        & $tool @Arguments 2>&1 | Tee-Object -FilePath $log -Append
        $exit = $LASTEXITCODE
        if ($exit -eq 0 -or $null -eq $exit) {
            Add-Manifest $Artifact $Source $tool $Output 'Completed'
        } else {
            Add-Manifest $Artifact $Source $tool $Output 'Failed' "Exit code: $exit"
        }
    }
    catch {
        $_ | Out-String | Add-Content -Path $log
        Add-Manifest $Artifact $Source $tool $Output 'Failed' $_.Exception.Message
    }
}

function Copy-Artifact {
    param(
        [Parameter(Mandatory)][string]$Artifact,
        [Parameter(Mandatory)][string]$Source,
        [Parameter(Mandatory)][string]$Destination
    )

    if (-not (Test-Path -LiteralPath $Source)) {
        Add-Manifest $Artifact $Source 'Copy-Item' $Destination 'Skipped' 'Source absente'
        return
    }

    if ($DryRun) {
        Write-Host "[DryRun] Copy-Item '$Source' -> '$Destination'"
        Add-Manifest $Artifact $Source 'Copy-Item' $Destination 'DryRun'
        return
    }

    try {
        New-Item -ItemType Directory -Force -Path $Destination | Out-Null
        $sourceItem = Get-Item -LiteralPath $Source -Force
        if ($sourceItem.PSIsContainer) {
            # Copier le contenu dans la destination exacte évite par exemple
            # Extensions\Extensions lorsque la destination porte déjà ce nom.
            Get-ChildItem -LiteralPath $Source -Force | Copy-Item -Destination $Destination -Recurse -Force
        } else {
            Copy-Item -LiteralPath $Source -Destination $Destination -Force
        }
        Add-Manifest $Artifact $Source 'Copy-Item' $Destination 'Completed'
    }
    catch {
        Add-Manifest $Artifact $Source 'Copy-Item' $Destination 'Failed' $_.Exception.Message
    }
}

function Export-RegistryHives {
    $registryOut = Join-Path $Exports 'Registry'
    if (-not $DryRun) {
        New-Item -ItemType Directory -Force -Path $registryOut | Out-Null
    }

    $systemConfig = "$MountRoot\Windows\System32\config"
    foreach ($name in @('SYSTEM', 'SOFTWARE', 'SAM', 'SECURITY', 'DEFAULT')) {
        foreach ($suffix in @('', '.LOG1', '.LOG2')) {
            Copy-Artifact "Registry_$name$suffix" (Join-Path $systemConfig "$name$suffix") $registryOut
        }
    }

    $amcacheDir = Join-Path $registryOut 'Amcache'
    foreach ($name in @('Amcache.hve', 'Amcache.hve.LOG1', 'Amcache.hve.LOG2')) {
        Copy-Artifact "Registry_$name" "$MountRoot\Windows\AppCompat\Programs\$name" $amcacheDir
    }

    $usersRoot = "$MountRoot\Users"
    if (Test-Path -LiteralPath $usersRoot) {
        foreach ($user in Get-ChildItem -LiteralPath $usersRoot -Directory -Force) {
            if ($user.Name -in @('All Users', 'Default', 'Default User', 'Public')) { continue }
            $userOut = Join-Path $registryOut $user.Name
            foreach ($name in @('NTUSER.DAT', 'NTUSER.DAT.LOG1', 'NTUSER.DAT.LOG2')) {
                Copy-Artifact "Registry_$($user.Name)_$name" (Join-Path $user.FullName $name) $userOut
            }
            $usrClass = Join-Path $user.FullName 'AppData\Local\Microsoft\Windows'
            foreach ($name in @('UsrClass.dat', 'UsrClass.dat.LOG1', 'UsrClass.dat.LOG2')) {
                Copy-Artifact "Registry_$($user.Name)_$name" (Join-Path $usrClass $name) $userOut
            }
        }
    }
    return $registryOut
}


function Export-ChromiumArtifacts {
    param(
        [Parameter(Mandatory)][string]$UserName,
        [Parameter(Mandatory)][string]$BrowserName,
        [Parameter(Mandatory)][string]$UserDataRoot,
        [Parameter(Mandatory)][string]$DestinationRoot
    )

    if (-not (Test-Path -LiteralPath $UserDataRoot)) {
        Add-Manifest "Browser_${UserName}_${BrowserName}" $UserDataRoot 'Copy-Item' $DestinationRoot 'Skipped' 'Profil navigateur absent'
        return
    }

    Copy-Artifact "Browser_${UserName}_${BrowserName}_LocalState" (Join-Path $UserDataRoot 'Local State') $DestinationRoot

    $profiles = Get-ChildItem -LiteralPath $UserDataRoot -Directory -Force -ErrorAction SilentlyContinue |
        Where-Object { $_.Name -eq 'Default' -or $_.Name -like 'Profile *' -or $_.Name -eq 'Guest Profile' }

    $files = @(
        'History', 'History-wal', 'History-shm',
        'Cookies', 'Cookies-wal', 'Cookies-shm',
        'Network\Cookies', 'Network\Cookies-wal', 'Network\Cookies-shm',
        'Login Data', 'Login Data-wal', 'Login Data-shm',
        'Web Data', 'Web Data-wal', 'Web Data-shm',
        'Bookmarks', 'Bookmarks.bak', 'Preferences', 'Secure Preferences',
        'Favicons', 'Favicons-wal', 'Favicons-shm', 'Top Sites', 'Shortcuts'
    )
    $directories = @('Extensions', 'Sessions', 'Session Storage', 'Local Storage')

    foreach ($profile in $profiles) {
        $profileOut = Join-Path $DestinationRoot $profile.Name
        foreach ($relative in $files) {
            Copy-Artifact "Browser_${UserName}_${BrowserName}_$($profile.Name)_$relative" (Join-Path $profile.FullName $relative) $profileOut
        }
        foreach ($relative in $directories) {
            Copy-Artifact "Browser_${UserName}_${BrowserName}_$($profile.Name)_$relative" (Join-Path $profile.FullName $relative) (Join-Path $profileOut $relative)
        }
    }
}

function Export-FirefoxArtifacts {
    param(
        [Parameter(Mandatory)][string]$UserName,
        [Parameter(Mandatory)][string]$ProfilesRoot,
        [Parameter(Mandatory)][string]$DestinationRoot
    )

    if (-not (Test-Path -LiteralPath $ProfilesRoot)) {
        Add-Manifest "Browser_${UserName}_Firefox" $ProfilesRoot 'Copy-Item' $DestinationRoot 'Skipped' 'Profil navigateur absent'
        return
    }

    $files = @(
        'places.sqlite', 'places.sqlite-wal', 'places.sqlite-shm',
        'cookies.sqlite', 'cookies.sqlite-wal', 'cookies.sqlite-shm',
        'formhistory.sqlite', 'favicons.sqlite', 'permissions.sqlite',
        'content-prefs.sqlite', 'logins.json', 'key4.db', 'extensions.json',
        'sessionCheckpoints.json', 'sessionstore.jsonlz4'
    )
    $directories = @('sessionstore-backups', 'storage')

    foreach ($profile in Get-ChildItem -LiteralPath $ProfilesRoot -Directory -Force -ErrorAction SilentlyContinue) {
        $profileOut = Join-Path $DestinationRoot $profile.Name
        foreach ($relative in $files) {
            Copy-Artifact "Browser_${UserName}_Firefox_$($profile.Name)_$relative" (Join-Path $profile.FullName $relative) $profileOut
        }
        foreach ($relative in $directories) {
            Copy-Artifact "Browser_${UserName}_Firefox_$($profile.Name)_$relative" (Join-Path $profile.FullName $relative) (Join-Path $profileOut $relative)
        }
    }
}

function Export-UserArtifacts {
    $usersRoot = "$MountRoot\Users"
    if (-not (Test-Path -LiteralPath $usersRoot)) { return }

    foreach ($user in Get-ChildItem -LiteralPath $usersRoot -Directory -Force) {
        if ($user.Name -in @('All Users', 'Default', 'Default User', 'Public')) { continue }

        $recent = Join-Path $user.FullName 'AppData\Roaming\Microsoft\Windows\Recent'
        Invoke-Parser "LNK_$($user.Name)" $recent 'LECmd.exe' (Join-Path $Parsed "05_UserActivity\LNK\$($user.Name)") @(
            '-d', $recent, '--csv', (Join-Path $Parsed "05_UserActivity\LNK\$($user.Name)")
        )

        $auto = Join-Path $recent 'AutomaticDestinations'
        Invoke-Parser "JumpLists_Auto_$($user.Name)" $auto 'JLECmd.exe' (Join-Path $Parsed "05_UserActivity\JumpLists\$($user.Name)\Automatic") @(
            '-d', $auto, '--csv', (Join-Path $Parsed "05_UserActivity\JumpLists\$($user.Name)\Automatic")
        )

        $custom = Join-Path $recent 'CustomDestinations'
        Invoke-Parser "JumpLists_Custom_$($user.Name)" $custom 'JLECmd.exe' (Join-Path $Parsed "05_UserActivity\JumpLists\$($user.Name)\Custom") @(
            '-d', $custom, '--csv', (Join-Path $Parsed "05_UserActivity\JumpLists\$($user.Name)\Custom")
        )

        if ($Profile -eq 'Full') {
            $timelineRoots = Get-ChildItem -Path (Join-Path $user.FullName 'AppData\Local\ConnectedDevicesPlatform') -Filter 'ActivitiesCache.db' -File -Recurse -ErrorAction SilentlyContinue
            $counter = 0
            foreach ($db in $timelineRoots) {
                $counter++
                $timelineOut = Join-Path $Parsed "03_Execution\WindowsTimeline\$($user.Name)\$counter"
                Invoke-Parser "WindowsTimeline_$($user.Name)_$counter" $db.FullName 'WxTCmd.exe' $timelineOut @(
                    '-f', $db.FullName, '--csv', $timelineOut
                )
            }

            $browserOut = Join-Path $Exports "Browsers\$($user.Name)"
            Export-ChromiumArtifacts $user.Name 'Chrome' (Join-Path $user.FullName 'AppData\Local\Google\Chrome\User Data') (Join-Path $browserOut 'Chrome')
            Export-ChromiumArtifacts $user.Name 'Edge' (Join-Path $user.FullName 'AppData\Local\Microsoft\Edge\User Data') (Join-Path $browserOut 'Edge')
            Export-ChromiumArtifacts $user.Name 'Brave' (Join-Path $user.FullName 'AppData\Local\BraveSoftware\Brave-Browser\User Data') (Join-Path $browserOut 'Brave')
            Export-FirefoxArtifacts $user.Name (Join-Path $user.FullName 'AppData\Roaming\Mozilla\Firefox\Profiles') (Join-Path $browserOut 'Firefox')

            Copy-Artifact "PSReadLine_$($user.Name)" (Join-Path $user.FullName 'AppData\Roaming\Microsoft\Windows\PowerShell\PSReadLine\ConsoleHost_history.txt') (Join-Path $Parsed "06_SystemActivity\PowerShell\$($user.Name)")
            Copy-Artifact "WER_User_$($user.Name)" (Join-Path $user.FullName 'AppData\Local\Microsoft\Windows\WER') (Join-Path $Parsed "06_SystemActivity\WER\$($user.Name)")
            Copy-Artifact "Caches_$($user.Name)" (Join-Path $user.FullName 'AppData\Local\Microsoft\Windows\Explorer') (Join-Path $Exports "Caches\$($user.Name)")
            Copy-Artifact "OneDrive_$($user.Name)" (Join-Path $user.FullName 'AppData\Local\Microsoft\OneDrive\logs') (Join-Path $Parsed "09_Specialized\Cloud\OneDrive\$($user.Name)")
        }
    }
}

# Core NTFS parsing
Invoke-Parser 'MFT' "$MountRoot\`$MFT" 'MFTECmd.exe' (Join-Path $Parsed '01_NTFS\MFT') @('-f', "$MountRoot\`$MFT", '--csv', (Join-Path $Parsed '01_NTFS\MFT'))
Invoke-Parser 'USN' "$MountRoot\`$Extend\`$UsnJrnl:`$J" 'MFTECmd.exe' (Join-Path $Parsed '01_NTFS\USN') @('-f', "$MountRoot\`$Extend\`$UsnJrnl:`$J", '--csv', (Join-Path $Parsed '01_NTFS\USN'))
Invoke-Parser 'LogFile' "$MountRoot\`$LogFile" 'MFTECmd.exe' (Join-Path $Parsed '01_NTFS\LogFile') @('-f', "$MountRoot\`$LogFile", '--csv', (Join-Path $Parsed '01_NTFS\LogFile'))
Invoke-Parser 'Boot' "$MountRoot\`$Boot" 'MFTECmd.exe' (Join-Path $Parsed '01_NTFS\Boot') @('-f', "$MountRoot\`$Boot", '--csv', (Join-Path $Parsed '01_NTFS\Boot'))
Invoke-Parser 'SDS' "$MountRoot\`$Secure:`$SDS" 'MFTECmd.exe' (Join-Path $Parsed '01_NTFS\SDS') @('-f', "$MountRoot\`$Secure:`$SDS", '--csv', (Join-Path $Parsed '01_NTFS\SDS'))

# Registry and execution
$registryExport = Export-RegistryHives

if (-not $RECmdBatch) {
    $detectedBatch = Get-ChildItem -Path $ToolsRoot -Filter 'DFIRBatch.reb' -File -Recurse -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($detectedBatch) { $RECmdBatch = $detectedBatch.FullName }
}
if ($RECmdBatch -and (Test-Path -LiteralPath $RECmdBatch)) {
    Invoke-Parser 'Registry_RECmd' $registryExport 'RECmd.exe' (Join-Path $Parsed '02_Registry\RECmd') @('-d', $registryExport, '--bn', $RECmdBatch, '--csv', (Join-Path $Parsed '02_Registry\RECmd'))
} else {
    Add-Manifest 'Registry_RECmd' $registryExport 'RECmd.exe' (Join-Path $Parsed '02_Registry\RECmd') 'Skipped' 'Aucun batch RECmd fourni ou détecté'
}

Invoke-Parser 'ShellBags' $registryExport 'SBECmd.exe' (Join-Path $Parsed '02_Registry\ShellBags') @('-d', $registryExport, '--csv', (Join-Path $Parsed '02_Registry\ShellBags'), '--dedupe')
Invoke-Parser 'Prefetch' "$MountRoot\Windows\Prefetch" 'PECmd.exe' (Join-Path $Parsed '03_Execution\Prefetch') @('-d', "$MountRoot\Windows\Prefetch", '--csv', (Join-Path $Parsed '03_Execution\Prefetch'))
Invoke-Parser 'Amcache' "$MountRoot\Windows\AppCompat\Programs\Amcache.hve" 'AmcacheParser.exe' (Join-Path $Parsed '03_Execution\Amcache') @('-f', "$MountRoot\Windows\AppCompat\Programs\Amcache.hve", '--csv', (Join-Path $Parsed '03_Execution\Amcache'))
Invoke-Parser 'ShimCache' "$MountRoot\Windows\System32\config\SYSTEM" 'AppCompatCacheParser.exe' (Join-Path $Parsed '03_Execution\ShimCache') @('-f', "$MountRoot\Windows\System32\config\SYSTEM", '--csv', (Join-Path $Parsed '03_Execution\ShimCache'))
Invoke-Parser 'RecentFileCache' "$MountRoot\Windows\AppCompat\Programs\RecentFileCache.bcf" 'RecentFileCacheParser.exe' (Join-Path $Parsed '03_Execution\RecentFileCache') @('-f', "$MountRoot\Windows\AppCompat\Programs\RecentFileCache.bcf", '--csv', (Join-Path $Parsed '03_Execution\RecentFileCache'))

# EVTX, user activity, recycle bin
Invoke-Parser 'EventLogs' "$MountRoot\Windows\System32\winevt\Logs" 'EvtxECmd.exe' (Join-Path $Parsed '04_EventLogs\EvtxECmd') @('-d', "$MountRoot\Windows\System32\winevt\Logs", '--csv', (Join-Path $Parsed '04_EventLogs\EvtxECmd'))
Export-UserArtifacts
Invoke-Parser 'RecycleBin' "$MountRoot\`$Recycle.Bin" 'RBCmd.exe' (Join-Path $Parsed '05_UserActivity\RecycleBin') @('-d', "$MountRoot\`$Recycle.Bin", '--csv', (Join-Path $Parsed '05_UserActivity\RecycleBin'))

if ($Profile -eq 'Full') {
    Invoke-Parser 'SRUM' "$MountRoot\Windows\System32\sru\SRUDB.dat" 'SrumECmd.exe' (Join-Path $Parsed '06_SystemActivity\SRUM') @(
        '-f', "$MountRoot\Windows\System32\sru\SRUDB.dat",
        '-r', "$MountRoot\Windows\System32\config\SOFTWARE",
        '--csv', (Join-Path $Parsed '06_SystemActivity\SRUM')
    )

    Invoke-Parser 'SUM' "$MountRoot\Windows\System32\LogFiles\SUM" 'SumECmd.exe' (Join-Path $Parsed '08_Server\SUM') @('-d', "$MountRoot\Windows\System32\LogFiles\SUM", '--csv', (Join-Path $Parsed '08_Server\SUM'))

    $browserExports = Join-Path $Exports 'Browsers'
    if (Test-Path -LiteralPath $browserExports) {
        Invoke-Parser 'SQLite_Hunt' $browserExports 'SQLECmd.exe' (Join-Path $Parsed '05_UserActivity\Browsers\SQLite_Hunt') @('-d', $browserExports, '--hunt', '--csv', (Join-Path $Parsed '05_UserActivity\Browsers\SQLite_Hunt'))
    }

    Copy-Artifact 'ScheduledTasks' "$MountRoot\Windows\System32\Tasks" (Join-Path $Parsed '06_SystemActivity\ScheduledTasks\Files')
    Copy-Artifact 'WER_System' "$MountRoot\ProgramData\Microsoft\Windows\WER" (Join-Path $Parsed '06_SystemActivity\WER\System')
    Copy-Artifact 'Defender_Support' "$MountRoot\ProgramData\Microsoft\Windows Defender\Support" (Join-Path $Parsed '06_SystemActivity\Defender\Support')
    Copy-Artifact 'Defender_History' "$MountRoot\ProgramData\Microsoft\Windows Defender\Scans\History\Service" (Join-Path $Parsed '06_SystemActivity\Defender\History')
    Copy-Artifact 'BITS' "$MountRoot\ProgramData\Microsoft\Network\Downloader" (Join-Path $Parsed '09_Specialized\BITS')
    Copy-Artifact 'WindowsSearch' "$MountRoot\ProgramData\Microsoft\Search\Data\Applications\Windows" (Join-Path $Parsed '09_Specialized\Search')
    Copy-Artifact 'FirewallLog' "$MountRoot\Windows\System32\LogFiles\Firewall" (Join-Path $Parsed '07_Network\Firewall')
    Copy-Artifact 'WLANProfiles' "$MountRoot\ProgramData\Microsoft\Wlansvc\Profiles\Interfaces" (Join-Path $Parsed '07_Network\WLAN')
    Copy-Artifact 'IIS' "$MountRoot\inetpub\logs\LogFiles" (Join-Path $Parsed '08_Server\IIS')
    Copy-Artifact 'SetupAPI' "$MountRoot\Windows\INF" (Join-Path $Parsed '06_SystemActivity\Installation\INF')
    Copy-Artifact 'Panther' "$MountRoot\Windows\Panther" (Join-Path $Parsed '06_SystemActivity\Installation\Panther')
    Copy-Artifact 'CBS' "$MountRoot\Windows\Logs\CBS" (Join-Path $Parsed '06_SystemActivity\Installation\CBS')
    Copy-Artifact 'DISM' "$MountRoot\Windows\Logs\DISM" (Join-Path $Parsed '06_SystemActivity\Installation\DISM')
}

if ($DryRun) {
    Write-Host "Dry run terminé : aucune sortie, aucun log et aucun manifest n'ont été écrits. Étapes recensées : $($Manifest.Count)."
} else {
    $Manifest | Export-Csv -Path $ManifestPath -NoTypeInformation -Encoding UTF8
    Write-Host "Parsing terminé. Manifest : $ManifestPath"
}
