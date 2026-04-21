@echo off
echo [*] Pushing AlphaTox to GitHub...
cd /d "c:\Users\gauravvm\Downloads\KG_F"
git add .
git commit -m "Final Commit: AlphaTox Platform Production Ready"
git push -u origin main
echo [*] Push Complete! You can now check your GitHub repository.
pause
