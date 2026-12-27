param([string]$ScriptPath=(Join-Path $PSScriptRoot '../iperf-tools-v4.9.0.bat'))
$ErrorActionPreference='Stop'
$ScriptPath=(Resolve-Path $ScriptPath).Path
$body=([IO.File]::ReadAllText($ScriptPath)-split '(?m)^#!powershell\r?$',2)[1]
$errors=$null;$ast=[Management.Automation.Language.Parser]::ParseInput($body,[ref]$null,[ref]$errors)
if($errors.Count){throw ($errors -join "`n")}
foreach($node in $ast.EndBlock.Statements){if($node -is [Management.Automation.Language.FunctionDefinitionAst]){. ([scriptblock]::Create($node.Extent.Text))}}
$base=Join-Path $PSScriptRoot ('results/history-'+[guid]::NewGuid().ToString('N'))
$results=[Collections.Generic.List[object]]::new()
function Assert($ok,$message){if(!$ok){throw $message}}
function Reject([scriptblock]$action){$failed=$false;try{&$action}catch{$failed=$true};Assert $failed 'Invalid operation succeeded'}
function Check($name,[scriptblock]$action){
    $script:root=Join-Path $base ([guid]::NewGuid().ToString('N'));$script:settings=Join-Path $root client.json;$script:HistoryWriteWarning=$false
    Set-HistoryEnabled $true
    try{&$action;$results.Add([pscustomobject]@{Test=$name;Result='PASS';Detail=''})}catch{$results.Add([pscustomobject]@{Test=$name;Result='FAIL';Detail=$_.Exception.Message})}
}
$client=@{server='127.0.0.1';port=5201;options='-t 1'}
$server=@{port=5201;options='-1'}
$tcp='[5] 0.00-1.00 sec 1 MBytes 8 Mbits/sec receiver'
Set-UiLanguage ru
Check 'Missing history stays absent until a measurement exists' {
    Assert ((Read-TestHistory).items.Count -eq 0) 'Initial history not empty'
    $null=Add-TestHistory 'Server listening on 5201' server $server $false 0 $false
    $null=Add-TestHistory 'connection refused' client $client $false 1 $false
    Assert (!(Test-Path $root)) 'Empty or failed test created history'
}
Check 'Completed measurement stores both languages and preserves active UI state' {
    $script:UiLanguage='ru';$original=[Text.StringBuilder]::new();$script:UiCapture=$original
    try{$id=Add-TestHistory $tcp client $client $false 0 $false}finally{$script:UiCapture=$null}
    $entry=(Read-TestHistory).items[0]
    Assert ($id -eq $entry.id -and $entry.summary.ru -match '8 Мбит/с' -and $entry.summary.en -match '8 Mbit/s') 'Missing localized metrics'
    Assert ($script:UiLanguage -eq 'ru' -and $original.Length -eq 0) 'Capture leaked or language changed'
}
Check 'Interrupted and truncated tests retain their status' {
    $null=Add-TestHistory $tcp client $client $true 130 $true
    $entry=(Read-TestHistory).items[0];Assert ($entry.interrupted -and $entry.truncated -and $entry.summary.en -match 'Interrupted') 'Interrupted status lost'
}
Check 'Idle server retains the latest completed connection without old data' {
    $text="Server listening on 5201`nAccepted connection from old`n[5] 0-1 sec 9 MBytes 72 Mbits/sec receiver`nServer listening on 5201`nAccepted connection from new`n$tcp`nServer listening on 5201"
    $null=Add-TestHistory $text server $server $false 0 $false
    $entry=(Read-TestHistory).items[0];Assert ($entry.summary.en -match '8 Mbit/s' -and $entry.output -notmatch '72 Mbits') 'Old connection mixed into history'
}
Check 'JSON and bidirectional measurements use existing summary parser' {
    $text='{"start":{"test_start":{"bidir":true}},"end":{"sum_received":{"bits_per_second":8000000,"bytes":1000000,"seconds":1},"sum_received_bidir_reverse":{"bits_per_second":16000000,"bytes":2000000,"seconds":1}}}'
    $null=Add-TestHistory $text client $client $false 0 $false
    $summary=(Read-TestHistory).items[0].summary.en;Assert ($summary -match '8 Mbit/s' -and $summary -match '16 Mbit/s') 'Direction metrics missing'
}
Check 'Output retention and count are bounded' {
    $oldCount=(Get-ToolLimits).HistoryCount;$oldOutput=(Get-ToolLimits).HistoryOutputCharacters
    $script:ToolLimits.HistoryCount=2;$script:ToolLimits.HistoryOutputCharacters=128
    try{
        for($i=0;$i -lt 3;$i++){$null=Add-TestHistory (($tcp+"`n")*10) client $client $false 0 $false}
        $items=(Read-TestHistory).items;Assert ($items.Count -eq 2 -and $items[0].output.Length -eq 128 -and $items[0].outputClipped) 'Retention limits ignored'
    }finally{$script:ToolLimits.HistoryCount=$oldCount;$script:ToolLimits.HistoryOutputCharacters=$oldOutput}
}
Check 'Saved log attachment and missing log do not alter original files' {
    $id=Add-TestHistory $tcp client $client $false 0 $false
    $path=Join-Path $root 'Русский журнал.txt';[IO.File]::WriteAllText($path,'original output')
    Set-HistoryLog @($id) $path
    Assert ((Read-TestHistory).items[0].log -eq $path -and [IO.File]::ReadAllText($path) -eq 'original output') 'Log attachment failed'
}
Check 'Corrupt history is preserved and does not prevent test completion' {
    [void][IO.Directory]::CreateDirectory($root);$file=Join-Path $root history.json;[IO.File]::WriteAllText($file,'{broken')
    $script:UiCapture=[Text.StringBuilder]::new()
    try{$id=Add-TestHistory $tcp client $client $false 0 $false}finally{$script:UiCapture=$null}
    Assert (!$id -and [IO.File]::ReadAllText($file) -eq '{broken') 'Corrupt history overwritten'
    Reject {Read-TestHistory}
}
Check 'Concurrent history writes merge instead of overwriting' {
    $worker={param($file,$directory)
        $body=([IO.File]::ReadAllText($file)-split '(?m)^#!powershell\r?$',2)[1];$ast=[Management.Automation.Language.Parser]::ParseInput($body,[ref]$null,[ref]$null)
        foreach($node in $ast.EndBlock.Statements){if($node -is [Management.Automation.Language.FunctionDefinitionAst]){. ([scriptblock]::Create($node.Extent.Text))}}
        $root=$directory;Set-UiLanguage en
        Set-HistoryEnabled $true
        $id=Add-TestHistory '[5] 0-1 sec 1 MBytes 8 Mbits/sec receiver' client @{server='127.0.0.1';port=5201;options=''} $false 0 $false
        if(!$id){throw 'History write failed'}
    }
    $jobs=@((Start-Job $worker -ArgumentList $ScriptPath,$root),(Start-Job $worker -ArgumentList $ScriptPath,$root))
    try{$jobs|Wait-Job -Timeout 15|Out-Null;foreach($job in $jobs){Assert ($job.State -eq 'Completed') 'Worker incomplete';Receive-Job $job -ErrorAction Stop|Out-Null};Assert ((Read-TestHistory).items.Count -eq 2) 'Concurrent record lost'}finally{$jobs|Remove-Job -Force}
}
Check 'Damaged history entries leave healthy results readable without overwriting the source' {
    $null=Add-TestHistory $tcp client $client $false 0 $false;$file=Join-Path $root history.json
    $doc=[IO.File]::ReadAllText($file)|ConvertFrom-Json;$doc.items=@($doc.items)+@(@{id='broken'})
    [IO.File]::WriteAllText($file,($doc|ConvertTo-Json -Depth 7));$hash=(Get-FileHash $file).Hash
    $read=Read-TestHistory;Assert ($read.items.Count -eq 1 -and $read.DamagedCount -eq 1) 'Valid result blocked'
    $script:UiCapture=[Text.StringBuilder]::new()
    try{$id=Add-TestHistory $tcp client $client $false 0 $false}finally{$script:UiCapture=$null}
    Assert (!$id -and (Get-FileHash $file).Hash -eq $hash) 'Damaged history overwritten'
}
Check 'Session identifiers stay bounded and warnings recover after a successful write' {
    $ids=[Collections.Generic.List[string]]::new()
    for($i=0;$i -lt 250;$i++){Add-HistoryId $ids ([string]$i)}
    Assert ($ids.Count -eq 100 -and $ids[0] -eq '150' -and $ids[99] -eq '249') 'Identifier list grew beyond retention'
    [void][IO.Directory]::CreateDirectory($root);$file=Join-Path $root history.json;[IO.File]::WriteAllText($file,'{broken')
    $script:UiCapture=[Text.StringBuilder]::new()
    try{
        $null=Add-TestHistory $tcp client $client $false 0 $false;Assert $script:HistoryWriteWarning 'Initial error not reported'
        [IO.File]::WriteAllText($file,'{"version":1,"items":[]}')
        $id=Add-TestHistory $tcp client $client $false 0 $false;Assert ($id -and !$script:HistoryWriteWarning) 'Successful write did not rearm warning'
        [IO.File]::WriteAllText($file,'{broken');$null=Add-TestHistory $tcp client $client $false 0 $false
        Assert $script:HistoryWriteWarning 'Independent failure not reported'
    }finally{$script:UiCapture=$null}
}
Check 'Incremental JSON log handles escaped braces UTF8 and records larger than 64 KiB' {
    [void][IO.Directory]::CreateDirectory($root);$file=Join-Path $root 'unicode.log'
    $json=@{extra_data=('Ёж } { " \ '*15000);end=@{sum_received=@{bits_per_second=8000000;bytes=1000000;seconds=1}}}|ConvertTo-Json -Depth 5 -Compress
    [IO.File]::WriteAllText($file,$json,[Text.UTF8Encoding]::new($false));Assert ((Get-Item $file).Length -gt 65536) 'Fixture too small'
    $ids=[Collections.Generic.List[string]]::new();$state=New-HistoryLogState $file 0 server $server $true $ids
    try{while((Read-HistoryLog $state) -gt 0){};Finish-HistoryLog $state $false 0}finally{Close-HistoryLog $state}
    $doc=Read-TestHistory;Assert ($doc.items.Count -eq 1 -and $doc.items[0].summary.en -match '8 Mbit/s' -and $ids.Count -eq 1) 'Large escaped JSON lost'
    Assert ($state.Buffer.Length -le (Get-ToolLimits).HistoryInputCharacters) 'Unbounded JSON buffer'
}
Check 'Incremental text log keeps earlier tests even when the file exceeds the diagnostic tail' {
    [void][IO.Directory]::CreateDirectory($root);$file=Join-Path $root 'large.log';$text=[Text.StringBuilder]::new()
    for($i=1;$i -le 3;$i++){
        $null=$text.AppendLine("Accepted connection from client$i")
        $null=$text.AppendLine(('diagnostic '*8000))
        $null=$text.AppendLine($tcp);$null=$text.AppendLine('Server listening on 5201')
    }
    [IO.File]::WriteAllText($file,$text.ToString());$ids=[Collections.Generic.List[string]]::new();$state=New-HistoryLogState $file 0 server $server $false $ids
    try{while((Read-HistoryLog $state) -gt 0){};Finish-HistoryLog $state $true 130}finally{Close-HistoryLog $state}
    Assert ((Read-TestHistory).items.Count -eq 3 -and $ids.Count -eq 3) 'Earlier logged measurements lost'
}
Check 'Incremental reader skips pre-existing bytes and reads subsequent appends once' {
    [void][IO.Directory]::CreateDirectory($root);$file=Join-Path $root 'append.log'
    [IO.File]::WriteAllText($file,"Accepted connection from old`n$tcp`nServer listening on 5201`n")
    $offset=(Get-Item $file).Length;$ids=[Collections.Generic.List[string]]::new();$state=New-HistoryLogState $file $offset server $server $false $ids
    try{
        $null=Read-HistoryLog $state;Assert ($ids.Count -eq 0) 'Old file data imported'
        [IO.File]::AppendAllText($file,"Accepted connection from new`n$tcp`nServer listening on 5201`n")
        while((Read-HistoryLog $state) -gt 0){}
        $null=Read-HistoryLog $state;Finish-HistoryLog $state $false 0
        Assert ($ids.Count -eq 1 -and (Read-TestHistory).items.Count -eq 1) 'Appended test duplicated or missed'
    }finally{Close-HistoryLog $state}
}
Check 'History detail reuses saved parameters for repeat and profile saving' {
    $null=Add-TestHistory $tcp client $client $false 0 $false;$entry=(Read-TestHistory).items[0]
    function Show-Header {};function Write-UiPanel {};function Show-BackHint {}
    $script:UiCapture=[Text.StringBuilder]::new();$script:choiceCount=0;$script:saved=$false
    function Read-MenuChoice {$script:choiceCount++;if($script:choiceCount -eq 1){return '2'};if($script:choiceCount -eq 2){return '1'};throw 'Unexpected menu read'}
    function Save-ConfigurationProfile($role,$config,[switch]$Edit){Assert ($role -eq 'client' -and $config.port -eq 5201 -and $Edit) 'Wrong profile parameters';$script:saved=$true;return 'saved'}
    function Start-RoleSession($role,$config){Assert ($role -eq 'client' -and $config.options -eq '-t 1') 'Wrong repeated test'}
    try{Show-HistoryEntry $entry}finally{$script:UiCapture=$null}
    Assert $script:saved 'Profile save action not called'
}
Check 'JSON stream start interval and end produce exactly one measurement and summary' {
    [void][IO.Directory]::CreateDirectory($root);$file=Join-Path $root 'events.log'
    $start='{"event":"start","data":{"test_start":{"bidir":true}}}'
    $interval='{"event":"interval","data":{"sum":{"bits_per_second":123}}}'
    $end='{"event":"end","data":{"sum_received":{"bits_per_second":8000000,"bytes":1000000,"seconds":1},"sum_received_bidir_reverse":{"bits_per_second":16000000,"bytes":2000000,"seconds":1}}}'
    $text=$start+"`n"+$interval+"`n"+$end+"`n"
    [IO.File]::WriteAllText($file,$text);$ids=[Collections.Generic.List[string]]::new();$state=New-HistoryLogState $file 0 server $server $true $ids
    try{while((Read-HistoryLog $state) -gt 0){};Finish-HistoryLog $state $false 0}finally{Close-HistoryLog $state}
    $entry=(Read-TestHistory).items[0]
    Assert ($ids.Count -eq 1 -and $entry.summary.en -match '8 Mbit/s' -and $entry.summary.en -match '16 Mbit/s') 'Stream events missing or counted as separate tests'
    $view=Read-HistoryResult $entry;Assert ($view.Contains($start) -and $view.Contains($end)) 'Stream result range incomplete'
    $script:UiCapture=[Text.StringBuilder]::new()
    try{Show-TestSummary ([Text.StringBuilder]::new($text)) $false 0 $false client;Assert ($script:UiCapture.ToString().Contains('16 Мбит/с')) 'Live stream summary missing'}finally{$script:UiCapture=$null}
}
Check 'Shared result file opens the selected measurement and rejects later modifications' {
    [void][IO.Directory]::CreateDirectory($root);$file=Join-Path $root 'shared.log';$all=''
    foreach($name in @('FIRST','SECOND','THIRD')){$all+="Accepted connection from $name`r`n$tcp`r`nServer listening on 5201`r`n"}
    [IO.File]::WriteAllText($file,$all);$ids=[Collections.Generic.List[string]]::new();$state=New-HistoryLogState $file 0 server $server $false $ids
    try{while((Read-HistoryLog $state) -gt 0){};Finish-HistoryLog $state $false 0}finally{Close-HistoryLog $state}
    $items=(Read-TestHistory).items;Assert ($items.Count -eq 3) 'Shared log count'
    $view=Read-HistoryResult $items[0]
    Assert ($view.Contains('FIRST') -and !$view.Contains('SECOND') -and !$view.Contains('THIRD')) 'Unrelated measurement displayed'
    [IO.File]::WriteAllText($file,('FOREIGN RESULT'+('x'*$all.Length)))
    $view=Read-HistoryResult $items[0];Assert ($view.Contains('FIRST') -and !$view.Contains('FOREIGN')) 'Changed file displayed instead of retained test'
    $items[0].PSObject.Properties.Remove('logStart');$items[0].PSObject.Properties.Remove('logEnd');$items[0].PSObject.Properties.Remove('logHash')
    Assert (!(Read-HistoryResult $items[0]).Contains('FOREIGN')) 'Legacy entry read unrelated shared file'
}
Check 'Interrupted JSON stream retains its latest measured interval once' {
    [void][IO.Directory]::CreateDirectory($root);$file=Join-Path $root 'partial-events.log'
    [IO.File]::WriteAllText($file,"{`"event`":`"start`",`"data`":{`"test_start`":{}}}`n{`"event`":`"interval`",`"data`":{`"sum`":{`"bits_per_second`":8000000,`"bytes`":1000000,`"seconds`":1}}}`n")
    $ids=[Collections.Generic.List[string]]::new();$state=New-HistoryLogState $file 0 server $server $true $ids
    try{while((Read-HistoryLog $state) -gt 0){};Finish-HistoryLog $state $true 130}finally{Close-HistoryLog $state}
    $entry=(Read-TestHistory).items[0];Assert ($ids.Count -eq 1 -and $entry.interrupted -and $entry.summary.en -match '8 Mbit/s') 'Interrupted stream interval lost'
}
Check 'Persistent log lock reports a warning at finalization and can recover before finalization' {
    [void][IO.Directory]::CreateDirectory($root);$file=Join-Path $root 'locked.log';[IO.File]::WriteAllText($file,"Accepted connection from one`n$tcp`nServer listening on 5201`n")
    $lock=[IO.File]::Open($file,[IO.FileMode]::Open,[IO.FileAccess]::ReadWrite,[IO.FileShare]::None)
    $ids=[Collections.Generic.List[string]]::new();$state=New-HistoryLogState $file 0 server $server $false $ids
    $script:UiCapture=[Text.StringBuilder]::new()
    try{$null=Read-HistoryLog $state;Finish-HistoryLog $state $false 0;Assert $script:HistoryWriteWarning 'Final sharing conflict was silent'}finally{$lock.Dispose();$script:UiCapture=$null}
    try{while((Read-HistoryLog $state) -gt 0){};Finish-HistoryLog $state $false 0;Assert ($ids.Count -eq 1 -and !$script:HistoryWriteWarning) 'Sharing recovery failed'}finally{Close-HistoryLog $state}
}
Check 'Truncating a stream log clears the previous interval before an immediate stop' {
    [void][IO.Directory]::CreateDirectory($root);$file=Join-Path $root 'truncate.log'
    [IO.File]::WriteAllText($file,"{`"event`":`"start`",`"data`":{`"test_start`":{}}}`n{`"event`":`"interval`",`"data`":{`"sum`":{`"bits_per_second`":8000000,`"bytes`":1000000,`"seconds`":1}}}`n")
    $ids=[Collections.Generic.List[string]]::new();$state=New-HistoryLogState $file 0 server $server $true $ids
    try{
        while((Read-HistoryLog $state) -gt 0){}
        Assert ($state.StreamInterval -and $state.StreamIntervalEnd -gt 0) 'Initial interval not read'
        [IO.File]::WriteAllText($file,'');$null=Read-HistoryLog $state
        Finish-HistoryLog $state $true 130
        Assert (!$state.StreamInterval -and $state.StreamIntervalEnd -eq -1 -and $ids.Count -eq 0 -and !(Test-Path (Join-Path $root history.json))) 'Stale measurement recorded after truncation'
    }finally{Close-HistoryLog $state}
}
Check 'Client stream end waits for actual exit and retains a late error status' {
    [void][IO.Directory]::CreateDirectory($root);$file=Join-Path $root 'client-end.log'
    [IO.File]::WriteAllText($file,"{`"event`":`"start`",`"data`":{`"test_start`":{}}}`n{`"event`":`"end`",`"data`":{`"sum_received`":{`"bits_per_second`":8000000,`"bytes`":1000000,`"seconds`":1}}}`n{`"event`":`"error`",`"data`":`"late failure`"}`n")
    $ids=[Collections.Generic.List[string]]::new();$state=New-HistoryLogState $file 0 client $client $true $ids
    try{
        while((Read-HistoryLog $state) -gt 0){}
        Assert ($ids.Count -eq 0 -and $state.ClientStreamEnd) 'Client marked successful before exit'
        Finish-HistoryLog $state $false 7
        $entry=(Read-TestHistory).items[0]
        Assert ($ids.Count -eq 1 -and $entry.exitCode -eq 7 -and $entry.summary.en.Contains('Error, exit code 7')) 'Actual exit code lost'
    }finally{Close-HistoryLog $state}
}
Check 'Result ranges beyond 16 MiB fall back to the selected measurement excerpt' {
    [void][IO.Directory]::CreateDirectory($root);$file=Join-Path $root 'oversized-result.log';$limit=(Get-ToolLimits).HistoryRangeBytes
    $stream=[IO.File]::Open($file,[IO.FileMode]::Create,[IO.FileAccess]::Write,[IO.FileShare]::Read)
    try{$bytes=[Text.Encoding]::UTF8.GetBytes('FOREIGN DATA');$stream.Write($bytes,0,$bytes.Length);$stream.SetLength($limit+1)}finally{$stream.Dispose()}
    Assert (!(Get-HistoryRangeHash $file 0 ($limit+1))) 'Oversized range accepted'
    Assert ((Get-HistoryRangeHash $file 0 $limit).Length -eq 64) 'Allowed boundary rejected'
    $null=Add-TestHistory $tcp client $client $false 0 $false $file -LogStart 0 -LogEnd ($limit+1)
    $entry=(Read-TestHistory).items[0];$view=Read-HistoryResult $entry
    Assert ($null -eq $entry.logStart -and $view.Contains($tcp) -and !$view.Contains('FOREIGN DATA')) 'Oversized result read unrelated content'
}
Check 'Manually saved shared server output maps exact measurements without guessing duplicate matches' {
    [void][IO.Directory]::CreateDirectory($root);$file=Join-Path $root 'manual.log';$all='';$ids=@()
    foreach($name in @('FIRST','SECOND','THIRD')){
        $piece="Accepted connection from $name`r`n$tcp`r`n";$all+=$piece+"Server listening on 5201`r`n"
        $ids+=Add-TestHistory $piece server $server $false 0 $false
    }
    [IO.File]::WriteAllText($file,$all);Set-HistoryLog $ids $file
    $entries=(Read-TestHistory).items;$view=Read-HistoryResult $entries[0]
    Assert ($null -ne $entries[0].logStart -and $view.Contains('FIRST') -and !$view.Contains('SECOND')) 'Manual shared result mapped incorrectly'
    $first=$entries[0].output;[IO.File]::WriteAllText($file,($first+$first));Set-HistoryLog @($entries[0].id) $file
    $entry=(Read-TestHistory).items[0];Assert ($null -eq $entry.logStart) 'Ambiguous duplicate range guessed'
}
Check 'Server log and JSON chunks retain independent measurements' {
    $chunks=@(Get-HistoryChunks "Accepted connection from one`n$tcp`nServer listening on 5201`nAccepted connection from two`n$tcp" server)
    Assert ($chunks.Count -eq 2) 'Text measurements not separated'
    foreach($chunk in $chunks){$null=Add-TestHistory $chunk server $server $false 0 $false}
    Assert ((Read-TestHistory).items.Count -eq 2) 'Text log history lost a test'
    $json='{"end":{"sum_received":{"bits_per_second":8000000,"bytes":1000000,"seconds":1}}}'
    Assert (@(Get-HistoryChunks ($json+"`n"+$json) server).Count -eq 2) 'JSON roots not separated'
    $null=Add-TestHistory '{"event":"interval","data":{"bits_per_second":100}}' server $server $false 0 $false
    Assert ((Read-TestHistory).items.Count -eq 2) 'Streaming interval mistaken for completed test'
}
Check 'History list displays four items per page with working arrows' {
    for($i=0;$i -lt 5;$i++){$null=Add-TestHistory $tcp client $client $false 0 $false}
    $script:UiCapture=[Text.StringBuilder]::new();$script:pageReads=0
    function Show-Header {$script:MenuChoices=@()}
    function Read-MenuChoice {param([switch]$Paged);Assert $Paged 'Paging unavailable';$script:pageReads++;if($script:pageReads -eq 1){Assert ($script:MenuChoices -contains 4) 'First page missing entries';return 'next'};Assert ($script:MenuChoices -notcontains 2) 'Last page has stale entries';return $null}
    try{Show-TestHistory;Assert ($script:UiCapture.ToString().Contains('8 Мбит/с')) 'List speed missing'}finally{$script:UiCapture=$null}
}
Check 'History log viewer reports a missing journal without leaving the detail view' {
    $null=Add-TestHistory $tcp client $client $false 0 $false (Join-Path $root 'missing.txt');$entry=(Read-TestHistory).items[0]
    function Show-Header {};function Write-UiPanel {};function Show-BackHint {}
    $script:UiCapture=[Text.StringBuilder]::new();$script:missingReads=0
    function Read-MenuChoice {$script:missingReads++;if($script:missingReads -eq 1){return '3'};return $null}
    function Show-HistoryText($title,$text){Assert ($text.Contains((Get-Text 'HistoryLogMissing')) -and $text.Contains('[5]')) 'Fallback result missing';Write-UiText $text}
    try{Show-HistoryEntry $entry;Assert ($script:UiCapture.ToString().Contains((Get-Text 'HistoryLogMissing'))) 'Missing log not reported'}finally{$script:UiCapture=$null}
}
Check 'History is off by default for missing and older preferences' {
    Assert (!(Read-UiPreferences).historyEnabled) 'Fresh install enabled history'
    [void][IO.Directory]::CreateDirectory($root);[IO.File]::WriteAllText((Join-Path $root preferences.json),'{"language":"ru","theme":"dark"}')
    Assert (!(Read-UiPreferences).historyEnabled) 'Old preferences enabled history'
    Set-HistoryEnabled $false
    $null=Add-TestHistory $tcp client $client $false 0 $false
    Assert (!(Test-Path (Join-Path $root history.json))) 'Disabled history created file'
    $script:MainNotice=$null;Show-TestHistory
    Assert ($script:MainNotice -eq (Get-Text 'HistoryDisabled')) 'Missing enable-history hint'
}
Check 'History option persists without resetting language theme or window preferences' {
    Save-UiPreference language en;Save-UiPreference theme light;Save-UiPreference clientWindow $false;Save-UiPreference historyEnabled $true
    $saved=Read-UiPreferences
    Assert ($saved.historyEnabled -and $saved.language -eq 'en' -and $saved.theme -eq 'light' -and !$saved.clientWindow) 'Preference update lost existing selections'
    Set-HistoryEnabled $true;Assert ($env:IPERF_TOOL_HISTORY -eq '1') 'Enabled state not inherited'
    Set-HistoryEnabled $false;Assert ($env:IPERF_TOOL_HISTORY -eq '0') 'Disabled state not inherited'
    Save-UiPreference historyEnabled $false;Assert (!(Read-UiPreferences).historyEnabled) 'Disabled state not saved'
    Save-UiPreference language ru;Assert (!(Read-UiPreferences).historyEnabled) 'Language change enabled history'
}
Check 'Disabling history preserves existing measurements and blocks new writes' {
    $id=Add-TestHistory $tcp client $client $false 0 $false;$file=Join-Path $root history.json;$hash=(Get-FileHash $file).Hash
    Set-HistoryEnabled $false
    $null=Add-TestHistory $tcp client $client $false 0 $false
    Set-HistoryLog @($id) 'changed.txt'
    Assert ((Get-FileHash $file).Hash -eq $hash) 'Disabled history modified existing data'
}
Check 'Options toggle controls history and saves the selection' {
    function Show-Header {};function Write-UiPanel {};function Show-BackHint {};function Show-PreferencesRecovery {}
    $script:UiTheme='dark';$script:HistoryEnabled=$false;$script:optionReads=0
    function Read-MenuChoice {$script:optionReads++;if($script:optionReads -eq 1){return '6'};return $null}
    Show-UiOptions
    Assert ($script:HistoryEnabled -and (Read-UiPreferences).historyEnabled) 'Options toggle did not persist history flag'
}
Check 'Separate client and server windows inherit the active history selection' {
    function Set-UiTheme {};function Set-UiLanguage {}
    Save-UiPreference language en;Save-UiPreference historyEnabled $false
    $oldMode=$env:IPERF_MODE
    try{
        foreach($mode in @('--client','--server')){
            $env:IPERF_MODE=$mode;$script:InheritedHistory='1';$null=Initialize-Interface
            Assert $script:HistoryEnabled 'Child ignored active enabled selection'
            Save-UiPreference historyEnabled $true;$script:InheritedHistory='0';$null=Initialize-Interface
            Assert (!$script:HistoryEnabled) 'Child ignored active disabled selection'
            Save-UiPreference historyEnabled $false
        }
        $env:IPERF_MODE='';$script:InheritedHistory='1';$null=Initialize-Interface
        Assert (!$script:HistoryEnabled) 'Main window ignored saved preference'
    }finally{$env:IPERF_MODE=$oldMode;$script:InheritedHistory=$null}
}
Check 'Main footer fits profiles history and options on one row in both languages' {
    function Get-PanelWidth {return 72}
    foreach($language in @('ru','en')){
        $script:UiLanguage=$language;$script:MenuChoices=@();$script:UiCapture=[Text.StringBuilder]::new()
        try{Write-MenuFooter;$text=$script:UiCapture.ToString();Assert (($text.TrimEnd() -split '\r?\n').Count -eq 3 -and $script:MenuChoices -contains 9) 'Footer became taller or option key missing'}finally{$script:UiCapture=$null}
    }
    $script:UiLanguage='ru'
}
Check 'Saving a Russian profile from history writes the original test parameters' {
    $null=Add-TestHistory $tcp client $client $false 0 $false;$entry=(Read-TestHistory).items[0]
    function Show-Header {};function Write-UiPanel {};function Show-BackHint {}
    $script:historyChoice=0;$script:UiCapture=[Text.StringBuilder]::new()
    function Read-MenuChoice {$script:historyChoice++;switch($script:historyChoice){1{return '2'} 2{return '1'} default{return $null}}}
    function Read-ProfileName {return 'История Ёж'}
    try{Show-HistoryEntry $entry}finally{$script:UiCapture=$null}
    $profile=(Read-Profiles).items[0]
    Assert ($profile.name -eq 'История Ёж' -and $profile.config.port -eq 5201 -and $profile.config.options -eq '-t 1') 'Profile was not saved from history'
    Assert (!(Test-Path $settings)) 'Saving profile changed last test settings'
}
Check 'Repeating from history updates last client settings through the shared launcher' {
    $null=Add-TestHistory $tcp client $client $false 0 $false;$entry=(Read-TestHistory).items[0]
    function Show-Header {};function Write-UiPanel {};function Show-BackHint {}
    function Read-MenuChoice {return '1'}
    function Invoke-ClientSession($config){Assert ($config.port -eq 5201) 'Wrong repeat target';return 0}
    $script:ClientSeparateWindow=$false;$script:ClientWindow=$null;$script:UiCapture=[Text.StringBuilder]::new()
    try{Show-HistoryEntry $entry}finally{$script:UiCapture=$null}
    Assert ((Read-ClientSettings).options -eq '-t 1') 'Last settings not updated by repeat'
    Assert ((Read-TestHistory).items.Count -eq 1) 'Browsing history rewrote entries'
}
[void][IO.Directory]::CreateDirectory((Join-Path $PSScriptRoot 'results'))
$results|ConvertTo-Json -Depth 4|Set-Content (Join-Path $PSScriptRoot 'results/history.json') -Encoding UTF8
$results|Format-Table -AutoSize -Wrap
if(@($results|Where-Object Result -ne PASS).Count){exit 1}
