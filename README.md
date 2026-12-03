Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass

.\\scripts\\workstation\\Get-ITWorkstationHealth.ps1

dism.exe /online /enable-feature /featurename:Microsoft-Windows-Subsystem-Linux /all /norestart
dism.exe /online /enable-feature /featurename:VirtualMachinePlatform /all /norestart



docker info --format "Server Version: {{.ServerVersion}}"



docker ps
CREATE USER industrial_user WITH PASSWORD '1234';

ALTER USER industrial_user WITH PASSWORD '1234';


docker compose version



Get-Service \*docker\* |

&#x20;   Format-Table Name, Status, StartType -AutoSize



wsl --status



wsl -l -v

