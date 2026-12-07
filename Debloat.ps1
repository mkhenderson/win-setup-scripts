#requires -version 5.1
<#
    Debloat.ps1
    Pick which built-in Windows apps to remove. Nothing is removed until you
    confirm, and only the items you choose get touched.

    GUI (default):   right-click the file and "Run with PowerShell", or
                     powershell -ExecutionPolicy Bypass -File .\Debloat.ps1

    Console menu:    .\Debloat.ps1 -NoGui
    No prompts:      .\Debloat.ps1 -Recommended        (removes the recommended set)
                     add -SkipRestorePoint to skip the restore point.

    It needs admin rights and will ask for them.
#>

param(
    [switch]$NoGui,
    [switch]$Recommended,
    [switch]$SkipRestorePoint
)

# The list of stuff we're willing to offer for removal. Only packages that
# are safe to lose for most people are in here. Anything essential (the Store,
# Terminal, Calculator, Photos, Snipping Tool, Windows Security, the .NET and
# VC runtimes) is deliberately left out so it can't be removed by accident.
#
# Recommended = removed by default. Tiers mirror what the community treats as
# safe vs risky (Raphire/Win11Debloat and ChrisTitusTech/winutil):
#   - clearly unused Microsoft and preinstalled third-party promo/info apps are
#     on by default
#   - apps that hold your data (Sticky Notes, Mail, OneNote, Journal) are off
#   - things people often use are off by default (Xbox, Phone Link, Media Player,
#     Clipchamp, Power Automate, the new unified Teams)
#   - Get Help and Bing Search are off because removal can error or affect Start
#     menu search
#   - all OEM apps are off: the driver/firmware utilities (Lenovo Vantage, Dell
#     SupportAssist) and the OEM promo apps alike
$catalog = @(
    [pscustomobject]@{ Group='Bing and news'; Match='Microsoft.BingNews';                    Label='Microsoft News';              Recommended=$true }
    [pscustomobject]@{ Group='Bing and news'; Match='Microsoft.News';                        Label='News';                        Recommended=$true }
    [pscustomobject]@{ Group='Bing and news'; Match='Microsoft.BingWeather';                 Label='Weather';                     Recommended=$true }
    [pscustomobject]@{ Group='Bing and news'; Match='Microsoft.BingFinance';                 Label='Finance / Money';             Recommended=$true }
    [pscustomobject]@{ Group='Bing and news'; Match='Microsoft.BingSports';                  Label='Sports';                      Recommended=$true }
    [pscustomobject]@{ Group='Bing and news'; Match='Microsoft.BingTravel';                  Label='Travel';                      Recommended=$true }
    [pscustomobject]@{ Group='Bing and news'; Match='Microsoft.BingHealthAndFitness';        Label='Health and Fitness';          Recommended=$true }
    [pscustomobject]@{ Group='Bing and news'; Match='Microsoft.BingFoodAndDrink';            Label='Food and Drink';              Recommended=$true }
    [pscustomobject]@{ Group='Bing and news'; Match='Microsoft.BingSearch';                  Label='Bing web search (can affect Start search)'; Recommended=$false }

    [pscustomobject]@{ Group='3D and VR';     Match='Microsoft.3DBuilder';                   Label='3D Builder';                  Recommended=$true }
    [pscustomobject]@{ Group='3D and VR';     Match='Microsoft.Microsoft3DViewer';           Label='3D Viewer';                   Recommended=$true }
    [pscustomobject]@{ Group='3D and VR';     Match='Microsoft.Print3D';                     Label='Print 3D';                    Recommended=$true }
    [pscustomobject]@{ Group='3D and VR';     Match='Microsoft.MixedReality.Portal';         Label='Mixed Reality Portal';        Recommended=$true }

    [pscustomobject]@{ Group='Office and productivity'; Match='Microsoft.MicrosoftOfficeHub';   Label='Office / Microsoft 365 hub';  Recommended=$true }
    [pscustomobject]@{ Group='Office and productivity'; Match='Microsoft.Office.Sway';          Label='Sway';                        Recommended=$true }
    [pscustomobject]@{ Group='Office and productivity'; Match='Microsoft.MicrosoftPowerBIForWindows'; Label='Power BI';              Recommended=$true }
    [pscustomobject]@{ Group='Office and productivity'; Match='Microsoft.PowerAutomateDesktop';  Label='Power Automate (may hold local flows)'; Recommended=$false }
    [pscustomobject]@{ Group='Office and productivity'; Match='Clipchamp.Clipchamp';            Label='Clipchamp video editor (may hold projects)'; Recommended=$false }
    [pscustomobject]@{ Group='Office and productivity'; Match='Microsoft.MicrosoftJournal';     Label='Journal (holds notebooks)';   Recommended=$false }
    [pscustomobject]@{ Group='Office and productivity'; Match='Microsoft.Office.OneNote';       Label='OneNote (store version, may hold notes)'; Recommended=$false }
    [pscustomobject]@{ Group='Office and productivity'; Match='Microsoft.MicrosoftStickyNotes'; Label='Sticky Notes (holds your notes)';         Recommended=$false }
    [pscustomobject]@{ Group='Office and productivity'; Match='Microsoft.Todos';                Label='Microsoft To Do';             Recommended=$false }
    [pscustomobject]@{ Group='Office and productivity'; Match='Microsoft.M365Companions';       Label='Microsoft 365 companion apps'; Recommended=$false }
    [pscustomobject]@{ Group='Office and productivity'; Match='Microsoft.OneDriveSync';         Label='OneDrive (syncing stops, cloud files stay online)'; Recommended=$false }

    [pscustomobject]@{ Group='Help and system'; Match='Microsoft.Getstarted';                Label='Tips';                        Recommended=$true }
    [pscustomobject]@{ Group='Help and system'; Match='Microsoft.WindowsFeedbackHub';        Label='Feedback Hub';                Recommended=$true }
    [pscustomobject]@{ Group='Help and system'; Match='Microsoft.NetworkSpeedTest';          Label='Network Speed Test';          Recommended=$true }
    [pscustomobject]@{ Group='Help and system'; Match='Microsoft.OneConnect';                Label='Mobile Plans / Paid Wi-Fi';   Recommended=$true }
    [pscustomobject]@{ Group='Help and system'; Match='Microsoft.Messaging';                 Label='Messaging';                   Recommended=$true }
    [pscustomobject]@{ Group='Help and system'; Match='Microsoft.GetHelp';                   Label='Get Help (removal can error)';Recommended=$false }
    [pscustomobject]@{ Group='Help and system'; Match='MicrosoftCorporationII.QuickAssist';  Label='Quick Assist (remote help)';  Recommended=$false }
    [pscustomobject]@{ Group='Help and system'; Match='MicrosoftCorporationII.MicrosoftFamily'; Label='Family Safety';            Recommended=$false }
    [pscustomobject]@{ Group='Help and system'; Match='Microsoft.Windows.DevHome';           Label='Dev Home (retired by Microsoft)'; Recommended=$false }
    [pscustomobject]@{ Group='Help and system'; Match='MicrosoftCorporationII.WindowsHDRCalibration'; Label='Windows HDR Calibration'; Recommended=$false }

    [pscustomobject]@{ Group='Communication'; Match='Microsoft.People';                      Label='People';                      Recommended=$true }
    [pscustomobject]@{ Group='Communication'; Match='MicrosoftTeams';                        Label='Teams (personal)';            Recommended=$true }
    [pscustomobject]@{ Group='Communication'; Match='MSTeams';                               Label='Teams (new unified app, may be your work client)'; Recommended=$false }
    [pscustomobject]@{ Group='Communication'; Match='Microsoft.SkypeApp';                    Label='Skype';                       Recommended=$true }
    [pscustomobject]@{ Group='Communication'; Match='Microsoft.YourPhone';                   Label='Phone Link';                  Recommended=$false }
    [pscustomobject]@{ Group='Communication'; Match='MicrosoftWindows.CrossDevice';          Label='Cross Device (Phone Link needs this)'; Recommended=$false }
    [pscustomobject]@{ Group='Communication'; Match='Microsoft.windowscommunicationsapps';   Label='Mail and Calendar (holds accounts)'; Recommended=$false }

    [pscustomobject]@{ Group='Media';  Match='Microsoft.ZuneMusic';                          Label='Media Player (Groove)';       Recommended=$false }
    [pscustomobject]@{ Group='Media';  Match='Microsoft.ZuneVideo';                          Label='Movies and TV';               Recommended=$false }
    [pscustomobject]@{ Group='Media';  Match='Microsoft.WindowsSoundRecorder';               Label='Sound Recorder';              Recommended=$false }

    [pscustomobject]@{ Group='Maps and games'; Match='Microsoft.WindowsMaps';                Label='Maps';                        Recommended=$true }
    [pscustomobject]@{ Group='Maps and games'; Match='Microsoft.MicrosoftSolitaireCollection';Label='Solitaire Collection';       Recommended=$true }
    [pscustomobject]@{ Group='Maps and games'; Match='Microsoft.549981C3F5F10';              Label='Cortana';                     Recommended=$true }
    [pscustomobject]@{ Group='Maps and games'; Match='Microsoft.WindowsAlarms';              Label='Clock / Alarms';              Recommended=$false }

    [pscustomobject]@{ Group='AI features'; Match='Microsoft.Copilot';                       Label='Copilot';                     Recommended=$false }
    [pscustomobject]@{ Group='AI features'; Match='Microsoft.Windows.AIHub';                 Label='AI Hub';                      Recommended=$false }

    [pscustomobject]@{ Group='Xbox and gaming'; Match='Microsoft.GamingApp';                 Label='Xbox app';                    Recommended=$false }
    [pscustomobject]@{ Group='Xbox and gaming'; Match='Microsoft.XboxApp';                   Label='Xbox Console Companion (old)';Recommended=$false }
    [pscustomobject]@{ Group='Xbox and gaming'; Match='Microsoft.XboxGamingOverlay';         Label='Xbox Game Bar';               Recommended=$false }
    [pscustomobject]@{ Group='Xbox and gaming'; Match='Microsoft.XboxGameOverlay';           Label='Xbox Game overlay';           Recommended=$false }
    [pscustomobject]@{ Group='Xbox and gaming'; Match='Microsoft.XboxSpeechToTextOverlay';   Label='Xbox speech-to-text overlay'; Recommended=$false }
    [pscustomobject]@{ Group='Xbox and gaming'; Match='Microsoft.Xbox.TCUI';                 Label='Xbox live UI';                Recommended=$false }

    [pscustomobject]@{ Group='Preinstalled third-party'; Match='king.com.CandyCrushSaga';        Label='Candy Crush Saga';        Recommended=$true }
    [pscustomobject]@{ Group='Preinstalled third-party'; Match='king.com.CandyCrushSodaSaga';    Label='Candy Crush Soda Saga';   Recommended=$true }
    [pscustomobject]@{ Group='Preinstalled third-party'; Match='king.com.BubbleWitch3Saga';      Label='Bubble Witch 3 Saga';     Recommended=$true }
    [pscustomobject]@{ Group='Preinstalled third-party'; Match='SpotifyAB.SpotifyMusic';         Label='Spotify (promo)';         Recommended=$true }
    [pscustomobject]@{ Group='Preinstalled third-party'; Match='Disney.37853FC22B2CE';           Label='Disney+';                 Recommended=$true }
    [pscustomobject]@{ Group='Preinstalled third-party'; Match='4DF9E0F8.Netflix';               Label='Netflix';                 Recommended=$true }
    [pscustomobject]@{ Group='Preinstalled third-party'; Match='AmazonVideo.PrimeVideo';         Label='Prime Video';             Recommended=$true }
    [pscustomobject]@{ Group='Preinstalled third-party'; Match='Amazon.com.Amazon';              Label='Amazon';                  Recommended=$true }
    [pscustomobject]@{ Group='Preinstalled third-party'; Match='BytedancePte.Ltd.TikTok';        Label='TikTok';                  Recommended=$true }
    [pscustomobject]@{ Group='Preinstalled third-party'; Match='FACEBOOK.FACEBOOK';              Label='Facebook';                Recommended=$true }
    [pscustomobject]@{ Group='Preinstalled third-party'; Match='Facebook.Instagram';             Label='Instagram';               Recommended=$true }
    [pscustomobject]@{ Group='Preinstalled third-party'; Match='LinkedInforWindows';             Label='LinkedIn';                Recommended=$true }
    [pscustomobject]@{ Group='Preinstalled third-party'; Match='Duolingo-LearnLanguagesforFree'; Label='Duolingo';                Recommended=$true }
    [pscustomobject]@{ Group='Preinstalled third-party'; Match='Flipboard';                      Label='Flipboard';               Recommended=$true }
    [pscustomobject]@{ Group='Preinstalled third-party'; Match='WinZipUniversal';                Label='WinZip';                  Recommended=$true }

    [pscustomobject]@{ Group='OEM (HP)'; Match='AD2F1837.HPJumpStarts';                      Label='HP JumpStarts';               Recommended=$false }
    [pscustomobject]@{ Group='OEM (HP)'; Match='AD2F1837.HPWelcome';                         Label='HP Welcome';                  Recommended=$false }
    [pscustomobject]@{ Group='OEM (HP)'; Match='AD2F1837.myHP';                              Label='myHP';                        Recommended=$false }
    [pscustomobject]@{ Group='OEM (HP)'; Match='AD2F1837.HPConnectedMusic';                  Label='HP Connected Music';          Recommended=$false }
    [pscustomobject]@{ Group='OEM (HP)'; Match='AD2F1837.HPConnectedPhotopoweredbySnapfish'; Label='HP Connected Photo';          Recommended=$false }
    [pscustomobject]@{ Group='OEM (HP)'; Match='AD2F1837.HPRegistration';                    Label='HP Registration';             Recommended=$false }
    [pscustomobject]@{ Group='OEM (HP)'; Match='AD2F1837.HPSupportAssistant';               Label='HP Support Assistant (updates drivers)'; Recommended=$false }

    [pscustomobject]@{ Group='OEM (Dell)'; Match='DellInc.DellDigitalDelivery';             Label='Dell Digital Delivery (delivers purchased software)'; Recommended=$false }
    [pscustomobject]@{ Group='OEM (Dell)'; Match='DellInc.DellMobileConnect';               Label='Dell Mobile Connect';         Recommended=$false }
    [pscustomobject]@{ Group='OEM (Dell)'; Match='DellInc.DellSupportAssistforPCs';         Label='Dell SupportAssist (updates drivers)'; Recommended=$false }

    [pscustomobject]@{ Group='OEM (Lenovo)'; Match='E046963F.LenovoCompanion';              Label='Lenovo Vantage (manages firmware/battery)'; Recommended=$false }
    [pscustomobject]@{ Group='OEM (Lenovo)'; Match='LenovoCompanyLimited.LenovoVantageService'; Label='Lenovo Vantage Service';  Recommended=$false }
)

