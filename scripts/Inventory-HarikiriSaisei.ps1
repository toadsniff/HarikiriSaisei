param([string]$Root = 'X:\Game Development\NES Recomp Projects')
$ErrorActionPreference = 'Stop'
if (-not (Test-Path -LiteralPath $Root -PathType Container)) { throw "Folder not found: $Root" }
$rootPath = (Resolve-Path -LiteralPath $Root).Path
$out = Join-Path $rootPath 'HarikiriSaisei\_local_inventory'
New-Item -ItemType Directory -Force -Path $out | Out-Null
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$csv = Join-Path $out "files-$stamp.csv"
$json = Join-Path $out "summary-$stamp.json"
$errorsFile = Join-Path $out "errors-$stamp.txt"
$errors = [System.Collections.Generic.List[string]]::new()
$files = [System.Collections.Generic.List[object]]::new()
$extensions = @('.nes','.fds','.zip','.exe','.dll','.ps1','.bat','.cmd','.wsf','.js','.vbs','.c','.h','.cpp','.toml','.json','.cfg','.ini','.sln','.vcxproj','.md','.txt','.log')
$all = Get-ChildItem -LiteralPath $rootPath -Recurse -File -Force -ErrorAction SilentlyContinue -ErrorVariable +scanErrors | Where-Object { $_.FullName -notmatch '[\\/](\.git|node_modules|\.vs)[\\/]' }
foreach ($err in $scanErrors) { $errors.Add($err.ToString()) }
foreach ($f in $all) {
  if ($extensions -notcontains $f.Extension.ToLowerInvariant() -and $f.Name -notin @('CMakeLists.txt','Makefile','.gitignore')) { continue }
  $sha = ''
  try { $sha = (Get-FileHash -LiteralPath $f.FullName -Algorithm SHA256).Hash.ToLowerInvariant() }
  catch { $errors.Add("HASH $($f.FullName): $_") }
  $relative = $f.FullName.Substring($rootPath.Length).TrimStart('\')
  $nes = $null
  if ($f.Extension -ieq '.nes') {
    try {
      $stream = [System.IO.File]::OpenRead($f.FullName)
      try {
        $header = New-Object byte[] 16
        if ($stream.Read($header,0,16) -eq 16 -and $header[0] -eq 78 -and $header[1] -eq 69 -and $header[2] -eq 83 -and $header[3] -eq 26) {
          $mapper = (($header[6] -shr 4) -bor ($header[7] -band 0xF0))
          $nes = "iNES mapper=$mapper PRG16K=$($header[4]) CHR8K=$($header[5]) flags6=$($header[6]) flags7=$($header[7])"
          if (($header[7] -band 12) -eq 8) { $nes += ' NES2-header: mapper may require extended decoding' }
        } else { $nes = 'Invalid or unrecognized iNES header' }
      } finally { $stream.Dispose() }
    } catch { $errors.Add("HEADER $($f.FullName): $_") }
  }
  $files.Add([pscustomobject]@{ RelativePath=$relative; Bytes=$f.Length; ModifiedUtc=$f.LastWriteTimeUtc.ToString('o'); SHA256=$sha; NESHeader=$nes })
}
$files | Export-Csv -LiteralPath $csv -NoTypeInformation -Encoding UTF8
$folders = Get-ChildItem -LiteralPath $rootPath -Directory -Force | ForEach-Object {
  $git = Join-Path $_.FullName '.git'
  [pscustomobject]@{ Name=$_.Name; GitPresent=(Test-Path -LiteralPath $git); FileCount=@($files | Where-Object { $_.RelativePath.StartsWith($_.Name+'\',[StringComparison]::OrdinalIgnoreCase) }).Count }
}
$dupes = $files | Where-Object SHA256 | Group-Object SHA256 | Where-Object Count -gt 1 | ForEach-Object { [pscustomobject]@{ SHA256=$_.Name; Paths=@($_.Group.RelativePath) } }
$summary = [pscustomobject]@{ Root=$rootPath; GeneratedUtc=(Get-Date).ToUniversalTime().ToString('o'); Folders=@($folders); ROMs=@($files | Where-Object { $_.RelativePath -match '\.(nes|fds)$' }); DuplicateHashes=@($dupes); FileReport=$csv; Errors=@($errors) }
$summary | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $json -Encoding UTF8
$errors | Set-Content -LiteralPath $errorsFile -Encoding UTF8
Write-Host "Inventory complete. No source files were moved or modified."
Write-Host "CSV: $csv"
Write-Host "Summary: $json"
Write-Host "Errors: $errorsFile"
