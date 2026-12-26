param([string]$ScriptPath = (Join-Path $PSScriptRoot '../iperf-tools-v4.7.0.bat'))
$ErrorActionPreference='Stop'
$ScriptPath=(Resolve-Path -LiteralPath $ScriptPath).Path
$source=[IO.File]::ReadAllText($ScriptPath)
$body=($source -split '(?m)^#!powershell\r?$',2)[1]
$tokens=$null;$errors=$null
$ast=[Management.Automation.Language.Parser]::ParseInput($body,[ref]$tokens,[ref]$errors)
if($errors.Count){throw ($errors -join "`n")}
foreach($node in $ast.EndBlock.Statements){if($node -is [Management.Automation.Language.FunctionDefinitionAst]){. ([scriptblock]::Create($node.Extent.Text))}}
$testRoot=Join-Path $PSScriptRoot ('results/interface-'+[guid]::NewGuid().ToString('N'))
$root=$testRoot
$results=New-Object Collections.Generic.List[object]
function Assert($ok,$message){if(!$ok){throw $message}}
function Check($name,[scriptblock]$test){try{&$test;$results.Add([pscustomobject]@{Test=$name;Result='PASS';Detail=''})}catch{$results.Add([pscustomobject]@{Test=$name;Result='FAIL';Detail=$_.Exception.Message})}}
function Write-UiText {param($Object,[switch]$NoNewline);[void]$script:captured.AppendLine([string]$Object)}
function Summary($text,$language){Set-UiLanguage $language;$script:captured=[Text.StringBuilder]::new();Show-TestSummary ([Text.StringBuilder]::new($text)) $false 0 $false;return $script:captured.ToString()}
Initialize-Messages
Check 'All message keys have RU and EN with matching format placeholders' {
    Assert ($script:Messages.Count -ge 160) 'Incomplete message catalog'
    foreach($key in $script:Messages.Keys){
        $pair=$script:Messages[$key]
        Assert (![string]::IsNullOrWhiteSpace($pair.ru) -and ![string]::IsNullOrWhiteSpace($pair.en)) "Empty translation: $key"
        $ru=@([regex]::Matches($pair.ru,'\{\d+(?::[^}]+)?\}')|ForEach-Object Value)|Sort-Object
        $en=@([regex]::Matches($pair.en,'\{\d+(?::[^}]+)?\}')|ForEach-Object Value)|Sort-Object
        Assert (($ru -join '|') -eq ($en -join '|')) "Placeholder mismatch: $key"
        Assert ($pair.en -notmatch '[А-Яа-яЁё]') "Russian text in English catalog: $key"
    }
}
Check 'Every Get-Text call refers to a catalog key' {
    $calls=$ast.FindAll({param($n)$n -is [Management.Automation.Language.CommandAst] -and $n.GetCommandName() -eq 'Get-Text'},$true)
    foreach($call in $calls){if($call.CommandElements[1] -is [Management.Automation.Language.StringConstantExpressionAst]){Assert ($script:Messages.ContainsKey($call.CommandElements[1].Value)) 'Unknown message key'}}
}
Check 'No untranslated Russian UI strings outside catalog and language selector' {
    $strings=$ast.FindAll({param($n)($n -is [Management.Automation.Language.StringConstantExpressionAst] -or $n -is [Management.Automation.Language.ExpandableStringExpressionAst]) -and $n.Value -match '[А-Яа-яЁё]'},$true)
    foreach($node in $strings){
        $parent=$node.Parent;while($parent -and $parent -isnot [Management.Automation.Language.FunctionDefinitionAst]){$parent=$parent.Parent}
        $allowed=$parent -and $parent.Name -in 'Initialize-Messages','Select-UiLanguage','Show-UiOptions'
        if($node.Value -match '^\^\['){$allowed=$true}
        Assert $allowed ('Untranslated string: '+$node.Extent.Text)
    }
}
Check 'English substitution, formatting and default option labels' {
    Set-UiLanguage en
    Assert ((Get-Text ModePortInMenu @('-p')) -eq 'Choose the mode and port in the menu. Remove -p.') 'Argument formatting'
    Assert ((Get-Text OptionValuePrompt @('Duration','30')) -eq '  ▸ Duration (Enter: 30, Esc: cancel)') 'Multiple arguments'
    Assert ((Get-Text KeepAddress @('::1')) -eq ' (Enter: ::1)') 'Address hint'
    Assert ((Get-Text DefaultValue) -eq 'default') 'Nested default label'
}
Check 'English TCP summary and decimal separator' {
    $o=Summary '[5] 0-1.25 sec 1.5 MBytes 8.25 Mbits/sec receiver' en
    Assert ($o -match 'TEST SUMMARY: Completed' -and $o -match 'Speed: 8\.25 Mbit/s \| 1\.5 MiB \| 1\.25 s') $o
    Assert ($o -notmatch '[А-Яа-яЁё]') 'Russian summary leaked'
}
Check 'Russian TCP summary remains localized' {
    $o=Summary '[5] 0-1.25 sec 1.5 MBytes 8.25 Mbits/sec receiver' ru
    Assert ($o -match 'ИТОГ ТЕСТА: Завершён' -and $o -match '8,25 Мбит/с') $o
}
Check 'English JSON bidir and UDP details' {
    $o=Summary '{"start":{"test_start":{"bidir":1}},"end":{"sum_received":{"bits_per_second":1000000,"bytes":125000,"seconds":1,"jitter_ms":0.125,"lost_percent":2},"sum_received_bidir_reverse":{"bits_per_second":2000000,"bytes":250000,"seconds":1}}}' en
    Assert ($o -match 'Client -> server: 1 Mbit/s' -and $o -match 'Server -> client: 2 Mbit/s' -and $o -match 'jitter 0\.125 ms; loss 2 %') $o
}
Check 'Validation exceptions use active language' {
    Set-UiLanguage en
    try {Get-Port 0;throw 'Accepted invalid port'}catch{Assert ($_.Exception.Message -eq 'Enter a port from 1 to 65535.') 'Port error not translated'}
    try {Test-Address 'bad host';throw 'Accepted invalid address'}catch{Assert ($_.Exception.Message -match '^Enter a server name') 'Address error not translated'}
}
Check 'Missing preferences do not create files' {
    $p=Read-UiPreferences
    Assert ($null -eq $p.language -and $p.theme -eq 'classic' -and !(Test-Path -LiteralPath $root)) 'Default read created files'
}
Check 'Saving language and theme preserves the other selection' {
    Save-UiPreference language en;Save-UiPreference theme dark
    $p=Read-UiPreferences;Assert ($p.language -eq 'en' -and $p.theme -eq 'dark') 'Selection lost'
    Save-UiPreference language ru;$p=Read-UiPreferences;Assert ($p.language -eq 'ru' -and $p.theme -eq 'dark') 'Language reset theme'
    Save-UiPreference theme light;$p=Read-UiPreferences;Assert ($p.language -eq 'ru' -and $p.theme -eq 'light') 'Theme reset language'
    $leftovers=@(Get-ChildItem -LiteralPath $root -Filter '*.tmp');Assert ($leftovers.Count -eq 0) ('Temporary file left over: '+(($leftovers|ForEach-Object{$_.FullName+' extension='+$_.Extension}) -join ', '))
}
Check 'Concurrent preference writes preserve language and theme' {
    $jobRoot=Join-Path $testRoot 'parallel'
    $worker={
        param($scriptPath,$rootPath,$field,$value)
        $ErrorActionPreference='Stop'
        $text=([IO.File]::ReadAllText($scriptPath)-split '(?m)^#!powershell\r?$',2)[1]
        $tree=[Management.Automation.Language.Parser]::ParseInput($text,[ref]$null,[ref]$null)
        foreach($node in $tree.EndBlock.Statements){if($node -is [Management.Automation.Language.FunctionDefinitionAst]){. ([scriptblock]::Create($node.Extent.Text))}}
        $root=$rootPath
        Save-UiPreference $field $value
    }
    $jobs=@((Start-Job $worker -ArgumentList $ScriptPath,$jobRoot,'language','en'),
            (Start-Job $worker -ArgumentList $ScriptPath,$jobRoot,'theme','dark'))
    $null=$jobs|Receive-Job -Wait -AutoRemoveJob -ErrorAction Stop
    $saved=Get-Content (Join-Path $jobRoot 'preferences.json') -Raw|ConvertFrom-Json
    Assert ($saved.language -eq 'en' -and $saved.theme -eq 'dark') 'Parallel update lost a field'
}
Check 'Invalid preferences recover only after exact backup' {
    $validRoot=$root
    try {
        $root=Join-Path $testRoot 'invalid';[void][IO.Directory]::CreateDirectory($root)
        foreach($bad in @('null','[]','1','"text"','{"language":"es"}','{"theme":"invalid"}','{"language":["en"]}')){
            $path=Join-Path $root 'preferences.json';[IO.File]::WriteAllText($path,$bad)
            $rejected=$false;try{$null=Read-UiPreferences}catch{$rejected=$true};Assert $rejected ('Accepted '+$bad)
            Save-UiPreference language en
            Assert ([IO.File]::ReadAllText($script:RecoveredPreferencesBackup) -eq $bad) 'Backup differs from original'
            $fixed=Read-UiPreferences;Assert ($fixed.language -eq 'en') 'Recovery did not persist selection'
        }
    } finally {$root=$validRoot}
}
Check 'Read access errors do not trigger recovery or overwrite' {
    $oldRoot=$root
    $root=Join-Path $testRoot 'locked';[void][IO.Directory]::CreateDirectory($root);$path=Join-Path $root 'preferences.json';$content='{"language":"en","theme":"dark"}';[IO.File]::WriteAllText($path,$content)
    $stream=[IO.File]::Open($path,[IO.FileMode]::Open,[IO.FileAccess]::ReadWrite,[IO.FileShare]::None)
    try{$failed=$false;try{Save-UiPreference language ru}catch{$failed=$true};Assert $failed 'Locked file accepted';Assert (!$script:RecoveredPreferencesBackup) 'I/O error classified as corruption'}finally{$stream.Dispose()}
    try{Assert ([IO.File]::ReadAllText($path) -eq $content) 'Locked data changed';Assert (@(Get-ChildItem $root -Filter '*.bak').Count -eq 0) 'Unnecessary backup'}finally{$root=$oldRoot}
}
Check 'Readable message identifiers and no batch color flash' {
    Assert (@($script:Messages.Keys|Where-Object {$_ -match '^Text\d{3}$'}).Count -eq 0) 'Numeric message IDs remain'
    Assert ($source -notmatch '(?im)^\s*color\s+') 'Batch overrides the saved palette'
}
Check 'Server state is shared by summary and idle detection' {
    $state=Get-ServerState "Server listening on 5201 (test #1)`nAccepted connection from one`nServer listening on 5201 (test #2)"
    Assert ($state.Idle -and $state.ConnectionStart -ge 0) 'Idle state'
    Assert (Test-ServerIdle ([Text.StringBuilder]::new('Server listening on 5201')) server) 'Idle wrapper'
}
[void][IO.Directory]::CreateDirectory((Join-Path $PSScriptRoot 'results'))
$results|ConvertTo-Json -Depth 4|Set-Content (Join-Path $PSScriptRoot 'results/interface.json') -Encoding UTF8
$results|Format-Table -AutoSize -Wrap
if(@($results|Where-Object Result -ne PASS).Count){exit 1}
