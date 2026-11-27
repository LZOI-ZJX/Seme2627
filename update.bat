@echo off
setlocal EnableExtensions
cd /d "%~dp0"
chcp 65001 >nul
title Update notes

where git >nul 2>&1
if errorlevel 1 (
  echo Git was not found. Install Git for Windows first.
  pause
  exit /b 1
)

echo.
echo Folder: %CD%
echo Remote: https://github.com/LZOI-ZJX/Seme2627
echo.
echo This uploads notes only: .qmd files, plus HTML and PDF pages
echo that .gitignore already allows.
echo Slides, build files, LaTeX logs, secrets, and rendered HTML stay local.
echo.

git add -A -- ":(glob)**/*.qmd" ":(glob)**/*.pdf" ":(glob)**/*.html" ":(glob).github/**" index.qmd _quarto.yml .gitignore update.bat
if errorlevel 1 goto :fail

echo ===== Notes to upload =====
git diff --cached --stat -- ":(glob)**/*.qmd" ":(glob)**/*.pdf" ":(glob)**/*.html" ":(glob).github/**" index.qmd _quarto.yml .gitignore update.bat
echo.

git diff --cached --quiet -- ":(glob)**/*.qmd" ":(glob)**/*.pdf" ":(glob)**/*.html" ":(glob).github/**" index.qmd _quarto.yml .gitignore update.bat
if not errorlevel 1 (
  echo No note changes to upload.
  goto :done
)

git diff --cached --name-only -- ":(glob)**/*.qmd" ":(glob)**/*.pdf" ":(glob)**/*.html" ":(glob).github/**" index.qmd _quarto.yml .gitignore update.bat > "%TEMP%\seme2627-staged.txt"
findstr /i /r "\.env$ \.key$ \.pem$ \\privatekey$ cookie" "%TEMP%\seme2627-staged.txt" >nul
if not errorlevel 1 (
  echo The note list includes a secret file. Stopped. Nothing was committed.
  goto :done
)

set "PUSH="
set /p PUSH=Commit and push these notes? Type y: 
if /i not "%PUSH%"=="y" if /i not "%PUSH%"=="yes" goto :cancel

set "MSG="
set /p MSG=Commit message, or press Enter for "Update notes.": 
if not defined MSG set "MSG=Update notes."

set "COMMIT_MSG=%MSG%"
powershell -NoProfile -Command "$p = Join-Path (Get-Location) '.git\COMMIT_MSG_BAT.txt'; $enc = New-Object System.Text.UTF8Encoding $false; [System.IO.File]::WriteAllText($p, $env:COMMIT_MSG + [Environment]::NewLine, $enc)"
if errorlevel 1 goto :fail

git commit -F .git\COMMIT_MSG_BAT.txt -- ":(glob)**/*.qmd" ":(glob)**/*.pdf" ":(glob)**/*.html" ":(glob).github/**" index.qmd _quarto.yml .gitignore update.bat
if errorlevel 1 goto :fail

echo.
echo ===== Sync and push =====
set "GITX="
powershell -NoProfile -Command "$p = git config --get https.proxy; if (-not $p) { exit 0 }; if ($p -notmatch '://([^/:]+):(\d+)') { exit 0 }; $c = New-Object System.Net.Sockets.TcpClient; try { $w = $c.BeginConnect($Matches[1], [int]$Matches[2], $null, $null); if (-not $w.AsyncWaitHandle.WaitOne(800)) { exit 2 }; $c.EndConnect($w); exit 0 } catch { exit 2 }"
if errorlevel 2 (
  echo Local Git proxy is closed. Connecting to GitHub directly.
  set "GITX=-c http.proxy= -c https.proxy="
)

git %GITX% pull --rebase --autostash origin main
if errorlevel 1 (
  echo Pull failed. The note commit is still local. Run this again when GitHub is reachable.
  goto :done
)

git %GITX% push origin main
if errorlevel 1 (
  echo Push failed. The note commit is still local. Run this again when GitHub is reachable.
  goto :done
)

echo.
echo Pushed to main. GitHub Actions will render the site:
echo https://lzoi-zjx.github.io/Seme2627/
goto :done

:cancel
echo.
echo Cancelled. Nothing was committed.
goto :done

:fail
echo.
echo Failed before the commit. Nothing new was uploaded.
goto :done

:done
echo.
pause
exit /b 0
