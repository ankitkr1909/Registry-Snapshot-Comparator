<#
.SYNOPSIS
    Registry Snapshot Comparator

.DESCRIPTION
    Creates registry snapshots and compares them to identify:
    - Added Keys
    - Deleted Keys
    - Added Values
    - Deleted Values
    - Modified Values

.AUTHOR
    Ankit

.VERSION
    1.0
#>

$SnapshotFolder = "$env:USERPROFILE\Desktop\RegistrySnapshots"

if (!(Test-Path $SnapshotFolder))
{
    New-Item -ItemType Directory -Path $SnapshotFolder | Out-Null
}

function Get-RegistrySnapshot {

    param(
        [string]$OutputFile
    )

    Write-Host "Collecting Registry Snapshot..."

    $Results = @()

    $Roots = @(
        "HKLM:\Software",
        "HKLM:\Software\WOW6432Node",
        "HKCU:\Software"
    )

    foreach ($Root in $Roots)
    {
        if (!(Test-Path $Root))
        {
            continue
        }

        Get-ChildItem -Path $Root -Recurse -ErrorAction SilentlyContinue | ForEach-Object {

            $KeyPath = $_.PSPath.Replace("Microsoft.PowerShell.Core\Registry::","")

            try
            {
                $Properties = Get-ItemProperty -Path $_.PSPath -ErrorAction Stop

                foreach ($Property in $Properties.PSObject.Properties)
                {
                    if ($Property.Name -like "PS*")
                    {
                        continue
                    }

                    $Results += [PSCustomObject]@{

                        RegistryKey = $KeyPath
                        ValueName   = $Property.Name
                        ValueData   = "$($Property.Value)"
                    }
                }
            }
            catch
            {
            }

        }

    }

    $Results | Export-Csv $OutputFile -NoTypeInformation -Encoding UTF8

    Write-Host "Snapshot saved:"
    Write-Host $OutputFile
}

function Compare-RegistrySnapshots {

    param(

        [string]$Before,

        [string]$After
    )

    $BeforeData = Import-Csv $Before
    $AfterData  = Import-Csv $After

    $BeforeLookup = @{}
    $AfterLookup  = @{}

    foreach ($Item in $BeforeData)
    {
        $Key = "$($Item.RegistryKey)|$($Item.ValueName)"
        $BeforeLookup[$Key] = $Item.ValueData
    }

    foreach ($Item in $AfterData)
    {
        $Key = "$($Item.RegistryKey)|$($Item.ValueName)"
        $AfterLookup[$Key] = $Item.ValueData
    }

    $Added = @()
    $Deleted = @()
    $Modified = @()

    foreach ($Key in $AfterLookup.Keys)
    {
        if (!$BeforeLookup.ContainsKey($Key))
        {
            $Split = $Key.Split("|",2)

            $Added += [PSCustomObject]@{

                RegistryKey = $Split[0]
                ValueName   = $Split[1]
                NewValue    = $AfterLookup[$Key]
            }
        }
    }

    foreach ($Key in $BeforeLookup.Keys)
    {
        if (!$AfterLookup.ContainsKey($Key))
        {
            $Split = $Key.Split("|",2)

            $Deleted += [PSCustomObject]@{

                RegistryKey = $Split[0]
                ValueName   = $Split[1]
                OldValue    = $BeforeLookup[$Key]
            }
        }
    }

    foreach ($Key in $BeforeLookup.Keys)
    {
        if ($AfterLookup.ContainsKey($Key))
        {
            if ($BeforeLookup[$Key] -ne $AfterLookup[$Key])
            {
                $Split = $Key.Split("|",2)

                $Modified += [PSCustomObject]@{

                    RegistryKey = $Split[0]
                    ValueName   = $Split[1]
                    OldValue    = $BeforeLookup[$Key]
                    NewValue    = $AfterLookup[$Key]
                }
            }
        }
    }

    $Added | Export-Csv "$SnapshotFolder\Registry_Added.csv" -NoTypeInformation
    $Deleted | Export-Csv "$SnapshotFolder\Registry_Deleted.csv" -NoTypeInformation
    $Modified | Export-Csv "$SnapshotFolder\Registry_Modified.csv" -NoTypeInformation

    Write-Host ""
    Write-Host "Comparison Complete"
    Write-Host "----------------------------------"
    Write-Host "Added Values     : $($Added.Count)"
    Write-Host "Deleted Values   : $($Deleted.Count)"
    Write-Host "Modified Values  : $($Modified.Count)"
    Write-Host ""
    Write-Host "Reports saved to:"
    Write-Host $SnapshotFolder
}

Write-Host ""
Write-Host "Registry Snapshot Comparator"
Write-Host ""
Write-Host "1. Create BEFORE Snapshot"
Write-Host "2. Create AFTER Snapshot"
Write-Host "3. Compare Snapshots"
Write-Host ""

$Choice = Read-Host "Choose Option"

switch ($Choice)
{
    "1" {
        Get-RegistrySnapshot "$SnapshotFolder\Before.csv"
    }

    "2" {
        Get-RegistrySnapshot "$SnapshotFolder\After.csv"
    }

    "3" {
        Compare-RegistrySnapshots `
            "$SnapshotFolder\Before.csv" `
            "$SnapshotFolder\After.csv"
    }

    default {
        Write-Host "Invalid Option"
    }
}
