@echo off
rem Build Cetus.exe with PyInstaller (Windows, Python 3.10+). Output: dist\Cetus\
cd /d "%~dp0"
python -m pip install -r requirements.txt pyinstaller || goto :err
python -m PyInstaller --noconfirm --windowed --name Cetus --icon src\icon.ico --paths src --hidden-import hud_app --hidden-import wavecomplexity --exclude-module matplotlib --exclude-module scipy --exclude-module pandas src\launcher.py || goto :err
copy /y label_map.json dist\Cetus\ >nul
echo Done: dist\Cetus\Cetus.exe
exit /b 0
:err
echo Build failed.
pause
exit /b 1
