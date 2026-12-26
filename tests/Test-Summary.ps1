param([string]$ScriptPath = (Join-Path $PSScriptRoot '../iperf-tools-v4.7.0.bat'))
$ErrorActionPreference='Stop'
 $path=$ScriptPath
$body=([IO.File]::ReadAllText($path)-split '(?m)^#!powershell\r?$',2)[1]
$ast=[Management.Automation.Language.Parser]::ParseInput($body,[ref]$null,[ref]$null)
foreach($node in $ast.EndBlock.Statements){if($node -is [Management.Automation.Language.FunctionDefinitionAst]){. ([scriptblock]::Create($node.Extent.Text))}}
$r=New-Object Collections.Generic.List[object]
function Write-UiText{param($Object,[switch]$NoNewline);[void]$script:capture.AppendLine([string]$Object)}
function Output($text,$cancelled=$false,$role='client'){$script:capture=[Text.StringBuilder]::new();Show-TestSummary ([Text.StringBuilder]::new($text)) $cancelled 0 $false $role;return $script:capture.ToString()}
function Assert($ok,$msg){if(!$ok){throw $msg}}
function Check($name,[scriptblock]$test){try{&$test;$r.Add([pscustomobject]@{Test=$name;Result='PASS';Detail=''})}catch{$r.Add([pscustomobject]@{Test=$name;Result='FAIL';Detail=$_.Exception.Message})}}
Check 'Plain TCP screenshot becomes one concise line, not native rows' {
    $o=Output "[ 5] 0.00-10.01 sec 49.7 GBytes 42.6 Gbits/sec sender`n[ 5] 0.00-10.01 sec 49.7 GBytes 42.6 Gbits/sec receiver"
    Assert ($o -match '42[.,]6 Гбит/с' -and $o -match '49[.,]7 ГиБ' -and $o -match '10[.,]01 с') 'Wrong metrics'
    Assert ($o -notmatch 'sender|receiver|\[ 5\]') 'Native rows repeated'
    Assert ([regex]::Matches($o,'Скорость:').Count -eq 1) 'Duplicate flow'
}
Check 'Text bidir retains both directions' {
    $o=Output "[5][RX-S] 0-1 sec 128 KBytes 1.05 Mbits/sec receiver`n[8][TX-S] 0-1 sec 128 KBytes 1.05 Mbits/sec sender"
    Assert ($o -match 'Клиент -> сервер:' -and $o -match 'Сервер -> клиент:') 'Direction missing'
    Assert ($o -notmatch '\[TX|\[RX|sender|receiver') 'Raw rows repeated'
}
Check 'Parallel stream totals do not double count SUM rows' {
    $o=Output "[5] 0-1 sec 1 MBytes 8 Mbits/sec receiver`n[6] 0-1 sec 1 MBytes 8 Mbits/sec receiver`n[SUM] 0-1 sec 2 MBytes 16 Mbits/sec receiver"
    Assert ($o -match '16 Мбит/с' -and $o -match '2 МиБ') 'SUM double counted'
}
Check 'Server current partial test never uses previous summary' {
    $o=Output "Accepted connection from old`n[5] 0-1 sec 1 GBytes 8 Gbits/sec receiver`nServer listening on 5201 (test #2)`nAccepted connection from new`n[5] 0-0.2 sec 25 KBytes 1 Mbits/sec" $true 'server'
    Assert ($o -match '1 Мбит/с' -and $o -notmatch 'Гбит/с|ГиБ') $o
}
Check 'Server latest connection without measurements has no old speed' {
    $o=Output "Accepted connection from old`n[5] 0-1 sec 1 GBytes 8 Gbits/sec receiver`nAccepted connection from new" $true 'server'
    Assert ($o -match 'ещё нет измерений' -and $o -notmatch 'Гбит/с|Скорость:') $o
}
Check 'Server idle after completed test displays no old speed' {
    $o=Output "Accepted connection from old`n[5] 0-1 sec 1 GBytes 8 Gbits/sec receiver`nServer listening on 5201 (test #2)" $true 'server'
    Assert ($o -match 'активного измерения нет' -and $o -notmatch 'Гбит/с') $o
}
Check 'JSON single flow uses receiver once' {
    $o=Output '{"end":{"sum_sent":{"bits_per_second":2000000,"bytes":300000,"seconds":1},"sum_received":{"bits_per_second":1000000,"bytes":125000,"seconds":1}}}'
    Assert ($o -match '1 Мбит/с' -and $o -notmatch '2 Мбит/с') 'Wrong selected endpoint'
}
Check 'JSON bidir retains different direction rates' {
    $o=Output '{"start":{"test_start":{"bidir":1}},"end":{"sum_received":{"bits_per_second":1000000,"bytes":125000,"seconds":1},"sum_received_bidir_reverse":{"bits_per_second":2000000,"bytes":250000,"seconds":1}}}'
    Assert ($o -match 'Клиент -> сервер: 1 Мбит/с' -and $o -match 'Сервер -> клиент: 2 Мбит/с') 'JSON direction lost'
}
Check 'UDP missing loss does not print fake or empty percent' {
    $o=Output '{"end":{"sum_received":{"bits_per_second":1000000,"bytes":125000,"seconds":1,"jitter_ms":0.125}}}'
    Assert ($o -match 'jitter 0[.,]125 мс' -and $o -notmatch 'потери|%') 'Missing loss misreported'
}
Check 'UDP loss computed from available counters' {
    $o=Output '{"end":{"sum_received":{"bits_per_second":1000000,"bytes":125000,"seconds":1,"lost_packets":2,"packets":100}}}'
    Assert ($o -match 'потери 2 %') 'Counter-based loss missing'
}
Check 'Text UDP prints jitter and loss' {
    $o=Output '[5] 0-1 sec 120 KBytes 1 Mbits/sec 0.125 ms 2/100 (2%) receiver'
    Assert ($o -match 'jitter 0[.,]125 мс' -and $o -match 'потери 2 %') 'UDP details missing'
}
Check 'Interrupted JSON server never identifies old completed object as current test' {
    $o=Output '{"end":{"sum_received":{"bits_per_second":9000000000,"bytes":125000,"seconds":1}}}' $true 'server'
    Assert ($o -match 'не подтверждено' -and $o -notmatch 'Гбит/с') 'Old JSON leaked'
}
Check 'Byte-rate format uses binary byte units and converts to bits' {
    $o=Output '[5] 0-1 sec 1 MBytes 1 MBytes/sec receiver'
    Assert ($o -match '8[.,]39 Мбит/с' -and $o -match '1 МиБ') 'Byte conversion wrong'
}
Check 'Missing bidir reverse never reuses unrelated generic sum' {
    $o=Output '{"start":{"test_start":{"bidir":1}},"end":{"sum_received":{"bits_per_second":1000000,"bytes":125000,"seconds":1},"sum":{"bits_per_second":9000000,"bytes":1000000,"seconds":1}}}'
    Assert ($o -match 'Клиент -> сервер: 1 Мбит/с' -and $o -match 'Сервер -> клиент: нет итоговых данных' -and $o -notmatch '9 Мбит/с') 'Reverse substituted'
}
Check 'Completed persistent server waiting for next client is idle' {
    $buffer=[Text.StringBuilder]::new("Server listening on 5201 (test #1)`nAccepted connection from a`n[5] 0-1 sec 1 MBytes 8 Mbits/sec receiver`nServer listening on 5201 (test #2)")
    Assert (Test-ServerIdle $buffer server) 'Idle server not detected'
    Assert (!(Test-ServerIdle $buffer client)) 'Client mistaken for server'
    $null=$buffer.AppendLine('Accepted connection from b')
    Assert (!(Test-ServerIdle $buffer server)) 'Active new client mistaken for idle'
}
[void][IO.Directory]::CreateDirectory((Join-Path $PSScriptRoot 'results'))
$r|ConvertTo-Json -Depth 4|Set-Content (Join-Path $PSScriptRoot 'results/summary.json') -Encoding UTF8
$r|Format-Table -AutoSize -Wrap
if(@($r|Where-Object Result -ne PASS).Count){exit 1}
