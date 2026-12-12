@echo off
title Scarica l'ultima build di Sottobosco
cd /d "%~dp0"
where gh >nul 2>nul
if errorlevel 1 (
  echo.
  echo  Serve GitHub CLI: https://cli.github.com  ^(poi esegui "gh auth login"^)
  echo.
  pause
  exit /b 1
)
if not exist dist mkdir dist
echo Scarico l'IPA dall'ultima release di GitHub...
gh release download --pattern "*.ipa" --dir dist --clobber
if errorlevel 1 (
  echo.
  echo  Download non riuscito: la build su GitHub Actions e' finita?
  echo.
  pause
  exit /b 1
)
echo.
echo  Fatto! L'IPA e' in "dist": installalo sull'iPhone con LiveContainer.
echo.
pause
