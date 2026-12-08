@echo off
rem Batch 4: TRELLIS (3 resumable passes + report), then cel/rig/poses post-processing.
cd /d "%~dp0"
call "%~dp0run_batch4.bat"
"C:\Program Files\Git\bin\bash.exe" "%~dp0post4.sh" >> out\batch4\post.log 2>&1
