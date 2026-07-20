$ErrorActionPreference = "Stop"

if (-not (Test-Path ".env")) {
  Copy-Item ".env.example" ".env"
  Write-Host ""
  Write-Host "Created .env. Paste the Review Player and Review Backer PASSWORDS into it, then run this script again."
  exit 1
}

npm install
npx playwright install chromium
npm test

Write-Host ""
Write-Host "Done. Upload review-output, playwright-report and test-results for analysis."
