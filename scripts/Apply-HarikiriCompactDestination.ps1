# Harikiri Saisei - compact installation destination dialog (private UX patch)
# Windows PowerShell 5.1. Run from HarikiriSaisei project root.
# Preview by default; -Apply backs up original installer in project root.
# Does not change game builds, ROMs, saves, launchers or Git.
param([switch]$Apply)
$ErrorActionPreference='Stop'
$root=(Get-Location).Path
if((Split-Path $root -Leaf) -ne 'HarikiriSaisei'){throw 'Run from HarikiriSaisei project root.'}
$path=Join-Path $root 'Installer\Install-HarikiriSaisei.ps1'
if(-not(Test-Path -LiteralPath $path -PathType Leaf)){throw "Missing installer: $path"}
$src=Get-Content -LiteralPath $path -Raw
if($src.Contains('HARIKIRI_COMPACT_DESTINATION_V1')){Write-Host 'Compact destination patch already present.';return}
# Match a single assignment invoking Shell.Application.BrowseForFolder.
# Keep the caller's existing .Self.Path handling by returning a compatible object.
$pattern='(?m)^(?<indent>[ \t]*)(?<var>\$[A-Za-z_][A-Za-z0-9_]*)\s*=\s*\$[A-Za-z_][A-Za-z0-9_]*\.BrowseForFolder\([^\r\n]*\)\s*$'
$matches=[regex]::Matches($src,$pattern)
if($matches.Count -ne 1){
 Write-Host "Found $($matches.Count) compatible Shell.Application.BrowseForFolder assignments."
 Write-Host 'No changes: installer may use a different dialog pattern. Paste the destination Browse click handler for a targeted patch.'
 return
}
$m=$matches[0]
$replacement=$m.Groups['indent'].Value+$m.Groups['var'].Value+' = Show-HarikiriCompactDestination -InitialPath $destination.Text'
# Detect the actual destination textbox name from the installer source. Do not guess.
$destCandidates=@('$destination.Text','$destBox.Text','$destinationBox.Text','$pathBox.Text','$installPath.Text')
$chosen=@($destCandidates | Where-Object { $src.Contains($_) })
if($chosen.Count -ne 1){
 Write-Host ('Destination textbox candidates: '+($chosen -join ', '))
 Write-Host 'No changes: cannot uniquely identify the existing destination textbox.'
 return
}
$replacement=$replacement.Replace('$destination.Text',$chosen[0])
$function=@'
# HARIKIRI_COMPACT_DESTINATION_V1 - 600 x 240, centered, no oversized folder tree.
function Show-HarikiriCompactDestination([string]$InitialPath) {
    Add-Type -AssemblyName System.Windows.Forms
    Add-Type -AssemblyName System.Drawing
    $dialog=New-Object System.Windows.Forms.Form
    $dialog.Text='Choose Installation Location'
    $dialog.ClientSize=New-Object System.Drawing.Size(600,200)
    $dialog.FormBorderStyle='FixedDialog'
    $dialog.MaximizeBox=$false
    $dialog.MinimizeBox=$false
    $dialog.StartPosition='CenterParent'
    $dialog.ShowInTaskbar=$false
    $label=New-Object System.Windows.Forms.Label
    $label.Text='Installation destination'
    $label.Location=New-Object System.Drawing.Point(20,22)
    $label.AutoSize=$true
    $input=New-Object System.Windows.Forms.TextBox
    $input.Location=New-Object System.Drawing.Point(20,53)
    $input.Size=New-Object System.Drawing.Size(555,27)
    $input.Text=$InitialPath
    $input.Anchor='Top,Left,Right'
    $hint=New-Object System.Windows.Forms.Label
    $hint.Text='Enter or paste a folder path. The installer can create a new folder.'
    $hint.Location=New-Object System.Drawing.Point(20,88)
    $hint.Size=New-Object System.Drawing.Size(550,28)
    $errorLabel=New-Object System.Windows.Forms.Label
    $errorLabel.ForeColor=[System.Drawing.Color]::DarkRed
    $errorLabel.Location=New-Object System.Drawing.Point(20,115)
    $errorLabel.Size=New-Object System.Drawing.Size(540,22)
    $ok=New-Object System.Windows.Forms.Button
    $ok.Text='Select Folder'
    $ok.Location=New-Object System.Drawing.Point(350,151)
    $ok.Size=New-Object System.Drawing.Size(110,30)
    $cancel=New-Object System.Windows.Forms.Button
    $cancel.Text='Cancel'
    $cancel.Location=New-Object System.Drawing.Point(470,151)
    $cancel.Size=New-Object System.Drawing.Size(105,30)
    $cancel.DialogResult=[System.Windows.Forms.DialogResult]::Cancel
    $ok.Add_Click({
        $candidate=$input.Text.Trim().Trim('"')
        if([string]::IsNullOrWhiteSpace($candidate)){$errorLabel.Text='Enter a destination folder.';return}
        if(-not [IO.Path]::IsPathRooted($candidate)){$errorLabel.Text='Use an absolute path such as C:\Games\Koushien.';return}
        if($candidate.IndexOfAny([IO.Path]::GetInvalidPathChars()) -ge 0){$errorLabel.Text='The path contains invalid characters.';return}
        $dialog.Tag=$candidate
        $dialog.DialogResult=[System.Windows.Forms.DialogResult]::OK
        $dialog.Close()
    })
    $dialog.Controls.AddRange(@($label,$input,$hint,$errorLabel,$ok,$cancel))
    $dialog.AcceptButton=$ok
    $dialog.CancelButton=$cancel
    try {
        $owner=[System.Windows.Forms.Form]::ActiveForm
        if($null -ne $owner -and $owner -ne $dialog){$result=$dialog.ShowDialog($owner)}
        else{$dialog.StartPosition='CenterScreen';$result=$dialog.ShowDialog()}
        if($result -ne [System.Windows.Forms.DialogResult]::OK){return $null}
        # Preserve the Shell BrowseForFolder return shape used by existing caller.
        return [pscustomobject]@{Self=[pscustomobject]@{Path=[string]$dialog.Tag}}
    } finally {$dialog.Dispose()}
}
'@
$updated=$function+"`r`n"+$src.Substring(0,$m.Index)+$replacement+$src.Substring($m.Index+$m.Length)
$tokens=$null;$parseErrors=$null
[System.Management.Automation.Language.Parser]::ParseInput($updated,[ref]$tokens,[ref]$parseErrors)|Out-Null
if($parseErrors.Count){throw "Generated installer syntax error: $($parseErrors[0].Message)"}
Write-Host 'PREVIEW PASS: one folder picker call found; destination textbox identified.' -ForegroundColor Green
Write-Host "Replacing: $($m.Value.Trim())"
Write-Host "With: $($replacement.Trim())"
Write-Host 'Compact dialog: 600 x 240 outer approximate; centered; editable path; Select Folder / Cancel.'
Write-Host 'Existing destination validation and installation logic are unchanged.'
if(-not $Apply){Write-Host 'No files changed. Run with -Apply after reviewing the preview.';return}
$backup=Join-Path $root ('Install-HarikiriSaisei.before-compact-destination-'+(Get-Date -Format 'yyyyMMdd-HHmmss')+'.ps1')
Copy-Item -LiteralPath $path -Destination $backup -ErrorAction Stop
try{[IO.File]::WriteAllText($path,$updated,[Text.UTF8Encoding]::new($true))}
catch{Copy-Item -LiteralPath $backup -Destination $path -Force;throw}
Write-Host "PATCHED: $path" -ForegroundColor Green
Write-Host "BACKUP: $backup"
Write-Host 'Test installer Browse / Cancel / valid folder / invalid path before building a game.'
