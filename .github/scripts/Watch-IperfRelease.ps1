$ErrorActionPreference='Stop'

function Get-IperfReleaseIssue($release,[string]$baseline,[object[]]$issues=@()) {
    if($release.draft -or $release.prerelease){return $null}
    $tag=[string]$release.tag_name
    if($tag -notmatch '^v?(\d+\.\d+(?:\.\d+)?)$'){throw 'Unexpected upstream version tag'}
    $version=[version]$Matches[1]
    if($version -le [version]$baseline){return $null}
    $marker='<!-- iperf-upstream:'+ $tag +' -->'
    if(@($issues|Where-Object {$_.body -and $_.body.Contains($marker)}).Count){return $null}
    $url='https://github.com/esnet/iperf/releases/tag/'+$tag
    $body=@"
$marker
## Русский

Вышел iperf3 **$tag**: [описание релиза]($url).

- [ ] Проверить доступную Windows-сборку и изменения параметров.
- [ ] Проверить клиент, сервер, TCP, UDP, IPv6 и двунаправленный режим.
- [ ] Проверить сводки, сохранение результатов и профили.
- [ ] Обновить список проверенных версий в README.

## English

iperf3 **$tag** is available: [release notes]($url).

- [ ] Check the available Windows build and argument changes.
- [ ] Check client, server, TCP, UDP, IPv6 and bidirectional mode.
- [ ] Check summaries, result saving and profiles.
- [ ] Update the tested versions in README.
"@
    return @{title="iperf3 $tag — проверка совместимости / compatibility check";body=$body}
}

function Invoke-IperfReleaseWatch {
    if(!$env:GH_TOKEN -or $env:GITHUB_REPOSITORY -notmatch '^[\w.-]+/[\w.-]+$'){throw 'GitHub token or repository is missing'}
    $headers=@{Authorization=('Bearer '+$env:GH_TOKEN);Accept='application/vnd.github+json';'X-GitHub-Api-Version'='2022-11-28';'User-Agent'='iperf-tools-release-watch'}
    $baseline='3.22.2'
    $latest=Invoke-RestMethod -Uri 'https://api.github.com/repos/esnet/iperf/releases/latest' -Headers $headers
    $plan=Get-IperfReleaseIssue $latest $baseline
    if(!$plan){Write-Host "No stable release newer than $baseline.";return}
    $issues=[Collections.Generic.List[object]]::new()
    $api='https://api.github.com/repos/'+$env:GITHUB_REPOSITORY+'/issues'
    $page=1
    do{
        $batch=Invoke-RestMethod -Uri ($api+'?state=all&per_page=100&page='+$page) -Headers $headers
        foreach($issue in $batch){$issues.Add($issue)}
        $page++
    }while($batch.Count -eq 100)
    $plan=Get-IperfReleaseIssue $latest $baseline $issues.ToArray()
    if(!$plan){Write-Host 'This release already has a tracking issue.';return}
    $payload=[Text.Encoding]::UTF8.GetBytes(($plan|ConvertTo-Json))
    $issue=Invoke-RestMethod -Uri $api -Headers $headers -Method Post -ContentType 'application/json; charset=utf-8' -Body $payload
    Write-Host ('Created '+$issue.html_url)
}

if($MyInvocation.InvocationName -ne '.') { Invoke-IperfReleaseWatch }
