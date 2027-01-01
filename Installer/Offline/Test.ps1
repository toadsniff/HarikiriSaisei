param([string]$ExePath="$PSScriptRoot/Installer.exe")
$ErrorActionPreference='Stop'
$lib=[Reflection.Assembly]::Load([IO.File]::ReadAllBytes($ExePath))
$engine=$lib.GetType('Engine')
$catalog=$lib.GetType('Game')
$tempPath=Join-Path ([IO.Path]::GetTempPath()) ('Offline-Test-'+[guid]::NewGuid().ToString('N'))
[void][IO.Directory]::CreateDirectory($tempPath)
try{
 $romFile=[IO.Path]::Combine($tempPath,'test.nes')
 [IO.File]::WriteAllText($romFile,'invalid fixture')
 try{$catalog::Identify($romFile); throw 'Accepted arbitrary input'}catch{if($_.Exception.GetBaseException().Message -notlike '*five supported*'){throw}}
 $entries=$catalog::All
 for($i=0;$i -lt 5;$i++){
  $current=$entries[$i]
  $target=$engine::Suggest($tempPath,$current)
  if($engine::Suggest($target,$current) -ne $target){throw 'Repeated path'}
  [IO.File]::WriteAllText($romFile,('test-only-'+$i))
  $fixture=$catalog::new($current.Id,$current.Title,$current.Launcher,$catalog::Digest($romFile),$current.Runtime)
  $entries[$i]=$fixture
  try{
   $engine::Install($fixture,$romFile,$target)
   $checkRom=Join-Path $target 'runtime/cartridge/game.nes'
   if($catalog::Digest($romFile) -ne $catalog::Digest($checkRom)){throw 'ROM copy'}
   if($catalog::Digest((Join-Path $target $current.Launcher)) -ne $catalog::Digest((Join-Path $target 'DisplaySettings.exe'))){throw 'Launcher identity'}
   if($current.Runtime -ne $catalog::Digest((Join-Path $target 'runtime/runtime.exe'))){throw 'runtime'}
   $sav=Join-Path $target 'runtime/saves/game.sav'
   if($i -eq 4){$dataBytes=[IO.File]::ReadAllBytes($sav);if($dataBytes.Length -ne 5120 -or $dataBytes[0x13fd] -ne 75){throw 'template'}}elseif(Test-Path $sav){throw 'unexpected save'}
   try{$engine::Install($fixture,$romFile,$target); throw 'Overwritten'}catch{if($_.Exception.GetBaseException().Message -notlike 'Choose a new folder*'){throw}}
   "OK $($current.Id) | $target"
  }finally{$entries[$i]=$current}
 }
}finally{[IO.Directory]::Delete($tempPath,$true)}
