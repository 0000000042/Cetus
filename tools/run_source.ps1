# Launch this checkout with an isolated CPU runtime. Python 3.12 x64 recommended.
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot
$python = Join-Path $root '.venv\Scripts\python.exe'
if (-not (Test-Path -LiteralPath $python)) {
    $bootstrap = if ($env:CETUS_PYTHON) { $env:CETUS_PYTHON } else { 'python' }
    & $bootstrap -m venv (Join-Path $root '.venv')
    if ($LASTEXITCODE) { throw 'Install Python 3.12 x64 with tkinter, then retry.' }
}
& $python -c "import importlib.util as u, sys; sys.exit(not all(u.find_spec(n) for n in ('tkinter','numpy','PIL','onnxruntime','pywt')))"
if ($LASTEXITCODE) {
    & $python -m pip install -r (Join-Path $root 'requirements.txt')
    if ($LASTEXITCODE) { throw 'Could not install the CPU runtime.' }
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
