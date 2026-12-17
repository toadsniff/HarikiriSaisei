# Harikiri Saisei: compact destination picker, targeting actual WinForms handlers.
# Windows PowerShell 5.1; run from HarikiriSaisei project root.
# Preview default; -Apply backs up installer source in project root.
param([switch]$Apply)
$ErrorActionPreference='Stop'
$root=(Get-Location).Path
if((Split-Path $root -Leaf) -ne 'HarikiriSaisei'){throw 'Run from HarikiriSaisei project root.'}
$path=Join-Path $root 'Installer\Install-HarikiriSaisei.ps1'
if(-not(Test-Path -LiteralPath $path -PathType Leaf)){throw 'Installer source missing.'}
$src=Get-Content -LiteralPath $path -Raw
if($src.Contains('HARIKIRI_COMPACT_DESTINATION_V2')){Write-Host 'Already patched; no changes.';return}
# Match both exact original WinForms FolderBrowserDialog patterns observed in the source.
$patternA='(?m)^\s*\$dlg=\[Windows\.Forms\.FolderBrowserDialog\]::new\(\);\$dlg\.Description=''Choose installation destination''\r?\n\s*if\(\$dlg\.ShowDialog\(\$form\) -eq \[Windows\.Forms\.DialogResult\]::OK\)\{\$dest\.Text=\$dlg\.SelectedPath\}'
$patternB='(?m)^\s*\$picker=\[Windows\.Forms\.FolderBrowserDialog\]::new\(\)\r?\n(?:[^\r\n]*\$picker\.Description[^\r\n]*\r?\n)?\s*if\(\$picker\.ShowDialog\(\$form\) -eq \[Windows\.Forms\.DialogResult\]::OK\)\{\$dest\.Text=\$picker\.SelectedPath\}'
$ma=[regex]::Matches($src,$patternA)
$mb=[regex]::Matches($src,$patternB)
if($ma.Count -ne 1 -or $mb.Count -ne 1){
 Write-Host "Picker A matches: $($ma.Count); picker B matches: $($mb.Count)."
 Write-Host 'No files changed. Current source differs from the expected two-handler layout.'
 return
}
$function=@'
# HARIKIRI_COMPACT_DESTINATION_V2: shared compact destination dialog.
function Show-HarikiriCompactDestination([System.Windows.Forms.Form]$Owner,[string]$CurrentPath) {
    $dialog=New-Object System.Windows.Forms.Form
    $dialog.Text='Choose Installation Location'
    $dialog.ClientSize=New-Object System.Drawing.Size(600,200)
    $dialog.FormBorderStyle=[System.Windows.Forms.FormBorderStyle]::FixedDialog
    $dialog.MaximizeBox=$false
    $dialog.MinimizeBox=$false
    $dialog.ShowInTaskbar=$false
    $dialog.StartPosition=[System.Windows.Forms.FormStartPosition]::CenterParent
    $label=New-Object System.Windows.Forms.Label
    $label.Text='Installation destination'
    $label.Location=New-Object System.Drawing.Point(20,20)
    $label.AutoSize=$true
    $field=New-Object System.Windows.Forms.TextBox
    $field.Location=New-Object System.Drawing.Point(20,49)
    $field.Size=New-Object System.Drawing.Size(555,27)
    $field.Text=$CurrentPath
    $hint=New-Object System.Windows.Forms.Label
    $hint.Text='Enter or paste a full folder path. New folders can be created during installation.'
    $hint.Location=New-Object System.Drawing.Point(20,83)
    $hint.Size=New-Object System.Drawing.Size(550,28)
    $warning=New-Object System.Windows.Forms.Label
    $warning.ForeColor=[System.Drawing.Color]::DarkRed
    $warning.Location=New-Object System.Drawing.Point(20,113)
    $warning.Size=New-Object System.Drawing.Size(550,25)
    $accept=New-Object System.Windows.Forms.Button
    $accept.Text='Select Folder'
    $accept.Location=New-Object System.Drawing.Point(348,151)
    $accept.Size=New-Object System.Drawing.Size(110,30)
    $cancel=New-Object System.Windows.Forms.Button
    $cancel.Text='Cancel'
    $cancel.Location=New-Object System.Drawing.Point(470,151)
    $cancel.Size=New-Object System.Drawing.Size(105,30)
    $cancel.DialogResult=[System.Windows.Forms.DialogResult]::Cancel
    $accept.Add_Click({
        $candidate=$field.Text.Trim().Trim('"')
        if([string]::IsNullOrWhiteSpace($candidate)){$warning.Text='Enter a destination.';return}
        if(-not [IO.Path]::IsPathRooted($candidate)){$warning.Text='Enter a full path, such as C:\Games\Koushien.';return}
        if($candidate.IndexOfAny([IO.Path]::GetInvalidPathChars()) -ge 0){$warning.Text='Invalid characters in path.';return}
        $dialog.Tag=$candidate
        $dialog.DialogResult=[System.Windows.Forms.DialogResult]::OK
        $dialog.Close()
    })
    $dialog.Controls.AddRange(@($label,$field,$hint,$warning,$accept,$cancel))
    $dialog.AcceptButton=$accept
    $dialog.CancelButton=$cancel
    try {
        if($null -ne $Owner){$result=$dialog.ShowDialog($Owner)}
        else{$dialog.StartPosition=[System.Windows.Forms.FormStartPosition]::CenterScreen;$result=$dialog.ShowDialog()}
        if($result -eq [System.Windows.Forms.DialogResult]::OK){return [string]$dialog.Tag}
        return $null
    } finally {$dialog.Dispose()}
}
'@
$replacement="`r`n    `$pickedPath=Show-HarikiriCompactDestination -Owner `$form -CurrentPath `$dest.Text`r`n    if(`$null -ne `$pickedPath){`$dest.Text=`$pickedPath}"
$updated=[regex]::Replace($src,$patternA,[System.Text.RegularExpressions.MatchEvaluator]{param($m) $replacement},1)
$updated=[regex]::Replace($updated,$patternB,[System.Text.RegularExpressions.MatchEvaluator]{param($m) $replacement},1)
$updated=$function+"`r`n"+$updated
$tokens=$null;$parseErrors=$null
[Management.Automation.Language.Parser]::ParseInput($updated,[ref]$tokens,[ref]$parseErrors)|Out-Null
if($parseErrors.Count){throw "Generated PowerShell parse error: $($parseErrors[0].Message)"}
Write-Host 'PREVIEW PASS: two destination FolderBrowserDialog handlers replaced by compact dialog.' -ForegroundColor Green
Write-Host 'No native game, save, launcher, build, or install-finalization code changed.'
if(-not $Apply){Write-Host 'No files changed.';return}
$backup=Join-Path $root ('Install-HarikiriSaisei.before-compact-v2-'+(Get-Date -Format 'yyyyMMdd-HHmmss')+'.ps1')
Copy-Item -LiteralPath $path -Destination $backup -ErrorAction Stop
try{[IO.File]::WriteAllText($path,$updated,[Text.UTF8Encoding]::new($true))}
catch{Copy-Item -LiteralPath $backup -Destination $path -Force;throw}
Write-Host "PATCHED: $path" -ForegroundColor Green
Write-Host "BACKUP: $backup"
Write-Host 'Test both Choose and existing-install destination flows; do not build a game yet.'
