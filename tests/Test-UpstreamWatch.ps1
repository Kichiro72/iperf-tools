$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot '../.github/scripts/Watch-IperfRelease.ps1')
function Assert($condition,$message){if(!$condition){throw $message}}
$release=[pscustomobject]@{tag_name='3.22.2';draft=$false;prerelease=$false}
Assert ($null -eq (Get-IperfReleaseIssue $release '3.22.2')) 'Current version reported as new'
$release.tag_name='3.21'
Assert ($null -eq (Get-IperfReleaseIssue $release '3.22.2')) 'Older version reported as new'
$release.tag_name='3.22.3'
$plan=Get-IperfReleaseIssue $release '3.22.2'
Assert ($plan.title.Contains('3.22.3') -and $plan.body.Contains('## English') -and $plan.body.Contains('https://github.com/esnet/iperf/releases/tag/3.22.3')) 'Incomplete tracking issue'
$closed=[pscustomobject]@{state='closed';body=$plan.body}
Assert ($null -eq (Get-IperfReleaseIssue $release '3.22.2' @($closed))) 'Closed issue duplicated'
$release.prerelease=$true
Assert ($null -eq (Get-IperfReleaseIssue $release '3.22.2')) 'Prerelease tracked'
$release.prerelease=$false;$release.draft=$true
Assert ($null -eq (Get-IperfReleaseIssue $release '3.22.2')) 'Draft tracked'
$release.draft=$false;$release.tag_name='untrusted-tag'
$rejected=$false;try{$null=Get-IperfReleaseIssue $release '3.22.2'}catch{$rejected=$true}
Assert $rejected 'Unexpected tag accepted'
Write-Host 'Upstream release watcher checks passed.'
