$ErrorActionPreference='Stop'
Set-Location $PSScriptRoot
Add-Type -AssemblyName System.IO.Compression.FileSystem
$refs=@('mscorlib','System','System.Core','System.Drawing','System.Windows.Forms','System.IO.Compression','System.IO.Compression.FileSystem')|ForEach-Object{[Microsoft.CodeAnalysis.MetadataReference]::CreateFromFile("$PWD/../refs/build/.NETFramework/v4.8/$_.dll")}
foreach($mode in 'Launcher','Setup'){
 $units=if($mode -eq 'Setup'){'Catalog','Engine','Setup'}else{'Catalog','Launcher'}
 $sources=foreach($unit in $units){[Microsoft.CodeAnalysis.CSharp.CSharpSyntaxTree]::ParseText([IO.File]::ReadAllText("$PWD/$unit.cs"),[Microsoft.CodeAnalysis.CSharp.CSharpParseOptions]::Default.WithLanguageVersion([Microsoft.CodeAnalysis.CSharp.LanguageVersion]::CSharp5))}
 $options=[Microsoft.CodeAnalysis.CSharp.CSharpCompilationOptions]::new([Microsoft.CodeAnalysis.OutputKind]::WindowsApplication).WithPlatform([Microsoft.CodeAnalysis.Platform]::X64)
 $cc=[Microsoft.CodeAnalysis.CSharp.CSharpCompilation]::Create($mode,[Microsoft.CodeAnalysis.SyntaxTree[]]$sources,[Microsoft.CodeAnalysis.MetadataReference[]]$refs,$options)
 $stream=[IO.MemoryStream]::new()
 if($mode -eq 'Setup'){
  [IO.File]::Delete("$PWD/files.zip")
  [IO.Compression.ZipFile]::CreateFromDirectory("$PWD/Payload","$PWD/files.zip")
  $res=[Microsoft.CodeAnalysis.ResourceDescription]::new('Payload',[Func[IO.Stream]]{[IO.File]::OpenRead("$PWD/files.zip")},$true)
  $result=$cc.Emit($stream,$null,$null,$null,[Microsoft.CodeAnalysis.ResourceDescription[]]@($res),$null,[Threading.CancellationToken]::None)
  $outputFile="$PWD/Installer.exe"
 }else{$result=$cc.Emit($stream);$outputFile="$PWD/Payload/common/DisplaySettings.exe"}
 if(!$result.Success){throw ($result.Diagnostics|Out-String)}
 [IO.File]::WriteAllBytes($outputFile,$stream.ToArray())
 "$mode $($stream.Length)"
}
