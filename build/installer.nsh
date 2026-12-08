; Custom NSIS logic for MailApp: independent "update service".
;
; The service is hosted by WinSW but RUNS powershell.exe (System32) with
; update-service.ps1, and all service files live in C:\ProgramData\MailApp\
; service — OUTSIDE the app folder. So an app update never locks the service:
; it keeps running and orchestrates the install without restarting itself.
;
; - Interactive (manual exe) install: (re)install/refresh the whole service.
; - Silent install (server/service-driven app update, run with /S): do NOT
;   stop/reinstall the service, but DO refresh only update-service.ps1 — the
;   running service notices the file-hash change and self-restarts (~10 min),
;   so script fixes ride along with app updates without a manual restart.

!define SVC_DIR "C:\ProgramData\MailApp\service"

!macro installService
  ; Drop any previous registration (old in-app-dir service or current) + legacy task.
  nsExec::Exec 'sc stop MailAppUpdater'
  nsExec::Exec 'sc delete MailAppUpdater'
  nsExec::Exec 'schtasks /delete /tn "MailAppUpdater" /f'
  ; Copy service files to the stable ProgramData location.
  CreateDirectory "${SVC_DIR}"
  CopyFiles /SILENT "$INSTDIR\resources\service\MailAppService.exe" "${SVC_DIR}\MailAppService.exe"
  CopyFiles /SILENT "$INSTDIR\resources\service\MailAppService.xml" "${SVC_DIR}\MailAppService.xml"
  CopyFiles /SILENT "$INSTDIR\resources\service\update-service.ps1" "${SVC_DIR}\update-service.ps1"
  ; Record the app exe path so the service can read the version / relaunch it.
  FileOpen $9 "${SVC_DIR}\app.txt" w
  FileWrite $9 "$INSTDIR\MailApp.exe"
  FileClose $9
  ; Register + start.
  nsExec::Exec '"${SVC_DIR}\MailAppService.exe" install'
  nsExec::Exec '"${SVC_DIR}\MailAppService.exe" start'
!macroend

!macro customInstall
  ; Ensure the shared data dir is writable by standard users (incl. domain
  ; accounts) — settings.json (incl. the server connection token) lives here and
  ; is written by the app running as a normal user. SIDs are locale-independent:
  ;   *S-1-5-32-545 = BUILTIN\Users, *S-1-5-11 = NT AUTHORITY\Authenticated Users
  ; Authenticated Users covers every signed-in account regardless of group
  ; nesting, so domain users are covered too. M = Modify, (OI)(CI) inherit.
  CreateDirectory "C:\ProgramData\MailApp"
  nsExec::Exec 'icacls "C:\ProgramData\MailApp" /grant "*S-1-5-32-545:(OI)(CI)M" /grant "*S-1-5-11:(OI)(CI)M" /T'

  ; Register MailApp as a mailto handler (selectable in Windows default apps).
  WriteRegStr HKLM "Software\Classes\MailApp.mailto" "" "MailApp mailto"
  WriteRegStr HKLM "Software\Classes\MailApp.mailto" "URL Protocol" ""
  WriteRegStr HKLM "Software\Classes\MailApp.mailto\DefaultIcon" "" "$INSTDIR\MailApp.exe,0"
  WriteRegStr HKLM "Software\Classes\MailApp.mailto\shell\open\command" "" '"$INSTDIR\MailApp.exe" "%1"'
  WriteRegStr HKLM "Software\Clients\Mail\MailApp" "" "MailApp"
  WriteRegStr HKLM "Software\Clients\Mail\MailApp\Capabilities" "ApplicationName" "MailApp"
  WriteRegStr HKLM "Software\Clients\Mail\MailApp\Capabilities" "ApplicationDescription" "Mail.ru desktop client"
  WriteRegStr HKLM "Software\Clients\Mail\MailApp\Capabilities\URLAssociations" "mailto" "MailApp.mailto"
  WriteRegStr HKLM "Software\RegisteredApplications" "MailApp" "Software\Clients\Mail\MailApp\Capabilities"

  nsExec::Exec 'schtasks /delete /tn "MailAppUpdater" /f'   ; remove legacy scheduled task
  IfSilent mailapp_ci_silent
    ; ── Interactive (manual) install: (re)install the whole service ──
    nsExec::Exec 'sc query MailAppUpdater'
    Pop $0
    StrCmp $0 "0" mailapp_ci_do 0
    MessageBox MB_YESNO|MB_ICONQUESTION "Установить службу обновления MailApp?$\n$\nОна позволяет обновлять приложение без запроса прав администратора." IDNO mailapp_ci_end
    mailapp_ci_do:
      !insertmacro installService
    Goto mailapp_ci_end
  mailapp_ci_silent:
    ; ── Silent (server update): refresh ONLY the script, no stop/restart ──
    ; The running service detects the new file by hash and self-restarts.
    nsExec::Exec 'sc query MailAppUpdater'
    Pop $0
    StrCmp $0 "0" 0 mailapp_ci_end                 ; service not installed → skip
    IfFileExists "${SVC_DIR}\update-service.ps1" 0 mailapp_ci_end
    CopyFiles /SILENT "$INSTDIR\resources\service\update-service.ps1" "${SVC_DIR}\update-service.ps1"
  mailapp_ci_end:
!macroend

!macro customUnInstall
  ; During an update electron-builder runs the OLD uninstaller silently first.
  ; We must NOT remove the service then (it is what runs the installer!). Only
  ; tear it down on a real, interactive uninstall.
  IfSilent mailapp_cu_end
    nsExec::Exec 'sc stop MailAppUpdater'
    nsExec::Exec '"${SVC_DIR}\MailAppService.exe" uninstall'
    nsExec::Exec 'sc delete MailAppUpdater'
    nsExec::Exec 'schtasks /delete /tn "MailAppApply" /f'
    nsExec::Exec 'schtasks /delete /tn "MailAppLaunch" /f'
    RMDir /r "${SVC_DIR}"
    DeleteRegKey HKLM "Software\Classes\MailApp.mailto"
    DeleteRegKey HKLM "Software\Clients\Mail\MailApp"
    DeleteRegValue HKLM "Software\RegisteredApplications" "MailApp"
  mailapp_cu_end:
!macroend
