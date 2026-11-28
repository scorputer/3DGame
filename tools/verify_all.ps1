$ErrorActionPreference = "Stop"
python (Join-Path $PSScriptRoot "verify_qa.py")
exit $LASTEXITCODE
