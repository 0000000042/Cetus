# Launch this checkout from source in its own .venv (Python 3.11-3.14 x64). onnxruntime-directml uses a discrete
# GPU through DirectML when there is one and the CPU everywhere else.
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot
$python = Join-Path $root '.venv\Scripts\python.exe'
if (-not (Test-Path -LiteralPath $python)) {
    $bootstrap = if ($env:CETUS_PYTHON) { $env:CETUS_PYTHON } else { 'python' }
    & $bootstrap -m venv (Join-Path $root '.venv')
    if ($LASTEXITCODE) { throw 'Install Python 3.11-3.14 x64 with tkinter, then retry.' }
}
# exit 2: an older checkout installed the CPU-only onnxruntime, which cannot coexist with onnxruntime-directml
$check = @'
import importlib.metadata as m, importlib.util as u, sys
def has(dist):
    try: return bool(m.version(dist))
    except m.PackageNotFoundError: return False
if has('onnxruntime'): sys.exit(2)
sys.exit(0 if has('onnxruntime-directml') and all(u.find_spec(n) for n in ('tkinter', 'numpy', 'PIL', 'onnxruntime', 'pywt')) else 1)
'@
& $python -c $check
$state = $LASTEXITCODE
if ($state -eq 2) { & $python -m pip uninstall -y onnxruntime }
if ($state) {
    & $python -m pip install -r (Join-Path $root 'requirements.txt')
    if ($LASTEXITCODE) { throw 'Could not install the dependencies (requirements.txt).' }
}
$dir = if ($env:CETUS_MODEL_DIR) { $env:CETUS_MODEL_DIR } else { Join-Path $root 'models' }
$model = Join-Path $dir 'yolo11s.onnx'
$sha = '1ef4623cd9860d461abd7633063256c6d23e8ede3bc01755650c04e7f30620a5'
if (-not (Test-Path -LiteralPath $model)) {
    [void](New-Item -ItemType Directory -Force $dir)
    $tmp = Join-Path $dir ([guid]::NewGuid().ToString() + '.part')
    try {
        Invoke-WebRequest -UseBasicParsing -Uri 'https://github.com/0000000042/Cetus/releases/download/v1.0.0/yolo11s.onnx' -OutFile $tmp
        if ((Get-FileHash -LiteralPath $tmp).Hash -ne $sha) { throw 'Model checksum failed. Retry the download.' }
        Move-Item -LiteralPath $tmp -Destination $model
    } finally {
        if (Test-Path -LiteralPath $tmp) { Remove-Item -LiteralPath $tmp }
    }
}
& $python (Join-Path $root 'src\hud_app.py') @args
exit $LASTEXITCODE
