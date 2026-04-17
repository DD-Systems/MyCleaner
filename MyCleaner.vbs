Set shellApp = CreateObject("Shell.Application")
scriptPath = Replace(WScript.ScriptFullName, "MyCleaner.vbs", "cleaner.ps1")

shellApp.ShellExecute "powershell.exe", _
    "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File """ & scriptPath & """", _
    "", _
    "runas", _
    0
