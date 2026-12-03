@echo off
REM ============================================================
REM CORRECTIF-CLE v2 - PC reception (Windows 7)
REM Reecrit la cle publique flotte aux DEUX emplacements que
REM sshd peut lire, puis resserre les ACL sur les deux fichiers.
REM v2 : ACL profil verifiees sans masquage, journalisation
REM DEBUG3 du serveur (fichier C:\ProgramData\ssh\logs\sshd.log)
REM et ecran de verdict diagnostique (compte, groupe, tailles et
REM premiers octets des fichiers de cles, config effective).
REM Aucune desinstallation. Aucun telechargement.
REM ============================================================
net session >nul 2>&1
if %errorlevel% equ 0 goto admin_ok
echo STOP : cette fenetre n est PAS administrateur.
echo Utilisez la fenetre NOIRE Administrateur, puis relancez ce fichier.
pause
exit /b
:admin_ok
set LOG=C:\OpenSSH\correctif-cle.log
set CLE=ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIDw+qTAk1DrHVCK1O3cmvB12cemohJ2aSorGF+UNYf2Z hatch
if not exist C:\OpenSSH mkdir C:\OpenSSH
echo --- Etape 1 : compte reel de cette fenetre ---
for /f "delims=" %%u in ('whoami') do set MOI=%%u
set ADM=NON
whoami /groups | findstr /C:"S-1-5-32-544" >nul
if %errorlevel% equ 0 set ADM=OUI
echo Compte whoami : %MOI%
echo Nom de session USERNAME : %USERNAME%
echo Profil USERPROFILE : %USERPROFILE%
echo Compte membre du groupe Administrateurs (SID S-1-5-32-544) : %ADM%
> "%LOG%" echo Correctif cle v2 lance le %DATE% a %TIME%
>> "%LOG%" echo whoami=%MOI%
>> "%LOG%" echo USERNAME=%USERNAME%
>> "%LOG%" echo USERPROFILE=%USERPROFILE%
>> "%LOG%" echo Membre Administrateurs (SID) : %ADM%
echo --- Etape 2 : cle dans le fichier administrateurs ---
if not exist C:\ProgramData\ssh mkdir C:\ProgramData\ssh
> C:\ProgramData\ssh\administrators_authorized_keys echo %CLE%
findstr /C:"UNYf2Z" C:\ProgramData\ssh\administrators_authorized_keys >nul
if %errorlevel% equ 0 goto adm_ok
echo ECHEC etape 2 : cle non relue dans administrators_authorized_keys
>> "%LOG%" echo ECHEC etape 2
pause
exit /b
:adm_ok
>> "%LOG%" echo Etape 2 OK : administrators_authorized_keys
echo Cle ecrite : C:\ProgramData\ssh\administrators_authorized_keys
echo --- Etape 3 : cle dans le profil du compte ---
if not exist "%USERPROFILE%\.ssh" mkdir "%USERPROFILE%\.ssh"
> "%USERPROFILE%\.ssh\authorized_keys" echo %CLE%
findstr /C:"UNYf2Z" "%USERPROFILE%\.ssh\authorized_keys" >nul
if %errorlevel% equ 0 goto prof_ok
echo ECHEC etape 3 : cle non relue dans le profil du compte
>> "%LOG%" echo ECHEC etape 3
pause
exit /b
:prof_ok
>> "%LOG%" echo Etape 3 OK : profil .ssh\authorized_keys
echo Cle ecrite : %USERPROFILE%\.ssh\authorized_keys
echo --- Etape 4 : ACL du fichier administrateurs ---
icacls C:\ProgramData\ssh\administrators_authorized_keys /inheritance:r /grant *S-1-5-18:F /grant *S-1-5-32-544:F
if %errorlevel% equ 0 goto acla_ok
echo ECHEC etape 4 : icacls sur administrators_authorized_keys
>> "%LOG%" echo ECHEC etape 4
pause
exit /b
:acla_ok
>> "%LOG%" echo Etape 4 OK : ACL administrateurs
echo ACL : SYSTEM + Administrateurs uniquement
echo --- Etape 5 : ACL du dossier et du fichier du profil ---
icacls "%USERPROFILE%\.ssh" /inheritance:r /grant *S-1-5-18:F /grant "%USERNAME%":F
if %errorlevel% equ 0 goto aclb1_ok
echo ECHEC etape 5 : icacls sur le dossier .ssh du profil
>> "%LOG%" echo ECHEC etape 5 dossier
pause
exit /b
:aclb1_ok
icacls "%USERPROFILE%\.ssh\authorized_keys" /inheritance:r /grant *S-1-5-18:F /grant "%USERNAME%":F
if %errorlevel% equ 0 goto aclb_ok
echo ECHEC etape 5 : icacls sur le fichier authorized_keys du profil
>> "%LOG%" echo ECHEC etape 5 fichier
pause
exit /b
:aclb_ok
>> "%LOG%" echo Etape 5 OK : ACL profil
echo ACL : SYSTEM + %USERNAME% uniquement
echo --- Etape 6 : journalisation diagnostic dans sshd_config ---
if not exist C:\ProgramData\ssh\logs mkdir C:\ProgramData\ssh\logs
findstr /C:"SyslogFacility" C:\ProgramData\ssh\sshd_config >nul
if %errorlevel% equ 0 goto syslog_deja
echo SyslogFacility LOCAL0>> C:\ProgramData\ssh\sshd_config
>> "%LOG%" echo Etape 6 : SyslogFacility LOCAL0 ajoute
:syslog_deja
findstr /C:"LogLevel" C:\ProgramData\ssh\sshd_config >nul
if %errorlevel% equ 0 goto loglevel_deja
echo LogLevel DEBUG3>> C:\ProgramData\ssh\sshd_config
>> "%LOG%" echo Etape 6 : LogLevel DEBUG3 ajoute
:loglevel_deja
>> "%LOG%" echo Etape 6 OK : journalisation diagnostic active
echo Journal serveur : C:\ProgramData\ssh\logs\sshd.log (au prochain demarrage)
echo --- Etape 7 : redemarrage du service sshd ---
net stop sshd >nul 2>&1
timeout /t 3 /nobreak >nul
net start sshd
timeout /t 5 /nobreak >nul
set SVC=ABSENT
sc query sshd | findstr /C:"RUNNING" >nul
if %errorlevel% equ 0 set SVC=Running
echo Service sshd : %SVC%
>> "%LOG%" echo Service sshd apres redemarrage : %SVC%
if "%SVC%"=="Running" goto verdict_ok
echo ECHEC etape 7 : sshd ne tourne pas apres redemarrage
>> "%LOG%" echo ECHEC etape 7
echo --- Cause probable, journal des evenements, source sshd ---
powershell -Command "try { Get-EventLog -LogName Application -Source sshd -Newest 3 | ForEach-Object { $_.Message } } catch { 'Aucun evenement sshd lisible.' }"
pause
exit /b
:verdict_ok
for %%f in ("C:\ProgramData\ssh\administrators_authorized_keys") do set T1=%%~zf
for %%f in ("%USERPROFILE%\.ssh\authorized_keys") do set T2=%%~zf
>> "%LOG%" echo Taille administrators_authorized_keys : %T1% octets
>> "%LOG%" echo Taille profil authorized_keys : %T2% octets
echo.
echo ================ RAPPORT CORRECTIF CLE v2 ================
echo Compte whoami : %MOI%
echo USERNAME : %USERNAME% - Profil : %USERPROFILE%
echo Membre Administrateurs (SID S-1-5-32-544) : %ADM%
echo Cle ecrite aux deux emplacements, ACL resserrees.
echo Fichier admin : %T1% octets (88 = ASCII sain, 176 = UTF-16 malade)
if exist C:\ProgramData\ssh\administrators_authorized_keys (powershell -Command "$b=[IO.File]::ReadAllBytes('C:\ProgramData\ssh\administrators_authorized_keys'); $n=[Math]::Min(16,$b.Length); ($b[0..($n-1)] | ForEach-Object {$_.ToString('X2')}) -join ' '") else echo Fichier admin ABSENT
echo Fichier profil : %T2% octets (88 = ASCII sain, 176 = UTF-16 malade)
if exist "%USERPROFILE%\.ssh\authorized_keys" (powershell -Command "$b=[IO.File]::ReadAllBytes($env:USERPROFILE+'\.ssh\authorized_keys'); $n=[Math]::Min(16,$b.Length); ($b[0..($n-1)] | ForEach-Object {$_.ToString('X2')}) -join ' '") else echo Fichier profil ABSENT
echo Premiers octets : 73 73 68 = ssh (bon) ; FF FE = UTF-16 (mauvais)
echo --- sshd_config effectif : lignes Match et AuthorizedKeysFile ---
findstr /C:"Match" /C:"AuthorizedKeysFile" C:\ProgramData\ssh\sshd_config
echo Journal diagnostic : C:\ProgramData\ssh\logs\sshd.log
echo Service sshd : %SVC%
echo VERDICT : CLE CORRIGEE
echo ==========================================================
>> "%LOG%" echo VERDICT : CLE CORRIGEE
pause
