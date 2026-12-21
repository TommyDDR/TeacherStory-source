<#
.SYNOPSIS
    Construit le paquet distribuable de Teacher Story (issues #1091, #1093).

.DESCRIPTION
    Produit, sans jamais copier les sources :
      dist\TeacherStory-<version>.zip          paquet a distribuer (installation
                                               et mise a jour)
      dist\TeacherStory-<version>.zip.sha256   empreinte SHA-256 du paquet
      dist\latest.json                         manifest lu par le launcher
      build\stripped\TeacherStory-<version>-stripped.au3
      build\stripped\TeacherStory-<version>-launcher-stripped.au3
                                               scripts exacts compiles dans les
                                               exe : tools\crash_line.ps1 y
                                               retrouve la ligne d'une erreur
                                               fatale (son numero n'est pas
                                               celui du fichier). A conserver
                                               pour chaque version publiee.

    Paquet :
      TeacherStory\
        TeacherStory.exe        launcher (launcher\Launcher.au3)
        LICENCE.txt
        game\
          TeacherStoryGame.exe  jeu (src\main.au3)
          sqlite3_x64.dll, assets\, lang\

    Etapes, pour le jeu puis le launcher :
      1. Au3Stripper /MergeOnly : tout le script fusionne en un fichier,
         commentaires retires, AUCUNE fonction retiree. Le mode par defaut
         supprime les fonctions qu'il croit inutilisees et casse celles appelees
         par Call($variable) (hooks d'animation, file sequencee...). Pas de
         renommage des identifiants pour la meme raison.
      2. Jeu seulement : dans le script fusionne, les deux lignes de
         src\Version.au3 passent en mode release (numero de version,
         $GAME_IS_RELEASE = True), et la cle de dev de src\SaveIntegrity.au3
         est remplacee par la cle de release (signature des sauvegardes, issue
         #1411). Les fichiers versionnes ne sont jamais modifies.
      3. Au3Check, puis Aut2Exe x64 sans UPX (UPX declenche les antivirus) ; les
         deux exe portent la version du paquet.
    Avant tout : tools\check_assets.ps1, chaque fichier de assets\ doit etre
    utilise par le jeu (assets\ est copie en entier dans le paquet).
    Puis paquet (liste d'extensions controlee), zip par tar.exe (chemins en '/',
    meme outil que l'extraction des mises a jour) et manifest.

    Toutes les lectures et ecritures de texte passent par .NET en UTF-8 :
    Get-Content / Set-Content de Windows PowerShell 5.1 corrompent les accents.

.PARAMETER Version
    Numero de version x.y.z.

.PARAMETER Notes
    Notes de version affichees par le launcher (texte libre, retours a la ligne
    admis).

.PARAMETER NotesEn
    Notes en anglais, pour les joueurs en anglais (-Notes si absentes).

.PARAMETER NotesEs
    Notes en espagnol, pour les joueurs en espagnol (-Notes si absentes).

.PARAMETER BaseUrl
    Adresse du dossier ou le zip sera publie : l'URL du manifest vaut
    <BaseUrl>/TeacherStory-<version>.zip. Par defaut, la Release v<version> du
    depot public TeacherStory-source. Pour un test local : un dossier
    (C:\...) ou http://localhost:<port>.

.PARAMETER InitSaveKey
    Cle de signature des sauvegardes : variable d'environnement
    SAVE_INTEGRITY_KEY si elle est definie (CI), sinon
    tools\release\save_integrity.key (ignoree par git).
    Cree ce fichier s'il n'existe pas encore. A ne faire QU'UNE FOIS : la
    cle doit rester la meme pour toutes les versions publiees, sinon aucune
    sauvegarde de joueur ne se charge plus. La conserver en lieu sur.

.PARAMETER AutoItDir
    Dossier d'installation d'AutoIt, si ce n'est pas Program Files (x86)\AutoIt3
    ou Program Files\AutoIt3. Au3Stripper vient de SciTE4AutoIt3, installe dans
    son sous-dossier SciTE.

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File tools\build_release.ps1 -Version 0.1.0 -Notes "Premiere version"
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [ValidatePattern('^\d+\.\d+\.\d+$')]
    [string]$Version,

    [string]$Notes = '',

    [string]$NotesEn = '',

    [string]$NotesEs = '',

    [string]$BaseUrl = '',

    [string]$AutoItDir = '',

    [switch]$InitSaveKey
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version 2

$Utf8NoBom = New-Object System.Text.UTF8Encoding($false)
$Utf8Bom = New-Object System.Text.UTF8Encoding($true)

$RepoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$SrcDir = Join-Path $RepoRoot 'src'
$LauncherDir = Join-Path $RepoRoot 'launcher'
$BuildDir = Join-Path $RepoRoot 'build'
$WorkDir = Join-Path $BuildDir 'work'
$StrippedDir = Join-Path $BuildDir 'stripped'
$DistDir = Join-Path $RepoRoot 'dist'
$PackageName = 'TeacherStory'
$GameExeName = 'TeacherStoryGame.exe'
$LauncherExeName = 'TeacherStory.exe'
$ZipName = "TeacherStory-$Version.zip"
$SaveKeyPath = Join-Path $PSScriptRoot 'release\save_integrity.key'
# Ligne de src\SaveIntegrity.au3 remplacee dans le script fusionne du jeu.
$DevSaveKeyLine = 'Global Const $SAVE_INTEGRITY_KEY = "5465616368657253746f72792d6465762d636c652d6e6f6e2d7365637265746521"'
if ($BaseUrl -eq '') {
    $BaseUrl = "https://github.com/TommyDDR/TeacherStory-source/releases/download/v$Version"
}
# En CI (issue #1511), la cle vient du secret SAVE_INTEGRITY_KEY du depot
# public, passe dans cette variable d'environnement.
$SaveKeyEnvName = 'SAVE_INTEGRITY_KEY'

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

# Supprime un dossier en retentant quelques fois : juste apres un build, l'IDE
# ou l'antivirus peut encore tenir un fichier du dossier de travail ouvert.
function Remove-DirWithRetry([string]$Path) {
    for ($attempt = 1; $attempt -le 5; $attempt++) {
        try {
            Remove-Item -LiteralPath $Path -Recurse -Force
            return
        } catch {
            if ($attempt -eq 5) {
                Fail "impossible de vider $Path : $($_.Exception.Message)"
            }
            Start-Sleep -Milliseconds 500
        }
    }
}

# Cle de signature des sauvegardes (issue #1411) : 64 caracteres hexadecimaux
# lus dans $SaveKeyPath, jamais versionnes. -InitSaveKey la cree une fois.
function Get-SaveKey {
    $envKey = [Environment]::GetEnvironmentVariable($SaveKeyEnvName)
    if ($envKey) {
        $key = $envKey.Trim().ToLowerInvariant()
        if ($key -notmatch '^[0-9a-f]{64}$') {
            Fail "cle de signature invalide dans la variable $SaveKeyEnvName (64 caracteres hexadecimaux attendus)."
        }
        return $key
    }
    if (-not (Test-Path $SaveKeyPath)) {
        if (-not $InitSaveKey) {
            Fail "cle de signature des sauvegardes introuvable ($SaveKeyPath). Premiere release : relancer avec -InitSaveKey, puis conserver ce fichier en lieu sur. Sinon : restaurer le fichier d'origine (une nouvelle cle rendrait illisibles toutes les sauvegardes des joueurs)."
        }
        $bytes = New-Object byte[] 32
        $rng = [System.Security.Cryptography.RandomNumberGenerator]::Create()
        $rng.GetBytes($bytes)
        $rng.Dispose()
        $newKey = -join ($bytes | ForEach-Object { $_.ToString('x2') })
        New-Item -ItemType Directory -Path (Split-Path $SaveKeyPath -Parent) -Force | Out-Null
        [System.IO.File]::WriteAllText($SaveKeyPath, $newKey, $Utf8NoBom)
        Write-Host "Cle de signature des sauvegardes creee : $SaveKeyPath (A CONSERVER)"
    }
    $key = [System.IO.File]::ReadAllText($SaveKeyPath).Trim().ToLowerInvariant()
    if ($key -notmatch '^[0-9a-f]{64}$') {
        Fail "cle de signature invalide dans $SaveKeyPath (64 caracteres hexadecimaux attendus)."
    }
    return $key
}

# Remplace $Old par $New dans $Text, en exigeant exactement une occurrence.
function Edit-Once([string]$Text, [string]$Old, [string]$New) {
    $count = ([regex]::Matches($Text, [regex]::Escape($Old))).Count
    if ($count -ne 1) {
        Fail "'$Old' trouve $count fois dans le script fusionne (attendu : 1)."
    }
    return $Text.Replace($Old, $New)
}

# Fusionne, controle et compile $MainScript en $ExeName (x64). $ReleaseMode :
# passe les lignes de src\Version.au3 en mode release (jeu). Renvoie le chemin
# de l'exe ; le script compile est conserve dans build\stripped\$StrippedName.
function Build-Executable([string]$MainScript, [string]$ExeName, [string]$Description, [string]$StrippedName, [bool]$ReleaseMode) {
    $stem = [System.IO.Path]::GetFileNameWithoutExtension($MainScript)
    $scriptDir = Split-Path $MainScript -Parent

    Step "$ExeName : Au3Stripper /MergeOnly"
    # Au3Stripper ecrit sa sortie a cote du script : deplacee aussitot dans le
    # dossier de travail (et ignoree par git si le build s'interrompt avant).
    $strippedBeside = Join-Path $scriptDir "$($stem)_stripped.au3"
    $stripperLog = Join-Path $WorkDir "$stem.au3stripper.log"
    $merged = Join-Path $WorkDir "$stem.merged.au3"
    try {
        if (Test-Path $strippedBeside) {
            Remove-Item -LiteralPath $strippedBeside -Force
        }
        Invoke-Tool $Stripper @("`"$MainScript`"", '/MergeOnly', '/autoit3dir', "`"$AutoIt`"") $stripperLog 600
        $stripperOutput = [System.IO.File]::ReadAllText($stripperLog)
        if ($stripperOutput -match '\*\*\* ERROR' -or -not (Test-Path $strippedBeside)) {
            Fail "Au3Stripper en erreur sur $stem, voir $stripperLog"
        }
        Move-Item -LiteralPath $strippedBeside -Destination $merged -Force
    } finally {
        if (Test-Path $strippedBeside) {
            Remove-Item -LiteralPath $strippedBeside -Force
        }
    }

    $source = [System.IO.File]::ReadAllText($merged, $Utf8NoBom)
    if ($ReleaseMode) {
        Step "$ExeName : version et mode release"
        $source = Edit-Once $source 'Global Const $GAME_VERSION = "0.0.0-dev"' "Global Const `$GAME_VERSION = `"$Version`""
        $source = Edit-Once $source 'Global Const $GAME_IS_RELEASE = False' 'Global Const $GAME_IS_RELEASE = True'
        $source = Edit-Once $source $DevSaveKeyLine "Global Const `$SAVE_INTEGRITY_KEY = `"$SaveKey`""
    }
    $header = @(
        "#pragma compile(FileVersion, $Version.0)",
        "#pragma compile(ProductVersion, $Version)",
        '#pragma compile(ProductName, Teacher Story)',
        "#pragma compile(FileDescription, $Description)"
    ) -join "`r`n"
    # Script exact compile, conserve tel quel. BOM UTF-8 : aucune ambiguite
    # d'encodage pour Aut2Exe.
    $final = Join-Path $WorkDir $StrippedName
    [System.IO.File]::WriteAllText($final, $header + "`r`n" + $source, $Utf8Bom)

    Step "$ExeName : Au3Check"
    $checkLog = Join-Path $WorkDir "$stem.au3check.log"
    Invoke-Tool $Au3Check @('-q', "`"$final`"") $checkLog 600
    if ([System.IO.File]::ReadAllText($checkLog) -match ':\s*error:') {
        Fail "Au3Check signale des erreurs dans $StrippedName, voir $checkLog"
    }

    Step "$ExeName : Aut2Exe x64"
    $exe = Join-Path $WorkDir $ExeName
    Invoke-Tool $Aut2Exe @('/in', "`"$final`"", '/out', "`"$exe`"", '/icon', "`"$Icon`"", '/x64', '/nopack', '/comp', '4') '' 600
    if (-not (Test-Path $exe)) {
        Fail "Aut2Exe n'a produit aucun exe pour $stem."
    }
    $exeBytes = [System.IO.File]::ReadAllBytes($exe)
    $peOffset = [BitConverter]::ToInt32($exeBytes, 0x3C)
    if ([BitConverter]::ToUInt16($exeBytes, $peOffset + 4) -ne 0x8664) {
        Fail "$ExeName n'est pas un executable x64."
    }
    $fileVersion = (Get-Item -LiteralPath $exe).VersionInfo.FileVersion
    if ($fileVersion -ne "$Version.0") {
        Fail "$ExeName porte la version '$fileVersion' au lieu de '$Version.0'."
    }

    New-Item -ItemType Directory -Path $StrippedDir -Force | Out-Null
    Copy-Item -LiteralPath $final -Destination $StrippedDir -Force
    return $exe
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
$SaveKey = Get-SaveKey
$Tar = Join-Path $env:SystemRoot 'System32\tar.exe'
if (-not (Test-Path $Tar)) {
    Fail "tar.exe introuvable ($Tar) : Windows 10 1803 ou plus recent requis."
}

# assets\ est copie en entier dans le paquet : aucun fichier que le jeu ne
# charge jamais ne doit s'y trouver (issue #1399).
Step 'Assets utilises'
& (Join-Path $PSScriptRoot 'check_assets.ps1') -RepoRoot $RepoRoot
if ($LASTEXITCODE -ne 0) {
    Fail 'assets\ contient des fichiers jamais charges par le jeu (liste ci-dessus).'
}

# tar.exe ecrit les noms du zip dans la page de code OEM, sans le drapeau UTF-8 :
# un nom accentue n'est plus retrouve apres extraction et le jeu ne charge pas
# le fichier (issue #1423). Tout chemin copie dans le paquet doit etre en ASCII.
Step 'Noms de fichiers ASCII'
$nonAscii = @(foreach ($dir in @('assets', 'lang')) {
    $root = Join-Path $RepoRoot $dir
    Get-ChildItem -LiteralPath $root -Recurse |
        Where-Object { $_.FullName.Substring($RepoRoot.Length + 1) -match '[^\x20-\x7E]' } |
        ForEach-Object { $_.FullName.Substring($RepoRoot.Length + 1) }
})
if ($nonAscii.Count -gt 0) {
    Fail ("noms hors ASCII, a renommer : " + ($nonAscii -join ', '))
}

if (Test-Path $WorkDir) {
    Remove-DirWithRetry $WorkDir
}
New-Item -ItemType Directory -Path $WorkDir | Out-Null
# #pragma compile(Icon, icon.ico) de main.au3 est relative au script compile.
$Icon = Join-Path $WorkDir 'icon.ico'
Copy-Item -LiteralPath (Join-Path $SrcDir 'icon.ico') -Destination $Icon

$GameExe = Build-Executable (Join-Path $SrcDir 'main.au3') $GameExeName 'Teacher Story' "TeacherStory-$Version-stripped.au3" $true
$LauncherExe = Build-Executable (Join-Path $LauncherDir 'Launcher.au3') $LauncherExeName 'Teacher Story - lanceur et mises a jour' "TeacherStory-$Version-launcher-stripped.au3" $false

# --- Paquet ------------------------------------------------------------------------
Step 'Paquet'
$PackageParent = Join-Path $WorkDir 'package'
$PackageRoot = Join-Path $PackageParent $PackageName
$GameDir = Join-Path $PackageRoot 'game'
New-Item -ItemType Directory -Path $GameDir | Out-Null
Copy-Item -LiteralPath $LauncherExe -Destination $PackageRoot
Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'release\LICENCE.txt') -Destination $PackageRoot
Copy-Item -LiteralPath $GameExe -Destination $GameDir
Copy-Item -LiteralPath (Join-Path $SrcDir 'sqlite3_x64.dll') -Destination $GameDir
Copy-Item -LiteralPath (Join-Path $RepoRoot 'assets') -Destination $GameDir -Recurse
Copy-Item -LiteralPath (Join-Path $RepoRoot 'lang') -Destination $GameDir -Recurse
# Notes de dossier (assets\README.md) : documentation du depot, pas du jeu.
Get-ChildItem -LiteralPath $PackageRoot -Recurse -File -Filter '*.md' | Remove-Item -Force

$packageFiles = @(Get-ChildItem -LiteralPath $PackageRoot -Recurse -File)
$unexpected = @($packageFiles | Where-Object { $AllowedExtensions -notcontains $_.Extension.ToLowerInvariant() })
if ($unexpected.Count -gt 0) {
    Fail ("fichiers inattendus dans le paquet : " + (($unexpected | ForEach-Object { $_.FullName.Substring($PackageRoot.Length + 1) }) -join ', '))
}
$executables = @($packageFiles | Where-Object { $_.Extension -ieq '.exe' } | ForEach-Object { $_.FullName.Substring($PackageRoot.Length + 1) } | Sort-Object)
$expectedExecutables = @($LauncherExeName, "game\$GameExeName") | Sort-Object
if (($executables -join '|') -ne ($expectedExecutables -join '|')) {
    Fail ("executables du paquet inattendus : " + ($executables -join ', '))
}

# --- Zip, empreinte, manifest -------------------------------------------------------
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
$zipSize = (Get-Item -LiteralPath $Zip).Length
[System.IO.File]::WriteAllText("$Zip.sha256", "$hash  $ZipName`n", $Utf8NoBom)

Step 'Manifest'
# Format lu par Launcher_ParseManifest (launcher\LauncherCore.au3) : objet plat,
# cles fixes. ConvertTo-Json echappe les notes (guillemets, retours a la ligne).
$separator = '/'
if ($BaseUrl -notmatch '^(?i)https?://') {
    $separator = '\'
}
$manifest = [ordered]@{
    version = $Version
    url     = $BaseUrl.TrimEnd('/', '\') + $separator + $ZipName
    sha256  = $hash
    size    = $zipSize
    notes   = $Notes.Replace("`r`n", "`n")
}
# Notes par langue, facultatives : un launcher qui ne les connait pas lit notes.
foreach ($entry in @(@('notes_en', $NotesEn), @('notes_es', $NotesEs))) {
    if ($entry[1].Trim() -ne '') {
        $manifest[$entry[0]] = $entry[1].Replace("`r`n", "`n").Trim()
    }
}
$ManifestPath = Join-Path $DistDir 'latest.json'
[System.IO.File]::WriteAllText($ManifestPath, ($manifest | ConvertTo-Json) + "`n", $Utf8NoBom)

$zipSizeMb = [math]::Round($zipSize / 1MB, 1)
Write-Host ''
Write-Host "Paquet   : $Zip ($zipSizeMb Mo, $($packageFiles.Count) fichiers)"
Write-Host "SHA-256  : $hash"
Write-Host "Manifest : $ManifestPath -> $($manifest['url'])"
Write-Host "Scripts  : $StrippedDir"