# Never offered anywhere, including the GUI's "other installed apps" list.
$protected = @(
    'Microsoft.WindowsStore', 'Microsoft.WindowsTerminal', 'Microsoft.WindowsCalculator',
    'Microsoft.Windows.Photos', 'Microsoft.ScreenSketch', 'Microsoft.SecHealthUI',
    'Microsoft.WindowsCamera', 'Microsoft.WindowsNotepad', 'Microsoft.Paint',
    'Microsoft.DesktopAppInstaller', 'Microsoft.XboxIdentityProvider'
)

# Packages Windows or other apps lean on: codecs, runtimes, Store and winget
# plumbing, Edge, language packs, Office's helper parts, and features that belong
# in Windows Features instead. Kept out of the "other installed apps" list too.
$dependencyPatterns = @(
    'Microsoft.VCLibs*', 'Microsoft.UI.Xaml*', 'Microsoft.NET.*',
    'Microsoft.WindowsAppRuntime*', 'Microsoft.WinAppRuntime*', 'MicrosoftCorporationII.WinAppRuntime*',
    'Microsoft.Services.Store.Engagement', 'Microsoft.StorePurchaseApp', 'Microsoft.Winget.Source',
    'Microsoft.GamingServices', 'Microsoft.MicrosoftEdge*',
    'Microsoft.LanguageExperiencePack*', 'Microsoft.Ink.Handwriting*',
    '*VideoExtension*', '*ImageExtension*', 'Microsoft.WebMediaExtensions',
    'Microsoft.Office.ActionsServer', 'Microsoft.OfficePushNotificationUtility', 'aimgr',
    'MicrosoftCorporationII.WindowsSubsystemForLinux', 'MicrosoftWindows.WindowsSandbox'
)

