<#
.SYNOPSIS
    Construit le paquet distribuable de Teacher Story (issue #1091).

.DESCRIPTION
    Produit, sans jamais copier les sources :
      dist\TeacherStory-<version>.zip          paquet a distribuer
      dist\TeacherStory-<version>.zip.sha256   empreinte SHA-256 du paquet
      build\stripped\TeacherStory-<version>-stripped.au3
                                               script exact compile dans l'exe :
                                               les numeros de ligne des erreurs
                                               fatales renvoient a CE fichier.
                                               A conserver pour chaque version
                                               publiee.

    Etapes :
      1. Au3Stripper /MergeOnly sur src\main.au3 : tout le script fusionne en un
         fichier, commentaires retires, AUCUNE fonction retiree. Le mode par
         defaut supprime les fonctions qu'il croit inutilisees et casse celles
         appelees par Call($variable) (hooks d'animation, file sequencee...).
         Pas de renommage des identifiants pour la meme raison.
      2. Dans le script fusionne, les deux lignes de src\Version.au3 passent en
         mode release (numero de version, $GAME_IS_RELEASE = True). Le fichier
         versionne n'est jamais modifie.
      3. Au3Check, puis Aut2Exe x64 sans UPX (UPX declenche les antivirus).
      4. Paquet TeacherStory\ : exe, sqlite3_x64.dll, assets\, lang\,
         LICENCE.txt ; toute autre extension fait echouer le build.
      5. Zip par tar.exe (Windows 10+) : chemins en '/', meme outil que
         l'extraction des mises a jour.

    Toutes les lectures et ecritures de texte passent par .NET en UTF-8 :
    Get-Content / Set-Content de Windows PowerShell 5.1 corrompent les accents.

.PARAMETER Version
    Numero de version x.y.z.

.PARAMETER AutoItDir
    Dossier d'installation d'AutoIt, si ce n'est pas Program Files (x86)\AutoIt3
    ou Program Files\AutoIt3. Au3Stripper vient de SciTE4AutoIt3, installe dans
    son sous-dossier SciTE.

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File tools\build_release.ps1 -Version 0.1.0
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [ValidatePattern('^\d+\.\d+\.\d+$')]
    [string]$Version,

    [string]$AutoItDir = ''
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version 2

$Utf8NoBom = New-Object System.Text.UTF8Encoding($false)
$Utf8Bom = New-Object System.Text.UTF8Encoding($true)

$RepoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$SrcDir = Join-Path $RepoRoot 'src'
$BuildDir = Join-Path $RepoRoot 'build'
$WorkDir = Join-Path $BuildDir 'work'
$StrippedDir = Join-Path $BuildDir 'stripped'
$DistDir = Join-Path $RepoRoot 'dist'
$PackageName = 'TeacherStory'
$ExeName = 'TeacherStoryGame.exe'
$ZipName = "TeacherStory-$Version.zip"

# Extensions admises dans le paquet : tout le reste (sources, scripts, notes)
# fait echouer le build.
$AllowedExtensions = @('.exe', '.dll', '.png', '.jpg', '.mp3', '.wav', '.ttf', '.txt')

function Fail([string]$Message) {
    throw "build_release : $Message"
}

function Step([string]$Message) {
    Write-Host "== $Message"
}

function Find-AutoItDir {
    if ($AutoItDir -ne '') {
        return $AutoItDir
    }
    foreach ($candidate in @("${env:ProgramFiles(x86)}\AutoIt3", "$env:ProgramFiles\AutoIt3")) {
        if (Test-Path (Join-Path $candidate 'AutoIt3.exe')) {
            return $candidate
        }
    }
    Fail 'AutoIt introuvable : installer AutoIt, ou passer -AutoItDir.'
}

# Lance un outil fenetre masquee et attend sa fin, avec un delai maximal : un
# outil AutoIt qui ouvrirait une boite de dialogue masquee bloquerait sinon le
# build indefiniment.
function Invoke-Tool([string]$FilePath, [string[]]$Arguments, [string]$LogPath, [int]$TimeoutSeconds) {
    $startArgs = @{
        FilePath     = $FilePath
        ArgumentList = $Arguments
        WindowStyle  = 'Hidden'
        PassThru     = $true
    }
    if ($LogPath -ne '') {
        $startArgs['RedirectStandardOutput'] = $LogPath
    }
    $process = Start-Process @startArgs
    if (-not $process.WaitForExit($TimeoutSeconds * 1000)) {
        Stop-Process -Id $process.Id -Force
        Fail "$([System.IO.Path]::GetFileName($FilePath)) n'a pas termine en $TimeoutSeconds s (boite de dialogue d'erreur ?)."
    }
}

# Remplace $Old par $New dans $Text, en exigeant exactement une occurrence.
function Edit-Once([string]$Text, [string]$Old, [string]$New) {
    $count = ([regex]::Matches($Text, [regex]::Escape($Old))).Count
    if ($count -ne 1) {
        Fail "'$Old' trouve $count fois dans le script fusionne (attendu : 1)."
    }
    return $Text.Replace($Old, $New)
}

# ---------------------------------------------------------------------------
Step "Teacher Story $Version"

$AutoIt = Find-AutoItDir
$Stripper = Join-Path $AutoIt 'SciTE\au3Stripper\AU3Stripper.exe'
$Au3Check = Join-Path $AutoIt 'Au3Check.exe'
$Aut2Exe = Join-Path $AutoIt 'Aut2Exe\Aut2exe_x64.exe'
foreach ($tool in @($Stripper, $Au3Check, $Aut2Exe)) {
    if (-not (Test-Path $tool)) {
        Fail "outil introuvable : $tool (Au3Stripper est fourni par SciTE4AutoIt3)."
    }
}
$Tar = Join-Path $env:SystemRoot 'System32\tar.exe'
if (-not (Test-Path $Tar)) {
    Fail "tar.exe introuvable ($Tar) : Windows 10 1803 ou plus recent requis."
}

if (Test-Path $WorkDir) {
    Remove-Item -LiteralPath $WorkDir -Recurse -Force
}
New-Item -ItemType Directory -Path $WorkDir | Out-Null

# --- 1. Fusion du script -----------------------------------------------------
Step 'Au3Stripper /MergeOnly'
$MainScript = Join-Path $SrcDir 'main.au3'
# Au3Stripper ecrit sa sortie a cote du script : deplacee aussitot hors de src\
# (et ignoree par git si le build s'interrompt avant).
$StrippedInSrc = Join-Path $SrcDir 'main_stripped.au3'
$StripperLog = Join-Path $WorkDir 'au3stripper.log'
$Merged = Join-Path $WorkDir 'main_merged.au3'
try {
    if (Test-Path $StrippedInSrc) {
        Remove-Item -LiteralPath $StrippedInSrc -Force
    }
    Invoke-Tool $Stripper @("`"$MainScript`"", '/MergeOnly', '/autoit3dir', "`"$AutoIt`"") $StripperLog 600
    $stripperOutput = [System.IO.File]::ReadAllText($StripperLog)
    if ($stripperOutput -match '\*\*\* ERROR' -or -not (Test-Path $StrippedInSrc)) {
        Fail "Au3Stripper en erreur, voir $StripperLog"
    }
    Move-Item -LiteralPath $StrippedInSrc -Destination $Merged -Force
} finally {
    if (Test-Path $StrippedInSrc) {
        Remove-Item -LiteralPath $StrippedInSrc -Force
    }
}

# --- 2. Mode release ---------------------------------------------------------
Step 'Version et mode release'
$source = [System.IO.File]::ReadAllText($Merged, $Utf8NoBom)
$source = Edit-Once $source 'Global Const $GAME_VERSION = "0.0.0-dev"' "Global Const `$GAME_VERSION = `"$Version`""
$source = Edit-Once $source 'Global Const $GAME_IS_RELEASE = False' 'Global Const $GAME_IS_RELEASE = True'
$header = @(
    "#pragma compile(FileVersion, $Version.0)",
    "#pragma compile(ProductVersion, $Version)",
    '#pragma compile(ProductName, Teacher Story)',
    '#pragma compile(FileDescription, Teacher Story)'
) -join "`r`n"
# Script exact compile, conserve tel quel : ses numeros de ligne sont ceux des
# erreurs fatales. BOM UTF-8 : aucune ambiguite d'encodage pour Aut2Exe.
$Final = Join-Path $WorkDir "TeacherStory-$Version-stripped.au3"
[System.IO.File]::WriteAllText($Final, $header + "`r`n" + $source, $Utf8Bom)
# #pragma compile(Icon, icon.ico) de main.au3 est relative au script compile.
Copy-Item -LiteralPath (Join-Path $SrcDir 'icon.ico') -Destination $WorkDir

# --- 3. Controle et compilation ------------------------------------------------
Step 'Au3Check'
$Au3CheckLog = Join-Path $WorkDir 'au3check.log'
Invoke-Tool $Au3Check @('-q', "`"$Final`"") $Au3CheckLog 600
$checkOutput = [System.IO.File]::ReadAllText($Au3CheckLog)
if ($checkOutput -match ':\s*error:') {
    Fail "Au3Check signale des erreurs dans le script fusionne, voir $Au3CheckLog"
}

Step 'Aut2Exe x64'
$Exe = Join-Path $WorkDir $ExeName
Invoke-Tool $Aut2Exe @('/in', "`"$Final`"", '/out', "`"$Exe`"", '/icon', "`"$(Join-Path $WorkDir 'icon.ico')`"", '/x64', '/nopack', '/comp', '4') '' 600
if (-not (Test-Path $Exe)) {
    Fail 'Aut2Exe n''a produit aucun exe.'
}
$exeBytes = [System.IO.File]::ReadAllBytes($Exe)
$peOffset = [BitConverter]::ToInt32($exeBytes, 0x3C)
if ([BitConverter]::ToUInt16($exeBytes, $peOffset + 4) -ne 0x8664) {
    Fail "$ExeName n'est pas un executable x64."
}
$fileVersion = (Get-Item -LiteralPath $Exe).VersionInfo.FileVersion
if ($fileVersion -ne "$Version.0") {
    Fail "$ExeName porte la version '$fileVersion' au lieu de '$Version.0'."
}

# --- 4. Paquet -----------------------------------------------------------------
Step 'Paquet'
$PackageParent = Join-Path $WorkDir 'package'
$PackageRoot = Join-Path $PackageParent $PackageName
New-Item -ItemType Directory -Path $PackageRoot | Out-Null
Copy-Item -LiteralPath $Exe -Destination $PackageRoot
Copy-Item -LiteralPath (Join-Path $SrcDir 'sqlite3_x64.dll') -Destination $PackageRoot
Copy-Item -LiteralPath (Join-Path $RepoRoot 'assets') -Destination $PackageRoot -Recurse
Copy-Item -LiteralPath (Join-Path $RepoRoot 'lang') -Destination $PackageRoot -Recurse
Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'release\LICENCE.txt') -Destination $PackageRoot
# Notes de dossier (assets\README.md) : documentation du depot, pas du jeu.
Get-ChildItem -LiteralPath $PackageRoot -Recurse -File -Filter '*.md' | Remove-Item -Force

$packageFiles = @(Get-ChildItem -LiteralPath $PackageRoot -Recurse -File)
$unexpected = @($packageFiles | Where-Object { $AllowedExtensions -notcontains $_.Extension.ToLowerInvariant() })
if ($unexpected.Count -gt 0) {
    Fail ("fichiers inattendus dans le paquet : " + (($unexpected | ForEach-Object { $_.FullName.Substring($PackageRoot.Length + 1) }) -join ', '))
}
$executables = @($packageFiles | Where-Object { $_.Extension -ieq '.exe' })
if ($executables.Count -ne 1 -or $executables[0].Name -ne $ExeName) {
    Fail "le paquet doit contenir un seul exe, $ExeName."
}

# --- 5. Zip et empreinte ---------------------------------------------------------
Step 'Zip'
New-Item -ItemType Directory -Path $DistDir -Force | Out-Null
$Zip = Join-Path $DistDir $ZipName
if (Test-Path $Zip) {
    Remove-Item -LiteralPath $Zip -Force
}
& $Tar -a -c -f $Zip -C $PackageParent $PackageName
if ($LASTEXITCODE -ne 0) {
    Fail "tar.exe a echoue (code $LASTEXITCODE)."
}
$zipEntries = @(& $Tar -t -f $Zip)
if ($zipEntries.Count -lt $packageFiles.Count -or @($zipEntries | Where-Object { $_ -notlike "$PackageName/*" }).Count -gt 0) {
    Fail 'contenu du zip inattendu (entrees hors de TeacherStory/ ou manquantes).'
}

$hash = (Get-FileHash -LiteralPath $Zip -Algorithm SHA256).Hash.ToLowerInvariant()
[System.IO.File]::WriteAllText("$Zip.sha256", "$hash  $ZipName`n", $Utf8NoBom)

New-Item -ItemType Directory -Path $StrippedDir -Force | Out-Null
Copy-Item -LiteralPath $Final -Destination $StrippedDir -Force

$zipSizeMb = [math]::Round((Get-Item -LiteralPath $Zip).Length / 1MB, 1)
Write-Host ''
Write-Host "Paquet   : $Zip ($zipSizeMb Mo, $($packageFiles.Count) fichiers)"
Write-Host "SHA-256  : $hash"
Write-Host "Script   : $(Join-Path $StrippedDir ([System.IO.Path]::GetFileName($Final)))"
