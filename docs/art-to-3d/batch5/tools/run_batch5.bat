@echo off
rem TRELLIS batch 4. Resumable: re-run this any time; finished items are skipped.
cd /d "%~dp0"
for /L %%i in (1,1,3) do (
  echo ===== pass %%i %date% %time% =====>> out\batch5\batch.log
  "%~dp0app\code\venv\Scripts\python.exe" -I "%~dp0batch5.py" >> out\batch5\batch.log 2>&1
)
"%~dp0app\code\venv\Scripts\python.exe" -I "%~dp0batch5.py" --report >> out\batch5\batch.log 2>&1
