$msg = Get-Content -Raw -Encoding UTF8 (Join-Path $PSScriptRoot 'agy_msg.txt')
Set-Location -LiteralPath 'C:\Users\82362\.gemini'
agy --add-dir 'C:\Users\82362\.ssh' --add-dir 'E:\Antigravity_Projects' -i $msg
