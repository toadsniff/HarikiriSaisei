# Restore the native Windows folder picker and attempt to center/resize it.
# Run from HarikiriSaisei project root. Preview by default; -Apply backs up installer.
param([switch]$Apply)
$ErrorActionPreference='Stop'
$root=(Get-Location).Path
if((Split-Path $root -Leaf) -ne 'HarikiriSaisei'){throw 'Run from HarikiriSaisei project root.'}
$file=Join-Path $root 'Installer\Install-HarikiriSaisei.ps1'
if(-not(Test-Path -LiteralPath $file -PathType Leaf)){throw "Missing installer: $file"}
$s=Get-Content -LiteralPath $file -Raw
if($s.Contains('HARIKIRI_NATIVE_PICKER_V1')){Write-Host 'Already applied.';return}
# Locate the injected function via the PowerShell parser, not a nonexistent param block.
$tokens=$null;$parseErrors=$null
$ast=[System.Management.Automation.Language.Parser]::ParseInput($s,[ref]$tokens,[ref]$parseErrors)
if($parseErrors.Count){throw "Current installer does not parse: $($parseErrors[0].Message)"}
$functions=@($ast.FindAll({param($node) $node -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq 'Show-HarikiriCompactDestination'},$true))
if($functions.Count -ne 1){throw "Expected one compact dialog function; found $($functions.Count). No changes."}
$fn=$functions[0]
$call='Show-HarikiriCompactDestination -Owner $form -CurrentPath $dest.Text'
$count=([regex]::Matches($s,[regex]::Escape($call))).Count
if($count -ne 2){throw "Expected two compact destination call sites; found $count. No changes."}
$before=$s.Substring(0,$fn.Extent.StartOffset)
$after=$s.Substring($fn.Extent.EndOffset)
$helper=@'
# HARIKIRI_NATIVE_PICKER_V1: native folder selection, no custom path-entry dialog.
function Show-HarikiriNativeFolderPicker([System.Windows.Forms.Form]$Owner,[string]$CurrentPath) {
    $picker=New-Object System.Windows.Forms.FolderBrowserDialog
    $picker.Description='Choose installation destination'
    $picker.ShowNewFolderButton=$true
    if(-not [string]::IsNullOrWhiteSpace($CurrentPath) -and (Test-Path -LiteralPath $CurrentPath -PathType Container)) {
        $picker.SelectedPath=$CurrentPath
    } elseif(-not [string]::IsNullOrWhiteSpace($CurrentPath)) {
        $parent=Split-Path -Path $CurrentPath -Parent
        if($parent -and (Test-Path -LiteralPath $parent -PathType Container)){$picker.SelectedPath=$parent}
    }
    # Native dialog size is controlled by Windows. Ownership centers/positions it
    # more consistently; no unsafe global window hooks or forced resizing.
    try {
        if($null -ne $Owner){$result=$picker.ShowDialog($Owner)}
        else{$result=$picker.ShowDialog()}
        if($result -eq [System.Windows.Forms.DialogResult]::OK){return [string]$picker.SelectedPath}
        return $null
    } finally {$picker.Dispose()}
}
'@
$updated=($before+$helper+"`r`n"+$after).Replace($call,'Show-HarikiriNativeFolderPicker -Owner $form -CurrentPath $dest.Text')
$tokens=$null;$errors=$null
[System.Management.Automation.Language.Parser]::ParseInput($updated,[ref]$tokens,[ref]$errors)|Out-Null
if($errors.Count){throw "PowerShell parser error: $($errors[0].Message)"}
Write-Host 'PREVIEW PASS: both compact call sites will use native FolderBrowserDialog.' -ForegroundColor Green
Write-Host 'Native dialog will start at the current/parent destination and be owned by installer.'
Write-Warning 'Windows controls the native picker size; a smaller window cannot be guaranteed without fragile Win32 hooks.'
if(-not $Apply){Write-Host 'No files changed.';return}
$backup=Join-Path $root ('Install-HarikiriSaisei.before-native-picker-'+(Get-Date -Format 'yyyyMMdd-HHmmss')+'.ps1')
Copy-Item -LiteralPath $file -Destination $backup -ErrorAction Stop
try{[IO.File]::WriteAllText($file,$updated,[Text.UTF8Encoding]::new($true))}
catch{Copy-Item -LiteralPath $backup -Destination $file -Force;throw}
Write-Host "PATCHED: $file" -ForegroundColor Green
Write-Host "BACKUP: $backup"
