Unicode true
!include MUI2.nsh
!include x64.nsh
Name "Stubespiel"
OutFile "${DEST}"
InstallDir "$LOCALAPPDATA\Programs\Stubespiel"
RequestExecutionLevel user
SetCompressor /SOLID lzma
SetCompressorDictSize 16
VIProductVersion "${VERSION}.0"
VIAddVersionKey "ProductName" "Stubespiel"
VIAddVersionKey "FileDescription" "Stubespiel Setup"
VIAddVersionKey "LegalCopyright" "© Ralf Boltshauser"
VIAddVersionKey "FileVersion" "${VERSION}"
!define MUI_ICON "${ICON}"
!define MUI_UNICON "${ICON}"
!define MUI_ABORTWARNING
!insertmacro MUI_PAGE_WELCOME
!insertmacro MUI_PAGE_INSTFILES
!define MUI_FINISHPAGE_RUN "$INSTDIR\Stubespiel.exe"
!insertmacro MUI_PAGE_FINISH
!insertmacro MUI_UNPAGE_CONFIRM
!insertmacro MUI_UNPAGE_INSTFILES
!insertmacro MUI_LANGUAGE "English"
!insertmacro MUI_LANGUAGE "German"
!insertmacro MUI_LANGUAGE "French"
!insertmacro MUI_LANGUAGE "Italian"
!insertmacro MUI_LANGUAGE "Spanish"

Function .onInit
  ${IfNot} ${RunningX64}
    MessageBox MB_ICONSTOP "Stubespiel requires 64-bit Windows." /SD IDOK
    Abort
  ${EndIf}
FunctionEnd

!define UNINSTALL "Software\Microsoft\Windows\CurrentVersion\Uninstall\Stubespiel"
Section "Stubespiel"
  SetShellVarContext current
  SetOutPath "$INSTDIR"
  File /r "${SOURCE}/*"
  WriteUninstaller "$INSTDIR\Uninstall.exe"
  CreateShortcut "$SMPROGRAMS\Stubespiel.lnk" "$INSTDIR\Stubespiel.exe"
  WriteRegStr HKCU "${UNINSTALL}" "DisplayName" "Stubespiel"
  WriteRegStr HKCU "${UNINSTALL}" "DisplayVersion" "${VERSION}"
  WriteRegStr HKCU "${UNINSTALL}" "DisplayIcon" "$INSTDIR\Stubespiel.exe"
  WriteRegStr HKCU "${UNINSTALL}" "Publisher" "Ralf Boltshauser"
  WriteRegStr HKCU "${UNINSTALL}" "UninstallString" '"$INSTDIR\Uninstall.exe"'
  WriteRegDWORD HKCU "${UNINSTALL}" "NoModify" 1
  WriteRegDWORD HKCU "${UNINSTALL}" "NoRepair" 1
SectionEnd

Section "Uninstall"
  SetShellVarContext current
  Delete "$SMPROGRAMS\Stubespiel.lnk"
  Delete "$INSTDIR\Stubespiel.exe"
  Delete "$INSTDIR\Stubespiel.pck"
  Delete "$INSTDIR\libwebrtc_native.windows.template_release.x86_64.dll"
  Delete "$INSTDIR\Uninstall.exe"
  RMDir /r "$INSTDIR\Licenses"
  RMDir "$INSTDIR"
  DeleteRegKey HKCU "${UNINSTALL}"
SectionEnd
