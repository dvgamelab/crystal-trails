# Lanza todas las sondas con TIMEOUT EXTERNO y devuelve un resumen.
#
# Por que existe, con nombres y apellidos: un error de PARSEO en una sonda deja a
# Godot headless vivo y completamente inactivo, para siempre. No imprime el error en
# stdout, no consume CPU y no termina nunca. El perro guardian que llevan las sondas
# por dentro no puede hacer nada, porque el script ni se ha cargado. La unica defensa
# es matarlo desde fuera, y por eso las sondas se lanzan SIEMPRE desde aqui.
#
# Uso:
#   pwsh -File tests\run_probes.ps1
#   pwsh -File tests\run_probes.ps1 -Probes ct_probe -TimeoutSeconds 120

param(
  [string[]] $Probes = @('bugfix_probe', 'gamefeel_probe', 'level_probe', 'h6_probe', 'h7_probe', 'h8_probe', 'ct_probe', 'ad_probe', 'reach_probe', 'world2_probe', 'ice_world_overhaul_probe', 'ice_world_authored_art_probe', 'world3_probe', 'revision_probe', 'ice_world_perf_probe', 'perf_probe', 'layout_probe'),
  [int] $TimeoutSeconds = 240,
  [string] $Godot = $(Join-Path $env:USERPROFILE '.codex\toolchains\godot4\4.7-stable\Godot_v4.7-stable_win64_console.exe')
)

# Sondas que NO pueden correr en headless, con el motivo:
#
#   layout_probe: redimensiona la ventana para comprobar la maquetacion a 16:9,
#   19,5:9, 20:9, 21:9 y 4:3. Sin ventana no hay nada que redimensionar.
#
#   perf_probe: mide llamadas de dibujado y objetos por frame. Con el renderizador
#   nulo todos esos monitores devuelven 0, asi que las comprobaciones de presupuesto
#   pasarian por "0 < limite" sin haber medido absolutamente nada. Es la misma
#   trampa que las fugas de memoria en headless, documentada en docs/QA.md.
#
# La propia sonda lo comprueba y falla si la lanzan sin ventana, pero el motivo vive
# aqui para que quien lea este script no tenga que ir a buscarlo.
$windowedProbes = @('ice_world_perf_probe', 'perf_probe', 'layout_probe')

# Y tarda mas que las demas: 90 segundos de sesion larga mas nueve niveles.
$longProbes = @{ 'perf_probe' = 300 }

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)
$tmp = Join-Path $env:TEMP 'crystaltrails_probes'
New-Item -ItemType Directory -Force -Path $tmp | Out-Null

$totalChecks = 0
$totalFails = 0
$broken = @()

foreach ($probe in $Probes) {
  $scene = "res://tests/$probe.tscn"
  if (-not (Test-Path (Join-Path $root "tests\$probe.tscn"))) {
    "{0,-16} NO EXISTE" -f $probe
    $broken += $probe
    continue
  }

  $out = Join-Path $tmp "$probe.out"
  $err = Join-Path $tmp "$probe.err"
  # Un solo argumento con las comillas puestas a mano: en PowerShell 5.1
  # -ArgumentList con array une por espacios SIN citar, y la ruta del proyecto lleva
  # un espacio ("Crystal Trails"), asi que Godot recibia dos argumentos partidos y
  # arrancaba sin proyecto. No daba error: simplemente no ejecutaba nada.
  $headless = if ($windowedProbes -contains $probe) { '' } else { '--headless ' }
  $cmdLine = '{0}--path "{1}" "{2}"' -f $headless, $root, $scene
  $proc = Start-Process -FilePath $Godot -ArgumentList $cmdLine `
    -RedirectStandardOutput $out -RedirectStandardError $err `
    -NoNewWindow -PassThru

  $limit = if ($longProbes.ContainsKey($probe)) { $longProbes[$probe] } else { $TimeoutSeconds }
  if (-not $proc.WaitForExit($limit * 1000)) {
    try { $proc.Kill() } catch {}
    "{0,-16} COLGADA (matada a los {1} s)" -f $probe, $limit
    # El motivo suele estar en stderr: un error de parseo solo aparece ahi.
    Get-Content $err -Tail 4 -ErrorAction SilentlyContinue | ForEach-Object { "    $_" }
    $broken += $probe
    continue
  }

  # Segunda espera sin limite: WaitForExit(ms) puede volver antes de que el objeto
  # tenga el codigo de salida y las redirecciones esten cerradas.
  $proc.WaitForExit()
  $text = Get-Content $out -Raw -ErrorAction SilentlyContinue
  $errText = Get-Content $err -Raw -ErrorAction SilentlyContinue

  $summary = ''
  if ($text -match '=== (\d+) comprobaciones, (\d+) fallos ===') {
    $totalChecks += [int]$Matches[1]
    $totalFails += [int]$Matches[2]
    $summary = "$($Matches[1]) comprobaciones, $($Matches[2]) fallos"
  } else {
    $summary = 'SIN RESUMEN'
    $broken += $probe
  }

  # Refresh: el objeto de Start-Process -PassThru no actualiza ExitCode por su cuenta
  # y la columna salia siempre en blanco, que es peor que no ponerla.
  $proc.Refresh()
  $code = if ($null -eq $proc.ExitCode) { '?' } else { $proc.ExitCode }
  "{0,-16} exit {1,-3} {2}" -f $probe, $code, $summary

  if ($text) {
    ($text -split "`r?`n") | Where-Object { $_ -match '^\[FALLO\]' } | ForEach-Object { "    $_" }
  }
  # Un error de script no siempre baja las comprobaciones, pero SIEMPRE importa.
  if ($errText) {
    ($errText -split "`r?`n") | Where-Object { $_ -match 'SCRIPT ERROR|Parse Error|Invalid|Cannot call' } |
      Select-Object -First 3 | ForEach-Object { "    $_" }
  }
}

''
"TOTAL: $totalChecks comprobaciones, $totalFails fallos"
if ($broken.Count -gt 0) {
  "SONDAS CON PROBLEMAS: " + ($broken -join ', ')
  exit 1
}
if ($totalFails -gt 0) { exit 1 }
exit 0
