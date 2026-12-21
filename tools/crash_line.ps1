<#
.SYNOPSIS
    Retrouve la ligne d'une erreur fatale AutoIt dans le script fusionne d'une
    version publiee (issue #1095).

.DESCRIPTION
    Un crash de release cite un numero de ligne :
        "TeacherStoryGame.exe" (41234) : ==> Variable used without being declared.:
    Ce n'est PAS la ligne 41234 du script fusionne
    build\stripped\TeacherStory-<version>-stripped.au3 : Aut2Exe compile le
    script sans ses lignes vides, ses commentaires (;, #cs...#ce) ni ses
    directives #pragma, et une instruction coupee par " _" n'y compte que pour
    une ligne, numerotee comme sa premiere ligne. Les autres directives
    (#Region, #forceref, #NoTrayIcon...) et les lignes Func / EndFunc comptent.
    Regles mesurees avec Aut2Exe x64 (AutoIt 3.3.16).

    Ce script rejoue cette numerotation et affiche la ligne fautive dans son
    contexte. Le script fusionne est pris dans build\stripped\, sinon telecharge
    depuis la release de la version (gh authentifie) : depot public
    TeacherStory-source, ou depot prive pour les versions anterieures.

.PARAMETER Version
    Version x.y.z du jeu qui a plante (game_version du report.json).

.PARAMETER Line
    Numero de ligne de l'erreur, entre parentheses dans le message.

.PARAMETER Launcher
    Erreur du launcher (TeacherStory.exe) au lieu du jeu (TeacherStoryGame.exe).

.PARAMETER Script
    Chemin d'un script compile, a la place de -Version.

.PARAMETER Context
    Nombre de lignes affichees avant et apres la ligne fautive.

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File tools\crash_line.ps1 -Version 0.2.0 -Line 41234
#>
[CmdletBinding(DefaultParameterSetName = 'Version')]
param(
    [Parameter(Mandatory = $true, ParameterSetName = 'Version')]
    [ValidatePattern('^\d+\.\d+\.\d+$')]
    [string]$Version,

    [Parameter(Mandatory = $true, ParameterSetName = 'Script')]
    [string]$Script,

    [Parameter(Mandatory = $true)]
    [ValidateRange(1, [int]::MaxValue)]
    [int]$Line,

    [Parameter(ParameterSetName = 'Version')]
    [switch]$Launcher,

    [ValidateRange(0, 100)]
    [int]$Context = 5
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version 2

$RepoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$PrivateRepo = 'TommyDDR/TeacherStory'
$PublicRepo = 'TommyDDR/TeacherStory-source'

function Fail([string]$Message) {
    throw "crash_line : $Message"
}

if ($PSCmdlet.ParameterSetName -eq 'Version') {
    $suffix = ''
    if ($Launcher) {
        $suffix = '-launcher'
    }
    $name = "TeacherStory-$Version$suffix-stripped.au3"
    $strippedDir = Join-Path $RepoRoot 'build\stripped'
    $Script = Join-Path $strippedDir $name
    if (-not (Test-Path -LiteralPath $Script)) {
        New-Item -ItemType Directory -Path $strippedDir -Force | Out-Null
        # Release publique du depot des sources (issue #1511), sinon release
        # privee des versions publiees avant elle.
        foreach ($repo in @($PublicRepo, $PrivateRepo)) {
            Write-Host "$name absent de build\stripped : telechargement depuis la release v$Version de $repo"
            # Sous Windows PowerShell 5.1, le stderr d'une commande native leve
            # une exception avec ErrorActionPreference = Stop ("release not
            # found" est attendu sur le premier depot pour une ancienne version).
            $ErrorActionPreference = 'Continue'
            & gh release download "v$Version" --repo $repo --pattern $name --dir $strippedDir 2>&1 | Out-Null
            $downloadExit = $LASTEXITCODE
            $ErrorActionPreference = 'Stop'
            if ($downloadExit -eq 0 -and (Test-Path -LiteralPath $Script)) {
                break
            }
        }
        if (-not (Test-Path -LiteralPath $Script)) {
            Fail "script fusionne de la version $Version introuvable (releases v$Version de $PublicRepo et $PrivateRepo)."
        }
    }
}
if (-not (Test-Path -LiteralPath $Script)) {
    Fail "script introuvable : $Script"
}

# Lu en UTF-8 par .NET : Get-Content de Windows PowerShell 5.1 corrompt les accents.
$lines = [System.IO.File]::ReadAllLines((Resolve-Path -LiteralPath $Script).Path, (New-Object System.Text.UTF8Encoding($false)))

# Une ligne terminee par " _" se poursuit sur la suivante.
function Test-Continued([string]$Text) {
    return $Text -match '(^|\s)_\s*$'
}

$logical = 0
$inBlockComment = $false
$first = -1
$last = -1
for ($i = 0; $i -lt $lines.Count; $i++) {
    $text = $lines[$i].Trim()
    if ($inBlockComment) {
        if ($text -match '^#(ce|comments-end)\b') {
            $inBlockComment = $false
        }
        continue
    }
    if ($text -match '^#(cs|comments-start)\b') {
        $inBlockComment = $true
        continue
    }
    if ($text -eq '' -or $text.StartsWith(';') -or $text -match '^#pragma\b') {
        continue
    }

    # Ligne logique : la ligne courante et ses continuations.
    $start = $i
    while ((Test-Continued $lines[$i]) -and $i + 1 -lt $lines.Count) {
        $i++
    }
    $logical++
    if ($logical -eq $Line) {
        $first = $start
        $last = $i
        break
    }
}

if ($first -lt 0) {
    Fail "le script ne compte que $logical lignes compilees (ligne $Line demandee)."
}

$scriptName = [System.IO.Path]::GetFileName($Script)
if ($first -eq $last) {
    Write-Host "Ligne compilee $Line = ligne $($first + 1) de $scriptName"
} else {
    Write-Host "Ligne compilee $Line = lignes $($first + 1) a $($last + 1) de $scriptName"
}

# Fonction englobante : derniere ligne Func avant l'erreur, sauf si un EndFunc
# l'a refermee (erreur au niveau principal du script).
for ($j = $first; $j -ge 0; $j--) {
    $text = $lines[$j].Trim()
    if ($j -lt $first -and $text -match '^EndFunc\b') {
        break
    }
    if ($text -match '^Func\s+([\w]+)') {
        Write-Host "Dans la fonction $($Matches[1])"
        break
    }
}
Write-Host ''

$from = [Math]::Max(0, $first - $Context)
$to = [Math]::Min($lines.Count - 1, $last + $Context)
$width = ($to + 1).ToString().Length
for ($k = $from; $k -le $to; $k++) {
    $marker = '   '
    if ($k -ge $first -and $k -le $last) {
        $marker = '>> '
    }
    Write-Host ($marker + ($k + 1).ToString().PadLeft($width) + ' | ' + $lines[$k])
}
