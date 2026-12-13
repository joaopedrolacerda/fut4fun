$ErrorActionPreference = "Stop"
Push-Location $PSScriptRoot
try {
    & "$env:WINDIR\Microsoft.NET\Framework64\v4.0.30319\csc.exe" /nologo /target:winexe /platform:x64 /optimize+ /r:System.IO.Compression.dll /r:System.Windows.Forms.dll /out:Atualizador.bin Atualizador.cs
    if ($LASTEXITCODE -ne 0) { throw "Falha ao compilar o atualizador" }
} finally {
    Pop-Location
}