# relaunch this script as admin if it isn't already, keeping whatever switches were passed
# returns $true if it had to relaunch, so this copy can stop
function Request-Admin {
    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = New-Object Security.Principal.WindowsPrincipal($identity)
    if ($principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
        return $false
    }

    $arguments = "-ExecutionPolicy Bypass -NoProfile -File `"$PSCommandPath`""
    if ($NoGui) {
        $arguments += " -NoGui"
    }
    if ($Recommended) {
        $arguments += " -Recommended"
    }
    if ($SkipRestorePoint) {
        $arguments += " -SkipRestorePoint"
    }
    Start-Process powershell.exe -Verb RunAs -ArgumentList $arguments
    return $true
}


# try to make a restore point and check it actually showed up
# Windows normally skips a restore point if one was made in the last 24 hours,
# so that limit gets lifted just for this call and put back after
# returns $true only if a new restore point was created
function New-RestorePoint {
    param([scriptblock]$Say)
    & $Say "Creating restore point..."
    try {
        Enable-ComputerRestore -Drive "$env:SystemDrive\" -ErrorAction Stop
    } catch {
        & $Say "System Protection could not be enabled: $($_.Exception.Message)"
        return $false
    }

    # remember the newest restore point so a new one can be spotted after
    $newestBefore = (Get-ComputerRestorePoint -ErrorAction SilentlyContinue | Measure-Object -Property SequenceNumber -Maximum).Maximum

    $registryKey = "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\SystemRestore"
    $previousFrequency = $null
    try {
        $previousFrequency = (Get-ItemProperty -Path $registryKey -Name SystemRestorePointCreationFrequency -ErrorAction Stop).SystemRestorePointCreationFrequency
    } catch {
        # the setting doesn't exist yet, which is normal
    }

    try {
        New-ItemProperty -Path $registryKey -Name SystemRestorePointCreationFrequency -Value 0 -PropertyType DWord -Force | Out-Null
        Checkpoint-Computer -Description "Before Windows Cleanup" -RestorePointType "MODIFY_SETTINGS" -ErrorAction Stop
    } catch {
        & $Say "Restore point request failed: $($_.Exception.Message)"
    } finally {
        # put the setting back how it was, or remove it if it wasn't there before
        if ($null -ne $previousFrequency) {
            Set-ItemProperty -Path $registryKey -Name SystemRestorePointCreationFrequency -Value $previousFrequency -ErrorAction SilentlyContinue
        } else {
            Remove-ItemProperty -Path $registryKey -Name SystemRestorePointCreationFrequency -ErrorAction SilentlyContinue
        }
    }

    $newestAfter = (Get-ComputerRestorePoint -ErrorAction SilentlyContinue | Measure-Object -Property SequenceNumber -Maximum).Maximum
    if ($newestAfter -and $newestAfter -ne $newestBefore) {
        & $Say "Restore point created."
        return $true
    }
    & $Say "No restore point was created."
    return $false
}


# remove the named apps for all users and deprovision them so new accounts don't get them back
# checks each one afterwards against what's actually installed
# returns the counts plus a status for each app: removed, partial, failed or absent
function Remove-Chosen {
    param(
        [string[]]$Names,
        [scriptblock]$Say
    )
    $removed = 0
    $partial = 0
    $failed = 0
    $absent = 0
    $results = New-Object System.Collections.Generic.List[object]

    foreach ($name in $Names) {
        # if Windows won't even answer, don't guess, count it as failed
        try {
            $isInstalled = [bool](Get-AppxPackage -AllUsers -Name $name -ErrorAction Stop)
        } catch {
            & $Say "Couldn't check $($name): $($_.Exception.Message)"
            $failed++
            $results.Add([pscustomobject]@{ Name = $name; Status = 'failed' })
            continue
        }
        if (-not $isInstalled) {
            & $Say "$name is not installed, skipping."
            $absent++
            $results.Add([pscustomobject]@{ Name = $name; Status = 'absent' })
            continue
        }

        & $Say "Removing $name..."
        try {
            Get-AppxPackage -AllUsers -Name $name -ErrorAction Stop | Remove-AppxPackage -AllUsers -ErrorAction Stop
        } catch {
            & $Say "  could not remove for installed users: $($_.Exception.Message)"
        }

        # deprovision so new user accounts don't get the app back
        $provisioned = Get-AppxProvisionedPackage -Online -ErrorAction SilentlyContinue | Where-Object { $_.DisplayName -eq $name }
        foreach ($package in $provisioned) {
            try {
                Remove-AppxProvisionedPackage -Online -PackageName $package.PackageName -ErrorAction Stop | Out-Null
            } catch {
                & $Say "  could not deprovision: $($_.Exception.Message)"
            }
        }

        # report what's actually there now, not whether a command threw an error
        # a check that errors out can't prove anything, so that counts as failed too
        try {
            $stillInstalled = [bool](Get-AppxPackage -AllUsers -Name $name -ErrorAction Stop)
            $stillProvisioned = [bool](Get-AppxProvisionedPackage -Online -ErrorAction Stop | Where-Object { $_.DisplayName -eq $name })
        } catch {
            & $Say "  couldn't confirm the result: $($_.Exception.Message)"
            $failed++
            $results.Add([pscustomobject]@{ Name = $name; Status = 'failed' })
            continue
        }

        if ($stillInstalled) {
            & $Say "  still present (may be protected or in use)."
            $failed++
            $status = 'failed'
        } elseif ($stillProvisioned) {
            & $Say "  removed for current users, but still provisioned; it may return for new accounts."
            $partial++
            $status = 'partial'
        } else {
            & $Say "  removed."
            $removed++
            $status = 'removed'
        }
        $results.Add([pscustomobject]@{ Name = $name; Status = $status })
    }

    & $Say "Finished. Removed $removed, partial $partial, failed $failed, not installed $absent."
    return [pscustomobject]@{ Removed = $removed; Partial = $partial; Failed = $failed; Absent = $absent; Items = $results.ToArray() }
}


# -Recommended: remove the recommended apps that are installed, no questions asked
# stops if a restore point was wanted but couldn't be made
function Start-RecommendedMode {
    param($Present)
    $names = @($Present | Where-Object Recommended | Select-Object -ExpandProperty Match)
    if ($names.Count -eq 0) {
        Write-Host "Nothing to remove."
        return
    }

    $say = { param($message) Write-Host $message }
    if (-not $SkipRestorePoint) {
        $restorePointMade = New-RestorePoint -Say $say
        if (-not $restorePointMade) {
            Write-Host "Aborting: a restore point was requested but could not be created."
            Write-Host "Re-run with -SkipRestorePoint to proceed without one."
            return
        }
    }

    Write-Host "Removing recommended apps: $($names.Count)"
    Remove-Chosen -Names $names -Say $say | Out-Null
}


# print the numbered list of installed apps, grouped, with * next to the recommended ones
function Show-AppList {
    param($Apps)
    Write-Host ""
    Write-Host "Windows Cleanup" -ForegroundColor Cyan
    Write-Host "Pick the apps to remove. Essentials (Store, Terminal, Calculator,"
    Write-Host "Photos, Snipping Tool, Windows Security, runtimes) are not listed."
    Write-Host ""

    $lastGroup = ""
    for ($i = 0; $i -lt $Apps.Count; $i++) {
        $app = $Apps[$i]
        # print the group name each time a new group starts
        if ($app.Group -ne $lastGroup) {
            Write-Host ""
            Write-Host $app.Group -ForegroundColor Yellow
            $lastGroup = $app.Group
        }
        if ($app.Recommended) {
            $mark = "*"
        } else {
            $mark = " "
        }
        # pad the number so single and double digits line up
        $number = "$i".PadLeft(2)
        Write-Host "  [$number] $mark $($app.Label)"
    }
    Write-Host ""
    Write-Host "* = recommended"
}


# ask which apps to remove and loop until the answer is valid
# takes numbers separated by commas, R for recommended, A for all, or Q to quit
# returns the chosen apps, or $null if they quit
function Read-Selection {
    param($Apps)
    while ($true) {
        Write-Host "Enter numbers separated by commas, or R for recommended, A for all, Q to quit."
        $choice = (Read-Host "Selection").Trim().ToLower()

        if ($choice -eq 'q') {
            return $null
        }
        if ($choice -eq 'a') {
            return $Apps
        }
        if ($choice -eq 'r') {
            $recommendedApps = @($Apps | Where-Object Recommended)
            if ($recommendedApps.Count -eq 0) {
                Write-Host "Error: None of the recommended apps are installed. Pick numbers instead."
                continue
            }
            return $recommendedApps
        }
        if ($choice -eq '') {
            Write-Host "Error: Please enter at least one number, or R, A or Q."
            continue
        }

        # check every number before accepting any of them
        $picked = @()
        $badEntries = @()
        foreach ($entry in $choice.Split(',')) {
            $entry = $entry.Trim()
            if ($entry -match '^\d+$' -and [int]$entry -lt $Apps.Count) {
                $app = $Apps[[int]$entry]
                if ($picked -notcontains $app) {
                    $picked += $app
                }
            } else {
                $badEntries += $entry
            }
        }

        if ($badEntries.Count -gt 0) {
            $highest = $Apps.Count - 1
            $badList = $badEntries -join ", "
            Write-Host "Error: These aren't numbers from 0 to $($highest): $badList"
        } else {
            return $picked
        }
    }
}


# ask a y/n question and loop until y or n is typed
# returns $true for yes and $false for no
function Read-YesNo {
    param($Question)
    while ($true) {
        $answer = (Read-Host "$Question (y/n)").Trim().ToLower()
        if ($answer -eq 'y') {
            return $true
        } elseif ($answer -eq 'n') {
            return $false
        } else {
            Write-Host "Error: Please enter 'y' for yes or 'n' for no."
        }
    }
}


# -NoGui: show the numbered list, ask what to remove, confirm, then remove it
function Start-ConsoleMenu {
    param($Present)
    $apps = @($Present)
    if ($apps.Count -eq 0) {
        Write-Host "None of the known removable apps are installed."
        return
    }

    Show-AppList -Apps $apps
    $picked = Read-Selection -Apps $apps
    if ($null -eq $picked) {
        return
    }
    $picked = @($picked)

    Write-Host ""
    Write-Host "About to remove:" -ForegroundColor Cyan
    foreach ($app in $picked) {
        Write-Host "  $($app.Label)"
    }
    if (-not (Read-YesNo "Proceed?")) {
        Write-Host "Cancelled."
        return
    }

    $say = { param($message) Write-Host $message }
    $wantRestorePoint = $false
    if (-not $SkipRestorePoint) {
        $wantRestorePoint = Read-YesNo "Create a restore point first?"
    }
    if ($wantRestorePoint) {
        $restorePointMade = New-RestorePoint -Say $say
        if (-not $restorePointMade) {
            if (-not (Read-YesNo "Restore point was not created. Continue without one?")) {
                Write-Host "Cancelled."
                return
            }
        }
    }

    Remove-Chosen -Names @($picked.Match) -Say $say | Out-Null
    Write-Host ""
    Read-Host "Press Enter to close" | Out-Null
}


# find installed apps that aren't in the catalog, leaving out the protected apps and the dependencies above
# returns each one's package name and a friendly label, sorted by label
function Get-OtherApps {
    param($Packages, [string[]]$Skip, [string[]]$Patterns)
    $seen = @{}
    $found = @()
    foreach ($package in $Packages) {
        # frameworks and system parts aren't apps you'd remove
        if ($package.IsFramework -or $package.NonRemovable -or $package.SignatureKind -eq 'System') {
            continue
        }
        # already listed once, or already covered by the known and protected lists
        if ($seen.ContainsKey($package.Name) -or $Skip -contains $package.Name) {
            continue
        }
        $isDependency = $false
        foreach ($pattern in $Patterns) {
            if ($package.Name -like $pattern) {
                $isDependency = $true
            }
        }
        if ($isDependency) {
            continue
        }
        $seen[$package.Name] = $true

        # use the app's real name if Windows gives a readable one, with the package name after it
        $label = $package.Name
        try {
            $manifest = Get-AppxPackageManifest -Package $package.PackageFullName -ErrorAction Stop
            $displayName = $manifest.Package.Properties.DisplayName
            if ($displayName -and $displayName -notlike 'ms-resource*' -and $displayName -ne $package.Name) {
                $label = "$displayName ($($package.Name))"
            }
        } catch {
            # no manifest to read, so the package name will do
        }
        $found += [pscustomobject]@{ Match = $package.Name; Label = $label }
    }
    return $found | Sort-Object Label
}


# mark a ticked app with how its removal went
# anything that's gone can't be ticked again, a failed one stays tickable so it can be retried
function Set-ItemStatus {
    param($CheckBox, [string]$Status)
    if ($Status -eq 'removed') {
        $note = 'removed'
        $color = [Drawing.Color]::ForestGreen
        $done = $true
    } elseif ($Status -eq 'partial') {
        $note = 'removed, still provisioned'
        $color = [Drawing.Color]::DarkOrange
        $done = $true
    } elseif ($Status -eq 'absent') {
        $note = 'already gone'
        $color = [Drawing.Color]::Gray
        $done = $true
    } else {
        # anything else, including no answer at all, counts as a failure
        $note = 'failed, still installed'
        $color = [Drawing.Color]::Firebrick
        $done = $false
    }

    $CheckBox.Text = "$($CheckBox.Tag.Label) [$note]"
    $CheckBox.ForeColor = $color
    $CheckBox.Checked = $false
    if ($done) {
        $CheckBox.Tag.Done = $true
        $CheckBox.AutoCheck = $false
    }
}


# build the main window: the app list, the two show toggles, the restore point box,
# the buttons and the log
# returns the finished form, ready to show
function New-CleanupForm {
    param($Known, $Gone, $Others)

    # the button and toggle handlers use these after this function is done
    $script:boxes = New-Object System.Collections.Generic.List[object]
    $script:goneControls = New-Object System.Collections.Generic.List[object]
    $script:otherControls = New-Object System.Collections.Generic.List[object]
    $script:wrapInList = @()

    $form = New-Object Windows.Forms.Form
    $form.SuspendLayout()
    # sizes are in 96 DPI units and Windows scales them up on bigger displays
    $form.AutoScaleDimensions = New-Object Drawing.SizeF(96, 96)
    $form.AutoScaleMode = 'Dpi'
    $form.Font = New-Object Drawing.Font('Segoe UI', 9)
    $form.Text = 'Windows Cleanup'
    $form.ClientSize = New-Object Drawing.Size(620, 720)
    $form.MinimumSize = New-Object Drawing.Size(460, 600)
    $form.StartPosition = 'CenterScreen'
    $form.Padding = New-Object Windows.Forms.Padding(10)

    # one column with a row for each section, stacked top to bottom
    $layout = New-Object Windows.Forms.TableLayoutPanel
    $layout.Dock = 'Fill'
    $layout.ColumnCount = 1
    $layout.ColumnStyles.Add((New-Object Windows.Forms.ColumnStyle([Windows.Forms.SizeType]::Percent, 100))) | Out-Null
    $form.Controls.Add($layout)

    # add a control as the next row of the layout
    function Add-Row($control, $sizeType, $height = 0) {
        $rowStyle = New-Object Windows.Forms.RowStyle([Windows.Forms.SizeType]::$sizeType, $height)
        $layout.RowStyles.Add($rowStyle) | Out-Null
        $layout.RowCount = $layout.RowStyles.Count
        $layout.Controls.Add($control, 0, $layout.RowCount - 1)
    }

    # make a bold group heading for the list
    function New-Header($text) {
        $header = New-Object Windows.Forms.Label
        $header.AutoSize = $true
        $header.Text = $text
        $header.Font = New-Object Drawing.Font($form.Font, [Drawing.FontStyle]::Bold)
        $header.Margin = New-Object Windows.Forms.Padding(3, 8, 3, 2)
        return $header
    }

    # make a checkbox for one app and keep track of it
    # the Tag holds the app's details so the buttons know what each box is
    function New-Box($app, $kind) {
        $checkBox = New-Object Windows.Forms.CheckBox
        $checkBox.AutoSize = $true
        $checkBox.Margin = New-Object Windows.Forms.Padding(18, 1, 3, 1)
        $checkBox.Text = $app.Label
        $checkBox.Tag = [pscustomobject]@{
            Match       = $app.Match
            Label       = $app.Label
            Recommended = [bool]$app.Recommended
            Kind        = $kind
            Done        = $false
        }
        $script:boxes.Add($checkBox)
        return $checkBox
    }

    # make a button that sizes itself to its text
    function New-Button($text) {
        $button = New-Object Windows.Forms.Button
        $button.AutoSize = $true
        $button.Text = $text
        $button.Padding = New-Object Windows.Forms.Padding(8, 2, 8, 2)
        $button.MinimumSize = New-Object Drawing.Size(90, 28)
        return $button
    }

    # the two lines of text at the top
    $intro = New-Object Windows.Forms.Label
    $intro.AutoSize = $true
    $intro.Text = 'Ticked items are recommended. Unticked are optional, PLEASE review before removing. Only ticked items get removed.'
    Add-Row $intro AutoSize

    $note = New-Object Windows.Forms.Label
    $note.AutoSize = $true
    $note.ForeColor = [Drawing.Color]::DimGray
    $note.Margin = New-Object Windows.Forms.Padding(3, 2, 3, 6)
    $note.Text = 'The Store, Terminal, Calculator, Photos, Snipping Tool, Windows Security and the system runtimes are never touched.'
    Add-Row $note AutoSize
    $script:wrapTop = @($intro, $note)

    # the two show toggles, each with how many apps it would add
    $toggles = New-Object Windows.Forms.FlowLayoutPanel
    $toggles.AutoSize = $true
    $toggles.Dock = 'Fill'
    $script:showGone = New-Object Windows.Forms.CheckBox
    $script:showGone.AutoSize = $true
    $script:showGone.Text = "Show known apps that aren't installed ($($Gone.Count))"
    $script:showOthers = New-Object Windows.Forms.CheckBox
    $script:showOthers.AutoSize = $true
    $script:showOthers.Text = "Show other installed apps (advanced, $($Others.Count))"
    $toggles.Controls.Add($script:showGone)
    $toggles.Controls.Add($script:showOthers)
    Add-Row $toggles AutoSize

    # the scrolling list of apps
    $script:list = New-Object Windows.Forms.FlowLayoutPanel
    $script:list.Dock = 'Fill'
    $script:list.FlowDirection = 'TopDown'
    $script:list.WrapContents = $false
    $script:list.AutoScroll = $true
    $script:list.BorderStyle = 'FixedSingle'
    $script:list.Padding = New-Object Windows.Forms.Padding(4)
    Add-Row $script:list Percent 100

    if ($Known.Count -eq 0) {
        $noneLabel = New-Object Windows.Forms.Label
        $noneLabel.AutoSize = $true
        $noneLabel.Margin = New-Object Windows.Forms.Padding(3, 8, 3, 2)
        $noneLabel.Text = 'None of the known apps are installed on this PC.'
        $script:list.Controls.Add($noneLabel)
    }

    # installed apps from the known list, grouped, with the recommended ones ticked
    foreach ($group in ($Known | Group-Object Group)) {
        $script:list.Controls.Add((New-Header $group.Name))
        foreach ($app in $group.Group) {
            $checkBox = New-Box $app 'known'
            $checkBox.Checked = [bool]$app.Recommended
            $script:list.Controls.Add($checkBox)
        }
    }

    # other installed apps, hidden until their toggle is ticked
    if ($Others.Count -gt 0) {
        $warning = New-Object Windows.Forms.Label
        $warning.AutoSize = $true
        $warning.ForeColor = [Drawing.Color]::Firebrick
        $warning.Margin = New-Object Windows.Forms.Padding(18, 0, 3, 4)
        $warning.Text = "These aren't on the checked list. Some may be needed by other apps, games or drivers. Only tick what you know you don't need."
        $script:wrapInList = @($warning)
        $script:otherControls.Add((New-Header 'Other installed apps (advanced)'))
        $script:otherControls.Add($warning)
        foreach ($app in $Others) {
            $script:otherControls.Add((New-Box $app 'other'))
        }
    }

    # known apps that aren't installed, greyed out and hidden until their toggle is ticked
    if ($Gone.Count -gt 0) {
        $script:goneControls.Add((New-Header "Known apps that aren't installed here"))
        foreach ($app in $Gone) {
            $checkBox = New-Box $app 'gone'
            $checkBox.Enabled = $false
            $script:goneControls.Add($checkBox)
        }
    }

    # the advanced apps go above the greyed out ones since they're the ones you can act on
    foreach ($control in $script:otherControls) {
        $control.Visible = $false
        $script:list.Controls.Add($control)
    }
    foreach ($control in $script:goneControls) {
        $control.Visible = $false
        $script:list.Controls.Add($control)
    }
    # no point ticking a toggle that has nothing to show
    $script:showGone.Enabled = ($Gone.Count -gt 0)
    $script:showOthers.Enabled = ($Others.Count -gt 0)

    $script:restoreCheck = New-Object Windows.Forms.CheckBox
    $script:restoreCheck.AutoSize = $true
    $script:restoreCheck.Checked = $true
    $script:restoreCheck.Margin = New-Object Windows.Forms.Padding(3, 8, 3, 4)
    $script:restoreCheck.Text = 'Create a system restore point first (recommended)'
    Add-Row $script:restoreCheck AutoSize

    # Select recommended and Clear all on the left, Apply on the right
    $buttons = New-Object Windows.Forms.TableLayoutPanel
    $buttons.AutoSize = $true
    $buttons.Dock = 'Fill'
    $buttons.Margin = New-Object Windows.Forms.Padding(0)
    $buttons.ColumnCount = 2
    $buttons.ColumnStyles.Add((New-Object Windows.Forms.ColumnStyle([Windows.Forms.SizeType]::Percent, 100))) | Out-Null
    $buttons.ColumnStyles.Add((New-Object Windows.Forms.ColumnStyle([Windows.Forms.SizeType]::AutoSize))) | Out-Null
    $leftButtons = New-Object Windows.Forms.FlowLayoutPanel
    $leftButtons.AutoSize = $true
    $leftButtons.Dock = 'Fill'
    $leftButtons.WrapContents = $false
    $leftButtons.Margin = New-Object Windows.Forms.Padding(0)
    $buttonRecommended = New-Button 'Select recommended'
    $buttonClear = New-Button 'Clear all'
    $leftButtons.Controls.Add($buttonRecommended)
    $leftButtons.Controls.Add($buttonClear)
    $script:buttonApply = New-Button 'Apply'
    $buttons.Controls.Add($leftButtons, 0, 0)
    $buttons.Controls.Add($script:buttonApply, 1, 0)
    Add-Row $buttons AutoSize

    $script:log = New-Object Windows.Forms.TextBox
    $script:log.Multiline = $true
    $script:log.ScrollBars = 'Vertical'
    $script:log.ReadOnly = $true
    $script:log.Dock = 'Fill'
    Add-Row $script:log Absolute 120

    # write a line to the log box with the time in front
    $script:sayGui = {
        param($message)
        $time = Get-Date -Format 'HH:mm:ss'
        $script:log.AppendText("$time  $message" + [Environment]::NewLine)
        # let the window redraw so the log updates while removals run
        [Windows.Forms.Application]::DoEvents()
    }

    # labels only wrap when they're given a max width, so keep it in step with the window size
    # $this is whichever panel just changed size
    $layout.Add_SizeChanged({
        $width = [Math]::Max(120, $this.ClientSize.Width - 8)
        foreach ($label in $script:wrapTop) {
            $label.MaximumSize = New-Object Drawing.Size($width, 0)
        }
    })
    $script:list.Add_SizeChanged({
        $width = [Math]::Max(120, $this.ClientSize.Width - 48)
        foreach ($label in $script:wrapInList) {
            $label.MaximumSize = New-Object Drawing.Size($width, 0)
        }
    })

    $script:showGone.Add_CheckedChanged({
        $script:list.SuspendLayout()
        foreach ($control in $script:goneControls) {
            $control.Visible = $script:showGone.Checked
        }
        $script:list.ResumeLayout()
    })

    # hiding the advanced list also unticks it, so nothing hidden gets removed
    $script:showOthers.Add_CheckedChanged({
        $showing = $script:showOthers.Checked
        $script:list.SuspendLayout()
        foreach ($control in $script:otherControls) {
            $control.Visible = $showing
            if (-not $showing -and $control -is [Windows.Forms.CheckBox]) {
                $control.Checked = $false
            }
        }
        $script:list.ResumeLayout()
        # scroll down so the advanced list is in view
        if ($showing) {
            $lastControl = $script:otherControls[$script:otherControls.Count - 1]
            $script:list.ScrollControlIntoView($lastControl)
        }
    })

    # tick only the recommended apps from the known list
    $buttonRecommended.Add_Click({
        foreach ($checkBox in $script:boxes) {
            if ($checkBox.Tag.Done -or -not $checkBox.Enabled) {
                continue
            }
            $checkBox.Checked = ($checkBox.Tag.Kind -eq 'known' -and $checkBox.Tag.Recommended)
        }
    })

    # untick everything that hasn't already been removed
    $buttonClear.Add_Click({
        foreach ($checkBox in $script:boxes) {
            if (-not $checkBox.Tag.Done) {
                $checkBox.Checked = $false
            }
        }
    })

    $script:buttonApply.Add_Click({
        # only boxes that are ticked, can be ticked, and haven't already been removed
        $chosen = @($script:boxes | Where-Object { $_.Checked -and $_.Enabled -and -not $_.Tag.Done })
        if ($chosen.Count -eq 0) {
            [Windows.Forms.MessageBox]::Show('Nothing is ticked.', 'Windows Cleanup') | Out-Null
            return
        }

        # extra warning for anything ticked from the advanced list
        $newLine = [Environment]::NewLine
        $risky = @($chosen | Where-Object { $_.Tag.Kind -eq 'other' })
        if ($risky.Count -gt 0) {
            $riskyNames = ""
            foreach ($checkBox in $risky) {
                $riskyNames = $riskyNames + "  " + $checkBox.Tag.Label + $newLine
            }
            $message = "These come from the advanced list. They aren't on the checked list, and some may be needed by other apps, games or drivers:" + $newLine + $newLine + $riskyNames + $newLine + "Remove them anyway?"
            $answer = [Windows.Forms.MessageBox]::Show($message, 'Advanced apps', 'YesNo', 'Warning')
            if ($answer -ne 'Yes') {
                return
            }
        }

        $answer = [Windows.Forms.MessageBox]::Show("Remove $($chosen.Count) app(s)? This applies to all user accounts on this PC.", 'Confirm', 'YesNo', 'Question')
        if ($answer -ne 'Yes') {
            return
        }

        $script:buttonApply.Enabled = $false
        if ($script:restoreCheck.Checked) {
            $restorePointMade = New-RestorePoint -Say $script:sayGui
            if (-not $restorePointMade) {
                $answer = [Windows.Forms.MessageBox]::Show('A restore point could not be created. Continue without one?', 'Confirm', 'YesNo', 'Warning')
                if ($answer -ne 'Yes') {
                    $script:buttonApply.Enabled = $true
                    return
                }
            }
        }

        $names = @($chosen | ForEach-Object { $_.Tag.Match })
        $result = Remove-Chosen -Names $names -Say $script:sayGui

        # mark each ticked app with how its removal went
        foreach ($checkBox in $chosen) {
            $itemResult = $result.Items | Where-Object { $_.Name -eq $checkBox.Tag.Match } | Select-Object -First 1
            Set-ItemStatus $checkBox $itemResult.Status
        }

        $script:buttonApply.Enabled = $true
        [Windows.Forms.MessageBox]::Show("Removed $($result.Removed), partial $($result.Partial), failed $($result.Failed). A sign-out or restart helps some changes settle.", 'Windows Cleanup') | Out-Null
    })

    $form.ResumeLayout($false)
    $form.PerformLayout()
    return $form
}


# load Windows Forms, work out the extra lists, and show the window
function Start-Gui {
    param($Present, $Packages, $Installed)
    Add-Type -AssemblyName System.Windows.Forms
    Add-Type -AssemblyName System.Drawing
    [Windows.Forms.Application]::EnableVisualStyles()

    # ask Windows for the real DPI so text stays sharp on scaled displays
    # instead of getting stretched into a blurry picture
    try {
        Add-Type -Namespace Win32 -Name Dpi -MemberDefinition '[DllImport("user32.dll")] public static extern bool SetProcessDPIAware();' -ErrorAction Stop
        [Win32.Dpi]::SetProcessDPIAware() | Out-Null
    } catch {
        # not a big deal, the window just looks a bit soft
    }

    $gone = $catalog | Where-Object { $Installed -notcontains $_.Match }
    $skipList = @($catalog.Match) + $protected
    $others = Get-OtherApps -Packages $Packages -Skip $skipList -Patterns $dependencyPatterns
    $form = New-CleanupForm -Known $Present -Gone $gone -Others $others
    $form.ShowDialog() | Out-Null
}


# get admin rights, find what's installed, then run the GUI or whichever mode was asked for
function Main {
    # a new admin copy of the script was started, so this one is done
    $relaunched = Request-Admin
    if ($relaunched) {
        return
    }

    # match on the exact package name. detection and removal use the same names, so
    # what the list offers is what actually gets removed. apps that aren't installed
    # on this PC are left out, which also covers Windows 10 vs 11 and build to build
    # differences
    $allPackages = @(Get-AppxPackage -AllUsers)
    $installed = $allPackages | Select-Object -ExpandProperty Name -Unique
    $present = $catalog | Where-Object { $installed -contains $_.Match }

    if ($Recommended) {
        Start-RecommendedMode -Present $present
    } elseif ($NoGui) {
        Start-ConsoleMenu -Present $present
    } else {
        Start-Gui -Present $present -Packages $allPackages -Installed $installed
    }
}


Main
