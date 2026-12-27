param([string]$ScriptPath=(Join-Path $PSScriptRoot '../iperf-tools-v4.8.0.bat'))
$ErrorActionPreference='Stop'
$ScriptPath=(Resolve-Path -LiteralPath $ScriptPath).Path
$source=[IO.File]::ReadAllText($ScriptPath)
$body=($source -split '(?m)^#!powershell\r?$',2)[1]
$errors=$null
$ast=[Management.Automation.Language.Parser]::ParseInput($body,[ref]$null,[ref]$errors)
if($errors.Count){throw ($errors -join "`n")}
foreach($node in $ast.EndBlock.Statements){if($node -is [Management.Automation.Language.FunctionDefinitionAst]){. ([scriptblock]::Create($node.Extent.Text))}}
$base=Join-Path $PSScriptRoot ('results/profiles-'+[guid]::NewGuid().ToString('N'))
$results=[Collections.Generic.List[object]]::new()
$script:capture=[Text.StringBuilder]::new()
function Write-UiText {param($Object,[switch]$NoNewline,$Role);[void]$script:capture.AppendLine([string]$Object)}
function Assert($condition,$message){if(!$condition){throw $message}}
function Reject([scriptblock]$action,$message){$rejected=$false;try{&$action}catch{$rejected=$true};Assert $rejected $message}
function Check($name,[scriptblock]$action){
    $script:root=Join-Path $base ([guid]::NewGuid().ToString('N'))
    $script:settings=Join-Path $script:root 'client.json'
    $script:logs=Join-Path $script:root 'logs'
    $script:capture.Clear()|Out-Null
    try{&$action;$results.Add([pscustomobject]@{Test=$name;Result='PASS';Detail=''})}
    catch{$results.Add([pscustomobject]@{Test=$name;Result='FAIL';Detail=$_.Exception.Message})}
}
function Profile($name='Client',$role='client'){
    $config=if($role -eq 'client'){@{server='127.0.0.1';port=5201;options='-t 1'}}else{@{port=5202;options='-1'}}
    return [pscustomobject]@{id=[guid]::NewGuid().ToString('N');name=$name;role=$role;config=$config}
}
function Keyboard([object[]]$keys){
    $queue=[Collections.Generic.Queue[object]]::new()
    foreach($key in $keys){$queue.Enqueue($key)}
    $keyboard=[pscustomobject]@{Keys=$queue}
    $keyboard|Add-Member ScriptMethod ReadKey {param($options);if(!$this.Keys.Count){throw 'Unexpected extra key read'};return $this.Keys.Dequeue()}
    return $keyboard
}
function Key($vk,$character){return [pscustomobject]@{VirtualKeyCode=$vk;Character=[char]$character;KeyDown=$true}}
Initialize-Messages;Set-UiLanguage en
Check 'Missing profile store is read without creating files' {
    $p=Read-Profiles;Assert ($p.version -eq 1 -and $p.items.Count -eq 0 -and !(Test-Path $root)) 'Unexpected default profile data'
}
Check 'Client and server profiles round-trip with Unicode names' {
    Set-SavedProfile (Profile 'Локальная сеть');Set-SavedProfile (Profile 'Сервер IPv6' server)
    $p=Read-Profiles;Assert ($p.items.Count -eq 2) 'Count';Assert ($p.items[0].name -eq 'Локальная сеть') 'Unicode';Assert ($p.items[1].role -eq 'server' -and !$p.items[1].config.server) 'Server config'
    Assert (@(Get-ChildItem $root -Filter '*.tmp').Count -eq 0) 'Temporary files left'
}
Check 'Reject invalid names and oversized options' {
    foreach($name in @('',('x'*65),"bad`nname",('bad'+[char]27+'name'))){Reject {Set-SavedProfile (Profile $name)} 'Invalid name accepted'}
    $p=Profile;$p.config.options='x'*8193;Reject {Set-SavedProfile $p} 'Long options accepted'
}
Check 'Reject invalid addresses ports roles and prohibited options' {
    $p=Profile;$p.config.server='invalid address';Reject {Set-SavedProfile $p} 'Address'
    $p=Profile;$p.config.port=0;Reject {Set-SavedProfile $p} 'Port'
    $p=Profile;$p.role='other';Reject {Set-SavedProfile $p} 'Role'
    foreach($option in @('-D','-c example.org','-p 1')){$p=Profile;$p.config.options=$option;Reject {Set-SavedProfile $p} 'Unsafe mode option'}
}
Check 'Duplicate names are case-insensitive and require explicit replacement' {
    Set-SavedProfile (Profile 'LAN')
    Reject {Set-SavedProfile (Profile 'lan' client)} 'Duplicate accepted'
    Assert ((Read-Profiles).items.Count -eq 1) 'Duplicate write changed file'
}
Check 'Explicit replacement preserves identity and changes requested settings' {
    Set-SavedProfile (Profile 'LAN');$old=(Read-Profiles).items[0]
    $replacement=Profile 'LAN' client;$replacement.id=$old.id;$replacement.config.port=5302
    Set-SavedProfile $replacement $old
    $new=(Read-Profiles).items[0];Assert ($new.id -eq $old.id -and $new.config.port -eq 5302) 'Replacement failed'
}
Check 'Client and server can have the same profile name without replacing each other' {
    Set-SavedProfile (Profile 'LAN' client);Set-SavedProfile (Profile 'LAN' server)
    $p=Read-Profiles;Assert ($p.items.Count -eq 2 -and @($p.items.role|Select-Object -Unique).Count -eq 2) 'Role-scoped names not retained'
}
Check 'A saved profile cannot silently change its role' {
    Set-SavedProfile (Profile 'LAN');$old=(Read-Profiles).items[0]
    $candidate=Profile 'LAN' server;$candidate.id=$old.id
    Reject {Set-SavedProfile $candidate $old} 'Role changed'
    Assert ((Read-Profiles).items[0].role -eq 'client') 'Original role lost'
}
Check 'Editing and renaming preserve other profiles' {
    Set-SavedProfile (Profile 'One');Set-SavedProfile (Profile 'Two' server)
    $old=(Read-Profiles).items|Where-Object name -eq One
    $new=ConvertTo-SavedProfile $old;$new.name='Renamed';$new.config.port=5301
    Set-SavedProfile $new $old
    $p=Read-Profiles;Assert ($p.items.Count -eq 2 -and @($p.items|Where-Object name -eq Two).Count -eq 1) 'Other profile lost'
    Assert (($p.items|Where-Object name -eq Renamed).config.port -eq 5301) 'Edit missing'
}
Check 'Renaming to an occupied name is rejected without changes' {
    Set-SavedProfile (Profile 'One');Set-SavedProfile (Profile 'Two')
    $old=(Read-Profiles).items|Where-Object name -eq One;$new=ConvertTo-SavedProfile $old;$new.name='TWO'
    $hash=(Get-FileHash (Join-Path $root profiles.json)).Hash
    Reject {Set-SavedProfile $new $old} 'Rename collision accepted'
    Assert ((Get-FileHash (Join-Path $root profiles.json)).Hash -eq $hash) 'Collision changed store'
}
Check 'Stale edits and deletes do not overwrite concurrent changes' {
    Set-SavedProfile (Profile);$old=(Read-Profiles).items[0];$new=ConvertTo-SavedProfile $old;$new.name='Changed';Set-SavedProfile $new $old
    Reject {Set-SavedProfile $old $old} 'Stale edit accepted';Reject {Remove-SavedProfile $old} 'Stale delete accepted'
    Assert ((Read-Profiles).items[0].name -eq 'Changed') 'Concurrent update lost'
}
Check 'Deletion preserves an empty array in the document' {
    Set-SavedProfile (Profile);Remove-SavedProfile (Read-Profiles).items[0]
    $p=Read-Profiles;Assert ($p.items -is [array] -and $p.items.Count -eq 0) 'Empty array not retained'
}
Check 'Corrupt profile stores cannot be silently overwritten' {
    [void][IO.Directory]::CreateDirectory($root)
    foreach($bad in @('{bad','null','[]','{"version":2,"items":[]}','{"version":1,"items":null}','{"version":1,"items":[{}]}')){
        $path=Join-Path $root profiles.json;[IO.File]::WriteAllText($path,$bad)
        Reject {Read-Profiles -Strict} 'Bad store accepted';Reject {Set-SavedProfile (Profile)} 'Bad store overwritten'
        Assert ([IO.File]::ReadAllText($path) -ceq $bad) 'Corrupt data altered'
    }
}
Check 'One damaged entry leaves valid profiles usable without changing the source file' {
    Set-SavedProfile (Profile Good);$file=Join-Path $root profiles.json
    $document=[IO.File]::ReadAllText($file)|ConvertFrom-Json;$document.items=@($document.items)+@(@{id='broken';name='Broken'})
    [IO.File]::WriteAllText($file,($document|ConvertTo-Json -Depth 5));$hash=(Get-FileHash $file).Hash
    $read=Read-Profiles;Assert ($read.items.Count -eq 1 -and $read.items[0].name -eq 'Good' -and $read.DamagedCount -eq 1) 'Valid profile unavailable'
    Reject {Remove-SavedProfile $read.items[0]} 'Damaged store rewritten on delete'
    Reject {Set-SavedProfile (Profile New)} 'Damaged store rewritten on save'
    Assert ((Get-FileHash $file).Hash -eq $hash) 'Original file altered'
}
Check 'Replacement confirmation displays both full sets of settings' {
    function Show-Header {};function Show-BackHint {};function Read-MenuChoice {return '1'}
    $old=Profile Same;$new=Profile Same;$new.config.port=5309;$new.config.options='-t 9'
    $null=Confirm-ProfileAction ReplaceProfileQuestion $old $new
    $text=$script:capture.ToString();Assert ($text.Contains('PREVIOUS SETTINGS') -and $text.Contains('NEW SETTINGS') -and $text.Contains('5309') -and $text.Contains('5201')) 'Comparison missing'
}
Check 'Returning from profile saving restores raw errors and interruption warnings' {
    function Show-Header {};function Show-TestSummary {};function Save-ConfigurationProfile {return 'saved'}
    Request-ResultSave ([Text.StringBuilder]::new('ORIGINAL DIAGNOSTIC')) client -Interrupted -Truncated -ProfileConfig (Profile).config -keyboard (Keyboard @((Key 80 112),(Key 27 27)))
    $text=$script:capture.ToString();Assert ($text.Contains('ORIGINAL DIAGNOSTIC') -and $text.Contains((Get-Text InterruptedNotice)) -and $text.Contains((Get-Text TruncatedNotice))) 'Output or warnings lost'
}
Check 'Restored output keeps two-space indentation and exit code even without measurements' {
    function Show-Header {};function Show-TestSummary {};function Save-ConfigurationProfile {return 'saved'}
    Request-ResultSave ([Text.StringBuilder]::new("first`nsecond")) client -NoResult -ExitCode 7 -ProfileConfig (Profile).config -keyboard (Keyboard @((Key 80 112),(Key 27 27)))
    $text=$script:capture.ToString();Assert ($text.Contains("  first`n  second") -and $text.Contains((Get-Text IperfExitCode @(7)))) 'Indentation or exit code missing'
    $script:capture.Clear()|Out-Null
    Request-ResultSave ([Text.StringBuilder]::new()) server -NoResult -ExitCode 0 -ProfileConfig (Profile Server server).config -keyboard (Keyboard @((Key 80 112),(Key 27 27)))
    Assert ($script:capture.ToString().Contains((Get-Text IperfExitCode @(0)))) 'Empty logfile buffer hid exit code'
}
Check 'Damaged store disables modification menu items and rejects saving before opening forms' {
    Set-SavedProfile (Profile Good);$file=Join-Path $root profiles.json;$doc=[IO.File]::ReadAllText($file)|ConvertFrom-Json;$doc.items=@($doc.items)+@(@{id='broken'})
    [IO.File]::WriteAllText($file,($doc|ConvertTo-Json -Depth 5))
    function Show-Header {$script:MenuChoices=@()}
    function Read-MenuChoice {Assert ($script:MenuChoices -notcontains 7 -and $script:MenuChoices -notcontains 8) 'Damaged actions still enabled';Assert ($script:MenuChoices -contains 1) 'Valid launch disabled';return $null}
    $null=Read-ProfileSelection -Actions
    function Read-ProfileName {throw 'Name prompt must not open'}
    Reject {Save-ConfigurationProfile client (Profile).config -Edit} 'Save procedure opened despite damaged store'
}
Check 'Save last settings is disabled until a client or server configuration exists' {
    function Show-Header {$script:MenuChoices=@()}
    $script:expectSaveEnabled=$false
    function Read-MenuChoice {Assert (($script:MenuChoices -contains 7) -eq $script:expectSaveEnabled) 'Incorrect availability of Save last settings';return $null}
    $null=Read-ProfileSelection -Actions
    Save-ClientSettings (Profile).config;$script:expectSaveEnabled=$true
    $null=Read-ProfileSelection -Actions
}
Check 'Restored screen hides forced-stop exit codes but retains real errors' {
    function Show-Header {};function Show-TestSummary {};function Save-ConfigurationProfile {return 'saved'}
    foreach($interrupted in @($false,$true)){
        $script:capture.Clear()|Out-Null
        Request-ResultSave ([Text.StringBuilder]::new('measurement')) server -Cancelled -Interrupted:$interrupted -ExitCode 130 -ProfileConfig (Profile Server server).config -keyboard (Keyboard @((Key 80 112),(Key 27 27)))
        Assert (!$script:capture.ToString().Contains((Get-Text IperfExitCode @(130)))) 'Forced-stop code appeared after profile saving'
    }
    $script:capture.Clear()|Out-Null
    Request-ResultSave ([Text.StringBuilder]::new('error')) client -ExitCode 130 -ProfileConfig (Profile).config -keyboard (Keyboard @((Key 80 112),(Key 27 27)))
    Assert ($script:capture.ToString().Contains((Get-Text IperfExitCode @(130)))) 'Real process error hidden'
}
Check 'Oversized stores and too many profiles are rejected' {
    [void][IO.Directory]::CreateDirectory($root);[IO.File]::WriteAllText((Join-Path $root profiles.json),(' '*262145))
    Reject {Read-Profiles} 'Oversized store accepted'
    $script:root=Join-Path $root 'count';$script:ToolLimits.ProfilesCount=2
    try{Set-SavedProfile (Profile One);Set-SavedProfile (Profile Two);Reject {Set-SavedProfile (Profile Three)} 'Count limit ignored';Assert ((Read-Profiles).items.Count -eq 2) 'Count limit changed store'}finally{$script:ToolLimits.ProfilesCount=100}
}
Check 'I/O failures preserve the existing profile store' {
    Set-SavedProfile (Profile One);$path=Join-Path $root profiles.json;$old=[IO.File]::ReadAllText($path)
    $stream=[IO.File]::Open($path,[IO.FileMode]::Open,[IO.FileAccess]::ReadWrite,[IO.FileShare]::None)
    try{Reject {Set-SavedProfile (Profile Two)} 'Locked store overwritten'}finally{$stream.Dispose()}
    Assert ([IO.File]::ReadAllText($path) -ceq $old) 'Locked data changed'
}
Check 'Parallel saves merge under the profile mutex' {
    $worker={param($file,$directory,$name)
        $body=([IO.File]::ReadAllText($file)-split '(?m)^#!powershell\r?$',2)[1]
        $ast=[Management.Automation.Language.Parser]::ParseInput($body,[ref]$null,[ref]$null)
        foreach($node in $ast.EndBlock.Statements){if($node -is [Management.Automation.Language.FunctionDefinitionAst]){. ([scriptblock]::Create($node.Extent.Text))}}
        $root=$directory;Set-UiLanguage en
        Set-SavedProfile ([pscustomobject]@{id=[guid]::NewGuid().ToString('N');name=$name;role='server';config=@{port=5201;options=''}})
    }
    $jobs=@((Start-Job $worker -ArgumentList $ScriptPath,$root,'One'),(Start-Job $worker -ArgumentList $ScriptPath,$root,'Two'))
    try{$jobs|Wait-Job -Timeout 15|Out-Null;foreach($job in $jobs){Assert ($job.State -eq 'Completed') 'Worker did not finish';Receive-Job $job -ErrorAction Stop|Out-Null};Assert ((Read-Profiles).items.Count -eq 2) 'Parallel save lost profile'}finally{$jobs|Remove-Job -Force}
}
Check 'Pagination retains every profile and groups clients before servers' {
    $items=@();for($i=0;$i -lt 11;$i++){$items+=Profile ('Profile '+$i) $(if($i%2){'server'}else{'client'})}
    $ids=@();for($page=0;$page -lt 3;$page++){$view=Get-ProfilePage $items $page;Assert ($view.Pages -eq 3 -and $view.Items.Count -le 4) 'Page layout';$ids+=@($view.Items|ForEach-Object id)}
    Assert (@($ids|Select-Object -Unique).Count -eq 11) 'Missing or duplicate entry'
    Assert ((Get-ProfilePage $items 99).Index -eq 2) 'Out-of-range page not clamped'
}
Check 'Arrow keys work only in a paginated menu' {
    Assert ((Read-MenuChoice -Paged -keyboard (Keyboard @((Key 39 0)))) -eq 'next') 'Next key'
    Assert ((Read-MenuChoice -Paged -keyboard (Keyboard @((Key 37 0)))) -eq 'previous') 'Previous key'
}
Check 'Paginated profile screen formats the page counter and enables arrows' {
    for($i=0;$i -lt 5;$i++){Set-SavedProfile (Profile ('Entry '+$i))}
    function Show-Header {}
    function Read-MenuChoice {param([switch]$Paged);Assert $Paged 'Pagination keys unavailable';return $null}
    $null=Read-ProfileSelection -Actions
    Assert ($script:capture.ToString().Contains('Page 1 of 2')) 'Page counter could not be rendered'
}
Check 'Main footer registers profiles and options in wide and narrow layouts' {
    function Get-PanelWidth {return 72}
    $script:MenuChoices=@();Write-MenuFooter
    Assert ($script:MenuChoices -contains 7 -and $script:MenuChoices -contains 8) 'Wide footer keys missing'
    function Get-PanelWidth {return 24}
    $script:MenuChoices=@();Write-MenuFooter
    Assert ($script:MenuChoices -contains 7 -and $script:MenuChoices -contains 8) 'Narrow footer keys missing'
}
Check 'Managing an empty list reports no profiles without opening another screen' {
    function Show-Header {}
    function Read-MenuChoice {if(!$script:emptyManagePressed){$script:emptyManagePressed=$true;return '8'};return $null}
    function Show-ProfileManagement {throw 'Empty management screen should not open'}
    $script:emptyManagePressed=$false;$null=Read-ProfileSelection -Actions
    Assert ($script:capture.ToString().Contains('No profiles yet')) 'Empty-list notice missing'
}
Check 'Profile saving edits a copy and does not change last settings' {
    Save-ClientSettings @{server='127.0.0.1';port=5201;options='-t 2'};$original=Read-ClientSettings
    function Show-Header {}
    function Write-UiPanel {}
    function Read-ClientForm($previous){$previous.port=5301;return $previous}
    function Read-ProfileName {return 'Edited copy'}
    $script:profileEditStage=0
    function Read-MenuChoice {$script:profileEditStage++;if($script:profileEditStage -eq 1){return '2'};return '1'}
    $notice=Save-ConfigurationProfile client $original -Edit
    Assert ($notice -match 'saved' -and (Read-Profiles).items[0].config.port -eq 5301) 'Edited profile not saved'
    Assert ($original.port -eq 5201 -and (Read-ClientSettings).port -eq 5201) 'Last settings mutated while saving'
}
Check 'Cancelling save-as-profile leaves profile storage untouched' {
    function Show-Header {}
    function Write-UiPanel {}
    function Read-ProfileName {return $null}
    function Read-MenuChoice {return '1'}
    $null=Save-ConfigurationProfile client (Profile).config -Edit
    Assert (!(Test-Path (Join-Path $root profiles.json))) 'Cancelled form saved profile'
}
Check 'Cancelling a replacement preserves the existing profile' {
    Set-SavedProfile (Profile Existing client);$old=(Read-Profiles).items[0]
    function Show-Header {};function Write-UiPanel {};function Read-ProfileName {return 'Existing'};function Confirm-ProfileAction {return $false}
    $null=Save-ConfigurationProfile client (Profile).config
    Assert ((Read-Profiles).items.Count -eq 1 -and (Get-ProfileSignature (Read-Profiles).items[0]) -ceq (Get-ProfileSignature $old)) 'Cancelled replacement altered profile'
}
Check 'Saving unchanged settings asks for a name and explicit save without opening address fields' {
    function Show-Header {};function Write-UiPanel {};function Show-BackHint {}
    function Read-ProfileName {return 'Unchanged'}
    function Read-MenuChoice {return '1'}
    function Read-ClientForm {throw 'Address form should not open'}
    $config=(Profile).config;$config.options=''
    $null=Save-ConfigurationProfile client $config -Edit
    $saved=(Read-Profiles).items[0]
    Assert ($saved.name -eq 'Unchanged' -and $saved.config.options -eq '' -and $saved.config.server -eq '127.0.0.1') 'Unchanged profile not saved'
}
Check 'Submitting a new profile name saves immediately without another confirmation' {
    function Show-Header {};function Write-UiPanel {}
    $script:profileNameSubmitted=$false;$script:saveChoiceCount=0
    function Read-MenuChoice {param($DefaultChoice);if($script:profileNameSubmitted){throw 'Unexpected confirmation after name'};$script:saveChoiceCount++;Assert ($DefaultChoice -eq '1') 'Enter default unavailable';return '1'}
    function Read-ProfileName {param([switch]$Saving);Assert $Saving 'Name prompt must say Enter saves';$script:profileNameSubmitted=$true;return 'Saved immediately'}
    $notice=Save-ConfigurationProfile client (Profile).config -Edit
    Assert ($script:saveChoiceCount -eq 1 -and $notice.Contains('saved') -and (Read-Profiles).items[0].name -eq 'Saved immediately') 'Name submission did not persist profile'
}
Check 'Cancelling the profile review does not create a profile' {
    function Show-Header {};function Write-UiPanel {};function Show-BackHint {}
    function Read-ProfileName {return 'Cancelled'};function Read-MenuChoice {return $null}
    $null=Save-ConfigurationProfile server (Profile Server server).config -Edit
    Assert (!(Test-Path (Join-Path $root profiles.json))) 'Review cancellation wrote profile'
}
Check 'Cancelling optional editing keeps the original settings available for saving' {
    function Show-Header {};function Write-UiPanel {};function Show-BackHint {}
    function Read-ProfileName {return 'Original'}
    $script:profileEditStage=0
    function Read-MenuChoice {$script:profileEditStage++;if($script:profileEditStage -eq 1){return '2'};return '1'}
    function Read-ClientForm {return $null}
    $null=Save-ConfigurationProfile client (Profile).config -Edit
    Assert ((Read-Profiles).items[0].config.port -eq 5201) 'Cancelled editing changed settings'
}
Check 'Save-as-profile can be followed by saving the original test output' {
    function Save-ConfigurationProfile($role,$config,[switch]$Edit){Assert $Edit 'Editing not offered';$script:profileCalled=$true;return 'saved'}
    function Show-Header {};function Show-TestSummary {}
    $script:profileCalled=$false;$buffer=[Text.StringBuilder]::new('original output')
    $keyboard=Keyboard @((Key 80 112),(Key 83 115))
    Request-ResultSave $buffer client -ProfileConfig (Profile).config -keyboard $keyboard
    Assert ($script:profileCalled -and $keyboard.Keys.Count -eq 0) 'Profile action missing'
    $files=@(Get-ChildItem -LiteralPath $logs -File);Assert ($files.Count -eq 1 -and [IO.File]::ReadAllText($files[0].FullName) -eq 'original output') 'Raw output lost'
}
Check 'Saving a result alone consumes no extra confirmation key' {
    $keyboard=Keyboard @((Key 83 115));Request-ResultSave ([Text.StringBuilder]::new('data')) server -ProfileConfig (Profile Server server).config -keyboard $keyboard
    Assert (@(Get-ChildItem -LiteralPath $logs -File).Count -eq 1) 'Result not saved'
}
Check 'Explicit-log completion allows profile save without a duplicate log' {
    function Save-ConfigurationProfile {return 'saved'};function Show-Header {}
    $keyboard=Keyboard @((Key 80 112),(Key 13 13));Request-ResultSave ([Text.StringBuilder]::new()) server -NoResult -ProfileConfig (Profile Server server).config -keyboard $keyboard
    Assert (!(Test-Path $logs)) 'Explicit log duplicated'
}
Check 'Running client profile updates last settings without altering profile' {
    Set-SavedProfile (Profile);$p=(Read-Profiles).items[0];$before=Get-ProfileSignature $p
    $script:ClientSeparateWindow=$false;$script:ClientWindow=$null
    function Invoke-ClientSession($client){return 0}
    Start-RoleSession $p.role $p.config
    Assert ((Read-ClientSettings).options -eq '-t 1') 'Last client not updated'
    Assert ((Get-ProfileSignature (Read-Profiles).items[0]) -ceq $before) 'Profile changed on launch'
}
Check 'Starting server profile delegates settings persistence to the running server' {
    $script:ServerSeparateWindow=$false;$script:serverCalled=$false
    function Invoke-ServerSession($port,$options){$script:serverCalled=$true;Assert ($port -eq 5202 -and $options -eq '-1') 'Wrong server args';return 0}
    Start-RoleSession server (Profile Server server).config
    Assert ($script:serverCalled -and !(Test-Path (Join-Path $root server.json))) 'Premature server settings write'
}
[void][IO.Directory]::CreateDirectory((Join-Path $PSScriptRoot 'results'))
$results|ConvertTo-Json -Depth 4|Set-Content (Join-Path $PSScriptRoot 'results/profiles.json') -Encoding UTF8
$results|Format-Table -AutoSize -Wrap
if(@($results|Where-Object Result -ne PASS).Count){exit 1}
