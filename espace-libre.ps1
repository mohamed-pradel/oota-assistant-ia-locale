$freeSpaceGB = (Get-Volume C:).FreeSpace/1GB
Write-Output "Espace libre restant sur C: : $freeSpaceGB Go"
