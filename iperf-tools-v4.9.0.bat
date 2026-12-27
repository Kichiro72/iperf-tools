@echo off
setlocal DisableDelayedExpansion
set "IPERF_TOOL_VERSION=4.9.0"
title iperf3 tools v%IPERF_TOOL_VERSION%
set "IPERF_TOOL_FILE=%~f0"
set "IPERF_MODE=%~1"
set "IPERF_PORT=%~2"
powershell.exe -STA -NoLogo -NoProfile -Command "$source = [IO.File]::ReadAllText($env:IPERF_TOOL_FILE); $body = $source -split '(?m)^#!powershell\r?$', 2; if ($body.Count -ne 2) { exit 1 }; & ([scriptblock]::Create($body[1])); exit $LASTEXITCODE"
exit /b %errorlevel%
#!powershell
function Get-ToolLimits {
    if(!$script:ToolLimits){
        $script:ToolLimits=@{
            HistoryBytes=4194304; HistoryCount=100; HistoryOutputCharacters=16384; HistoryInputCharacters=2097152; HistoryReadBytes=16384; HistoryRangeBytes=16777216
            ProfilesBytes=262144; ProfilesCount=100; ProfileNameCharacters=64; ProfileOptionsCharacters=8192; ProfilesPageItems=4
            PreferencesBytes=4096; SettingsBytes=65536; ErrorTailBytes=65536; ResultCharacters=2097152
            EvictCharacters=65536; ReadCharacters=4096; PendingCharacters=8192
            KeyboardMilliseconds=50; SettingsMilliseconds=500; ReadWaitMilliseconds=25; NoticeMilliseconds=3000
            InfoTimeoutMilliseconds=10000; ExitTimeoutMilliseconds=3000; PreferenceLockMilliseconds=5000
            PortCandidates=100; BindRetries=3; ListenerProbeMilliseconds=500
            SettingsSaveRetryMilliseconds=1000; SettingsSaveRetryMaxMilliseconds=30000
            PanelMinWidth=24; PanelMaxWidth=72; PanelMargin=6; FooterMinWidth=56; DefaultPort=5201; MaxPort=65535
        }
    }
    return $script:ToolLimits
}

function Initialize-ConsoleOutput {
    if ($script:ConsoleOutputReady) { return }
    $script:ConsoleOutputReady = $true
    $script:UiNative = $false
    $script:UiVt = $false
    try {
    if (!('IperfTools.UnicodeOutput' -as [type])) {
        Add-Type -ErrorAction Stop -TypeDefinition @"
using System;
using System.Runtime.InteropServices;
namespace IperfTools {
    public static class UnicodeOutput {
        [StructLayout(LayoutKind.Explicit,CharSet=CharSet.Unicode,Size=20)] struct InputRecord {
            [FieldOffset(0)] public short type;
            [FieldOffset(4)] public int down;
            [FieldOffset(8)] public ushort repeat;
            [FieldOffset(10)] public ushort vk;
            [FieldOffset(14)] public char character;
        }
        public sealed class InputKey { public char Character; public int VirtualKeyCode; }
        [DllImport("kernel32.dll",CharSet=CharSet.Unicode,SetLastError=true)] static extern bool ReadConsoleInputW(IntPtr input,out InputRecord record,uint length,out uint read);
        static IntPtr inputHandle=IntPtr.Zero;
        static InputKey repeatedKey; static int repeats;
        public static InputKey ReadKey() {
            if(repeats>0){repeats--;return repeatedKey;}
            if(inputHandle==IntPtr.Zero){
                inputHandle=CreateFileW("CONIN$",0xC0000000,3,IntPtr.Zero,3,0,IntPtr.Zero);
                if(inputHandle==new IntPtr(-1)){inputHandle=IntPtr.Zero;throw new System.ComponentModel.Win32Exception(Marshal.GetLastWin32Error());}
            }
            while(true){
                InputRecord record;uint read;
                if(!ReadConsoleInputW(inputHandle,out record,1,out read))throw new System.ComponentModel.Win32Exception(Marshal.GetLastWin32Error());
                if(read==0 || record.type!=1 || record.down==0)continue;
                if(record.character==0 && record.vk!=8 && record.vk!=13 && record.vk!=27)continue;
                repeatedKey=new InputKey{Character=record.character,VirtualKeyCode=record.vk};
                repeats=Math.Max(0,(int)record.repeat-1);return repeatedKey;
            }
        }
        [StructLayout(LayoutKind.Sequential)] struct JobBasic { public long a,b; public uint flags; public UIntPtr min,max; public uint active; public UIntPtr affinity; public uint priority,scheduling; }
        [StructLayout(LayoutKind.Sequential)] struct JobIo { public ulong a,b,c,d,e,f; }
        [StructLayout(LayoutKind.Sequential)] struct JobLimits { public JobBasic basic; public JobIo io; public UIntPtr a,b,c,d; }
        [DllImport("kernel32.dll", CharSet=CharSet.Unicode, SetLastError=true)] static extern IntPtr CreateJobObjectW(IntPtr security, string name);
        [DllImport("kernel32.dll", SetLastError=true)] static extern bool SetInformationJobObject(IntPtr job, int type, ref JobLimits limits, uint length);
        [DllImport("kernel32.dll", SetLastError=true)] static extern bool AssignProcessToJobObject(IntPtr job, IntPtr process);
        [DllImport("kernel32.dll")] static extern bool CloseHandle(IntPtr h);
        public static IntPtr TrackProcess(IntPtr process) {
            IntPtr job=CreateJobObjectW(IntPtr.Zero,null);
            if(job==IntPtr.Zero) throw new System.ComponentModel.Win32Exception(Marshal.GetLastWin32Error());
            JobLimits limits=new JobLimits(); limits.basic.flags=0x2000;
            if(!SetInformationJobObject(job,9,ref limits,(uint)Marshal.SizeOf(typeof(JobLimits))) || !AssignProcessToJobObject(job,process)) {
                int error=Marshal.GetLastWin32Error(); CloseHandle(job); throw new System.ComponentModel.Win32Exception(error);
            }
            return job;
        }
        public static void ReleaseProcess(IntPtr job) { if(job!=IntPtr.Zero) CloseHandle(job); }
        [DllImport("kernel32.dll", CharSet=CharSet.Unicode)] static extern IntPtr CreateFileW(string name, uint access, uint share, IntPtr security, uint disposition, uint flags, IntPtr template);
        static IntPtr handle=IntPtr.Zero; static IntPtr Output() { if(handle==IntPtr.Zero) handle=CreateFileW("CONOUT$",0xC0000000,3,IntPtr.Zero,3,0,IntPtr.Zero); return handle; }
        [DllImport("kernel32.dll")] static extern bool GetConsoleMode(IntPtr h, out uint mode);
        [DllImport("kernel32.dll")] static extern bool SetConsoleMode(IntPtr h, uint mode);
        [DllImport("kernel32.dll", CharSet=CharSet.Unicode)] static extern bool WriteConsoleW(IntPtr h, string text, uint length, out uint written, IntPtr reserved);
        public static bool EnableColors() { uint mode; IntPtr h=Output(); return GetConsoleMode(h,out mode) && SetConsoleMode(h,mode|4); }
        public static bool Write(string text) { uint written; IntPtr h=Output(); uint mode; return GetConsoleMode(h,out mode) && WriteConsoleW(h,text,(uint)text.Length,out written,IntPtr.Zero) && written==text.Length; }
    }
}
"@
    }
    $script:UiNative = $true
    $script:UiVt = [IperfTools.UnicodeOutput]::EnableColors()
    } catch { $script:UiNative = $false; $script:UiVt = $false }
}

function Get-ColorCode([string]$hex,[switch]$Background) {
    $channel=if($Background){48}else{38}
    return ('{0}[{1};2;{2};{3};{4}m' -f [char]27,$channel,[Convert]::ToInt32($hex.Substring(0,2),16),[Convert]::ToInt32($hex.Substring(2,2),16),[Convert]::ToInt32($hex.Substring(4,2),16))
}

# Native UTF-16 output avoids the cached OEM writer used by Windows PowerShell 5.1.
function Write-UiText {
    param([object]$Object='', [switch]$NoNewline, [ValidateSet('normal','accent','muted','success')][string]$Role='normal')
    if($null -ne $script:UiCapture){$null=$script:UiCapture.Append([string]$Object);if(!$NoNewline){$null=$script:UiCapture.AppendLine()};return}
    $text=[string]$Object
    if(!$NoNewline){$text += [Environment]::NewLine}
    try {
        Initialize-ConsoleOutput
        if($script:UiVt -and $script:UiCodes){$text=$script:UiCodes[$Role]+$text+$script:UiCodes.normal}
        if($script:UiNative -and [IperfTools.UnicodeOutput]::Write($text)){return}
    }catch{}
    $plain=([string]$Object).Replace('╭','+').Replace('╮','+').Replace('╰','+').Replace('╯','+').Replace('─','-').Replace('│','|').Replace('▸','>')
    Microsoft.PowerShell.Utility\Write-Host -Object $plain -NoNewline:$NoNewline
}

function Clear-UiScreen {
    $script:MenuChoices=@()
    try { Clear-Host } catch {}
    Initialize-ConsoleOutput
    if($script:UiNative -and $script:UiVt -and $script:Palette){
        try { [void][IperfTools.UnicodeOutput]::Write($script:UiCodes.normal+[char]27+'[2J'+[char]27+'[H') }
        catch { $script:UiNative=$false; $script:UiVt=$false }
    }
}
function Get-PanelWidth {
    $limits=Get-ToolLimits
    try{return [Math]::Max($limits.PanelMinWidth,[Math]::Min($limits.PanelMaxWidth,$Host.UI.RawUI.WindowSize.Width-$limits.PanelMargin))}catch{return 64}
}

function Write-UiPanel([string]$title,[object[]]$rows) {
    $width=Get-PanelWidth
    $caption=if($title){' '+$title+' '}else{''}
    if($caption.Length -gt $width-2){$caption=$caption.Substring(0,$width-2)}
    Write-UiText ('  ╭─'+$caption+('─'*($width-1-$caption.Length))+'╮') -Role accent
    foreach($row in $rows){
        $text=if($row -is [string]){$row}else{[string]$row.Text}
        $role=if($row -is [string] -or !$row.Role){'normal'}else{$row.Role}
        $text=$text.Trim()
        $action=$null
        if($role -ne 'muted' -and $text -match '^([1-9])\.\s'){$action=[int]$Matches[1]}
        if($null -ne $action){$script:MenuChoices += $action}
        if($row -isnot [string] -and $row.Clip){
            $text=$text -replace '\s+',' '
            if($text.Length -gt $width-2){$text=$text.Substring(0,$width-5)+'...'}
        }
        $leftPadding=0
        if($row -isnot [string] -and $row.Align -eq 'right'){
            $leftPadding=[Math]::Max(0,$width-2-$text.Length)
            $text=(' '*$leftPadding)+$text
        }
        $suffixStart=$text.Length
        if($row -isnot [string] -and $row.Suffix){$text += ' ('+[string]$row.Suffix+')'}
        $offset=0
        do{
            $length=[Math]::Min($width-2,$text.Length)
            $line=$text.Substring(0,$length);$text=$text.Substring($length)
            $primaryLength=[Math]::Min($length,[Math]::Max(0,$suffixStart-$offset))
            $primary=$line.Substring(0,$primaryLength)
            Write-UiText '  │ ' -NoNewline -Role accent
            if($role -eq 'normal' -and $primary -match '^(\d+\.)(.*)$'){
                Write-UiText $Matches[1] -NoNewline -Role accent
                Write-UiText $Matches[2] -NoNewline
            }else{Write-UiText $primary -NoNewline -Role $role}
            if($primaryLength -lt $length){Write-UiText $line.Substring($primaryLength) -NoNewline -Role muted}
            Write-UiText (' '*($width-2-$length)) -NoNewline
            Write-UiText ' │' -Role accent
            $offset += $length
        }while($text.Length)
    }
    Write-UiText ('  ╰'+('─'*$width)+'╯') -Role accent
}

function Write-MenuFooter {
    $width=Get-PanelWidth
    $profiles=(Get-Text 'ProfilesSectionItem').Trim()
    $history=(Get-Text 'HistorySectionItem').Trim()
    $options=(Get-Text 'OptionsSectionItem').Trim()
    $left=$profiles+' '+$history+' '+$options
    $right=(Get-Text 'ExitHint').Trim()
    $leftWidth=[Math]::Max([int][Math]::Floor(($width-4)/2),$left.Length+2)
    $rightWidth=$width-4-$leftWidth
    if($width -lt (Get-ToolLimits).FooterMinWidth -or $left.Length -gt $leftWidth-2 -or $right.Length -gt $rightWidth-2){
        $historyRole=if($script:HistoryEnabled){'normal'}else{'muted'}
        Write-UiPanel (Get-Text 'MenuSectionTitle') @($profiles,[pscustomobject]@{Text=$history;Role=$historyRole},$options)
        if($script:MenuChoices -notcontains 8){$script:MenuChoices+=8}
        Write-UiText ''
        Write-UiPanel (Get-Text 'ControlsTitle') @([pscustomobject]@{Text=$right;Role='muted'})
        return
    }
    $script:MenuChoices += 7,8,9
    $leftTitle=' '+(Get-Text 'MenuSectionTitle')+' '
    $rightTitle=' '+(Get-Text 'ControlsTitle')+' '
    $leftTop='╭─'+$leftTitle+('─'*($leftWidth-1-$leftTitle.Length))+'╮'
    $rightTop='╭─'+$rightTitle+('─'*($rightWidth-1-$rightTitle.Length))+'╮'
    Write-UiText ('  '+$leftTop+'  '+$rightTop) -Role accent
    Write-UiText '  │ ' -NoNewline -Role accent
    foreach($item in @($profiles,$history,$options)){
        if($item -ne $profiles){Write-UiText ' ' -NoNewline}
        if($item -eq $history -and !$script:HistoryEnabled){
            Write-UiText $item -NoNewline -Role muted
        }elseif($item -match '^(\d+\.)(.*)$'){
            Write-UiText $Matches[1] -NoNewline -Role accent
            Write-UiText $Matches[2] -NoNewline
        }else{Write-UiText $item -NoNewline}
    }
    Write-UiText (' '*($leftWidth-2-$left.Length)) -NoNewline
    Write-UiText ' │  │ ' -NoNewline -Role accent
    Write-UiText $right.PadRight($rightWidth-2) -NoNewline -Role muted
    Write-UiText ' │' -Role accent
    Write-UiText ('  ╰'+('─'*$leftWidth)+'╯  ╰'+('─'*$rightWidth)+'╯') -Role accent
}

function Initialize-Messages {
    if ($script:Messages) { return }
    $script:Messages = @{
        PressAnyKey = @{ ru = '  Для продолжения нажмите любую клавишу . . .'; en = '  Press any key to continue . . .' }
        PortError = @{ ru = 'Введите порт от 1 до 65535.'; en = 'Enter a port from 1 to 65535.' }
        AddressError = @{ ru = 'Введите имя сервера или IP-адрес. IPv6 указывайте без скобок.'; en = 'Enter a server name or IP address. Enter IPv6 without brackets.' }
        UnclosedQuote = @{ ru = 'Закройте двойные кавычки.'; en = 'Close the double quotes.' }
        ModePortInMenu = @{ ru = 'Режим и порт задаются через меню. Уберите {0}.'; en = 'Choose the mode and port in the menu. Remove {0}.' }
        DaemonUnavailable = @{ ru = 'Фоновый режим -D/--daemon недоступен: сервер должен оставаться под управлением этого окна.'; en = 'Background mode -D/--daemon is unavailable: keep the server under control of this window.' }
        SeparateShortFlags = @{ ru = 'Указывайте короткие флаги отдельно, например -V -4 вместо -V4. Уберите {0}.'; en = 'Enter short flags separately, for example -V -4 instead of -V4. Remove {0}.' }
        PortOccupied = @{ ru = '  TCP-порт {0} занят или зарезервирован.'; en = '  TCP port {0} is in use or reserved.' }
        ProcessNameUnavailable = @{ ru = 'Имя недоступно'; en = 'Name unavailable' }
        PortOwnerUnavailable = @{ ru = '  Не удалось определить процесс для этого порта.'; en = '  Could not identify the process using this port.' }
        IpVersionConflict = @{ ru = 'Выберите один режим IP, -4 или -6.'; en = 'Choose one IP version: -4 or -6.' }
        BindAddressRequired = @{ ru = 'Укажите адрес после -B или --bind.'; en = 'Enter an address after -B or --bind.' }
        BindVersionMismatch = @{ ru = 'Адрес {0} несовместим с выбранной версией IP.'; en = 'Address {0} is incompatible with the selected IP version.' }
        NumericBindRequired = @{ ru = 'Для проверки порта нужен IP-адрес. Указано {0}.'; en = 'An IP address is required to check the port. Received {0}.' }
        NoAlternativePort = @{ ru = '  Среди следующих {0} портов свободный не найден. Введите порт вручную.'; en = '  No free port found among the next {0} ports. Enter a port manually.' }
        AlternativePortPrompt = @{ ru = '  ▸ Другой порт (Enter — {0}, Esc — отмена)'; en = '  ▸ Alternative port (Enter: {0}, Esc: cancel)' }
        ManualPortPrompt = @{ ru = '  ▸ Другой порт (1–65535, Esc — отмена)'; en = '  ▸ Alternative port (1-65535, Esc: cancel)' }
        PortOrEscape = @{ ru = 'Введите номер порта или нажмите Esc.'; en = 'Enter a port number or press Esc.' }
        PortChoiceError = @{ ru = '  [ОШИБКА] {0}'; en = '  [ERROR] {0}' }
        DurationOption = @{ ru = 'Длительность теста, секунд'; en = 'Test duration, seconds' }
        StreamsOption = @{ ru = 'Число параллельных потоков'; en = 'Number of parallel streams' }
        ReverseOption = @{ ru = 'Обратное направление, от сервера к клиенту'; en = 'Reverse direction, from server to client' }
        BidirOption = @{ ru = 'Передача в обе стороны одновременно'; en = 'Send in both directions simultaneously' }
        UdpOption = @{ ru = 'Передавать данные по UDP'; en = 'Use UDP' }
        BitrateOption = @{ ru = 'Скорость на поток, бит/с (100M, 1G, 0 без лимита)'; en = 'Bit rate per stream (100M, 1G, 0 for unlimited)' }
        SocketBufferOption = @{ ru = 'Размер буфера сокета (256K, 1M)'; en = 'Socket buffer size (256K, 1M)' }
        OmitOption = @{ ru = 'Пропустить первые секунды в статистике'; en = 'Omit initial seconds from statistics' }
        NoDelayOption = @{ ru = 'TCP без задержки Нейгла'; en = 'Disable the TCP Nagle algorithm' }
        ServerOutputOption = @{ ru = 'Получить также результаты сервера'; en = 'Include server output' }
        OneClientOption = @{ ru = 'Завершить сервер после одного клиента'; en = 'Exit the server after one client' }
        IdleTimeoutOption = @{ ru = 'Простой до перезапуска, с -1 до выхода (сек.)'; en = 'Idle timeout; with -1, exit after timeout (seconds)' }
        MaxDurationOption = @{ ru = 'Максимальная длительность теста, секунд'; en = 'Maximum test duration, seconds' }
        ReportIntervalOption = @{ ru = 'Интервал отчётов, секунд (0 только итог)'; en = 'Report interval, seconds (0 for final result only)' }
        BindOption = @{ ru = 'Привязка к локальному IP-адресу'; en = 'Bind to a local IP address' }
        Ipv4Option = @{ ru = 'Только IPv4'; en = 'IPv4 only' }
        Ipv6Option = @{ ru = 'Только IPv6'; en = 'IPv6 only' }
        JsonOption = @{ ru = 'Результаты в формате JSON'; en = 'JSON output' }
        TimestampsOption = @{ ru = 'Добавлять время к строкам отчёта'; en = 'Add timestamps to report lines' }
        ClientOptionsTitle = @{ ru = 'ПАРАМЕТРЫ КЛИЕНТА'; en = 'CLIENT OPTIONS' }
        ServerOptionsTitle = @{ ru = 'ПАРАМЕТРЫ СЕРВЕРА'; en = 'SERVER OPTIONS' }
        SelectedOptions = @{ ru = '  Выбрано: {0}'; en = '  Selected: {0}' }
        DefaultOptions = @{ ru = '  Параметры по умолчанию'; en = '  Default options' }
        PickerControls = @{ ru = '  Номер — добавить или убрать. Enter — применить. 0 — очистить.'; en = '  Number: toggle an option. Enter: apply. 0: clear.' }
        PickerHelp = @{ ru = '  ? — полная справка iperf3. [Esc] — вернуться к ручному вводу.'; en = '  ?: full iperf3 help. Esc: return to manual input.' }
        ChoicePrompt = @{ ru = '  ▸ Ваш выбор'; en = '  ▸ Your choice' }
        PickerNumberError = @{ ru = 'Введите номер из списка.'; en = 'Enter a number from the list.' }
        OptionValuePrompt = @{ ru = '  ▸ {0} (Enter = {1}, Esc — отмена)'; en = '  ▸ {0} (Enter: {1}, Esc: cancel)' }
        OptionValueError = @{ ru = 'Проверьте значение {0}. Пример ввода — {1}.'; en = 'Check the value for {0}. Example: {1}.' }
        CurrentOptions = @{ ru = '  Текущие параметры: {0}'; en = '  Current options: {0}' }
        DefaultValue = @{ ru = 'по умолчанию'; en = 'default' }
        EditOptionsPrompt = @{ ru = '  ▸ Параметры: Enter — оставить, - — очистить, ? — список, Esc — назад'; en = '  ▸ Options: Enter: keep, -: clear, ?: list, Esc: back' }
        ManualOptionsPrompt = @{ ru = '  ▸ Параметры вручную: ? — список, Enter — пропустить, Esc — назад'; en = '  ▸ Manual options: ?: list, Enter: skip, Esc: back' }
        ManualOptionsError = @{ ru = '  [ОШИБКА] {0}'; en = '  [ERROR] {0}' }
        ClientNavigationHint = @{ ru = '  Esc — предыдущее поле; из адреса — назад.'; en = '  Esc: previous field; from the address field: go back.' }
        ServerAddressPrompt = @{ ru = '  ▸ Адрес сервера{0}'; en = '  ▸ Server address{0}' }
        ServerPortPrompt = @{ ru = '  ▸ Порт сервера (Enter — {0})'; en = '  ▸ Server port (Enter: {0})' }
        ClientFormError = @{ ru = '  [ОШИБКА] {0}'; en = '  [ERROR] {0}' }
        BitsUnit = @{ ru = 'бит/с'; en = 'bit/s' }
        KbitsUnit = @{ ru = 'Кбит/с'; en = 'Kbit/s' }
        MbitsUnit = @{ ru = 'Мбит/с'; en = 'Mbit/s' }
        GbitsUnit = @{ ru = 'Гбит/с'; en = 'Gbit/s' }
        TbitsUnit = @{ ru = 'Тбит/с'; en = 'Tbit/s' }
        PbitsUnit = @{ ru = 'Пбит/с'; en = 'Pbit/s' }
        BytesUnit = @{ ru = 'байт'; en = 'bytes' }
        KibUnit = @{ ru = 'КиБ'; en = 'KiB' }
        MibUnit = @{ ru = 'МиБ'; en = 'MiB' }
        GibUnit = @{ ru = 'ГиБ'; en = 'GiB' }
        TibUnit = @{ ru = 'ТиБ'; en = 'TiB' }
        PibUnit = @{ ru = 'ПиБ'; en = 'PiB' }
        MeasurementLine = @{ ru = '  {0}: {1} | {2} | {3:0.##} с'; en = '  {0}: {1} | {2} | {3:0.##} s' }
        JitterValue = @{ ru = 'jitter {0:0.###} мс'; en = 'jitter {0:0.###} ms' }
        LossValue = @{ ru = 'потери {0:0.##} %'; en = 'loss {0:0.##} %' }
        ServerStoppedIdle = @{ ru = '  Сервер остановлен в ожидании подключения; активного измерения нет.'; en = '  Server stopped while waiting for a connection; no active measurement.' }
        InterruptedStatus = @{ ru = 'Прерван'; en = 'Interrupted' }
        CompletedStatus = @{ ru = 'Завершён'; en = 'Completed' }
        ErrorStatus = @{ ru = 'Ошибка, код {0}'; en = 'Error, exit code {0}' }
        SummaryTitle = @{ ru = '  ИТОГ ТЕСТА: {0}'; en = '  TEST SUMMARY: {0}' }
        IncompleteMeasurements = @{ ru = '  Данные неполные; приведены доступные измерения.'; en = '  Incomplete data; showing the available measurements.' }
        UnconfirmedServerJson = @{ ru = '  Текущее измерение JSON не подтверждено. Завершённые тесты доступны в журнале.'; en = '  Current JSON measurement is unconfirmed. Completed tests remain in the output log.' }
        JsonSpeedLabel = @{ ru = 'Скорость'; en = 'Speed' }
        JsonForwardLabel = @{ ru = 'Клиент -> сервер'; en = 'Client -> server' }
        JsonReverseLabel = @{ ru = 'Сервер -> клиент'; en = 'Server -> client' }
        NoDirectionData = @{ ru = '  {0}: нет итоговых данных'; en = '  {0}: no final data' }
        NoFinalStatistics = @{ ru = '  Итоговая статистика iperf ещё не сформирована.'; en = '  Final iperf statistics are not available yet.' }
        InvalidSummaryJson = @{ ru = '  JSON неполный или содержит диагностику; подробности в выводе выше.'; en = '  JSON is incomplete or includes diagnostics; see the full output above.' }
        ClientTxLabel = @{ ru = 'Клиент -> сервер'; en = 'Client -> server' }
        ServerRxLabel = @{ ru = 'Клиент -> сервер'; en = 'Client -> server' }
        ClientRxLabel = @{ ru = 'Сервер -> клиент'; en = 'Server -> client' }
        ServerTxLabel = @{ ru = 'Сервер -> клиент'; en = 'Server -> client' }
        TextSpeedLabel = @{ ru = 'Скорость'; en = 'Speed' }
        NoCurrentMeasurements = @{ ru = '  В текущем тесте ещё нет измерений.'; en = '  No measurements in the current test yet.' }
        ProcessNotStarted = @{ ru = 'Процесс не запустился.'; en = 'The process did not start.' }
        StartupTimeout = @{ ru = 'Нет ответа за 10 секунд.'; en = 'No response within 10 seconds.' }
        StartupExitError = @{ ru = 'Код {0}. {1} {2}'; en = 'Exit code {0}. {1} {2}' }
        EmptyStartupResponse = @{ ru = 'Пустой ответ. {0}'; en = 'Empty response. {0}' }
        ExecutableInfoError = @{ ru = 'Не удалось выполнить {0} для ''{1}''. Проверьте EXE и DLL рядом с ним. {2}'; en = 'Could not run {0} for ''{1}''. Check the EXE and adjacent DLLs. {2}' }
        BufferLimitError = @{ ru = 'Слишком маленький лимит буфера.'; en = 'The buffer limit is too small.' }
        SaveResultPrompt = @{ ru = '  [S] Сохранить результат    [Enter / Esc] Пропустить'; en = '  [S] Save result    [Enter / Esc] Skip' }
        InterruptedFileNotice = @{ ru = '[ТЕСТ ПРЕРВАН] Итоговая статистика и JSON могут быть неполными.
'; en = '[TEST INTERRUPTED] Final statistics and JSON may be incomplete.
' }
        TruncatedFileNotice = @{ ru = '[ВЫВОД СОКРАЩЁН] Сохранён конец вывода; JSON может быть неполным.
'; en = '[OUTPUT TRUNCATED] Only the end of the output is retained; JSON may be incomplete.
' }
        ResultSaved = @{ ru = '  Сохранено: {0}'; en = '  Saved: {0}' }
        SaveResultError = @{ ru = '  [ОШИБКА] Не удалось сохранить результат. {0}'; en = '  [ERROR] Could not save the result. {0}' }
        SaveResultRetry = @{ ru = '  [S] Повторить    [Enter / Esc] Пропустить'; en = '  [S] Retry    [Enter / Esc] Skip' }
        KeyboardUnsupported = @{ ru = 'Консоль не поддерживает чтение клавиш. Откройте BAT в Windows Terminal или cmd.exe. {0}'; en = 'This console does not support keyboard input. Open the BAT in Windows Terminal or cmd.exe. {0}' }
        StopTestHint = @{ ru = '  [Q] или [Esc]  Остановить iperf3'; en = '  [Q] or [Esc] Stop iperf3' }
        ExplicitLogNotice = @{ ru = '  Запись в указанный вами файл через --logfile.'; en = '  Writing to the file specified with --logfile.' }
        ProcessStartError = @{ ru = 'Не удалось запустить ''{0}''. Проверьте EXE и DLL. {1}'; en = 'Could not start ''{0}''. Check the EXE and DLLs. {1}' }
        IperfNotStarted = @{ ru = 'Не удалось запустить iperf3.'; en = 'Could not start iperf3.' }
        StoppingIperf = @{ ru = '  Остановка iperf3...'; en = '  Stopping iperf3...' }
        ProcessExitTimeout = @{ ru = 'Процесс iperf3 не завершился за 3 секунды.'; en = 'The iperf3 process did not exit within 3 seconds.' }
        IperfExitCode = @{ ru = '  Код завершения iperf3: {0}'; en = '  iperf3 exit code: {0}' }
        InterruptedNotice = @{ ru = '  [ТЕСТ ПРЕРВАН] Итоговая статистика и JSON могут быть неполными.'; en = '  [TEST INTERRUPTED] Final statistics and JSON may be incomplete.' }
        IncompleteExplicitLog = @{ ru = '  Файл --logfile также может содержать неполный результат.'; en = '  The --logfile file may also contain an incomplete result.' }
        TruncatedNotice = @{ ru = '  [ВЫВОД СОКРАЩЁН] Для сохранения доступен конец вывода (около 4 МиБ).'; en = '  [OUTPUT TRUNCATED] Only the end is available for saving (about 4 MiB).' }
        InterfaceAddressesError = @{ ru = 'Не удалось получить адреса интерфейсов. {0}'; en = 'Could not retrieve interface addresses. {0}' }
        ClientSettingsFormatError = @{ ru = 'Неверный формат client.json.'; en = 'Invalid client.json format.' }
        ClientSettingsReadError = @{ ru = 'Не удалось прочитать client.json. {0}'; en = 'Could not read client.json. {0}' }
        ClientSettingsSaveError = @{ ru = 'Не удалось сохранить client.json. {0}'; en = 'Could not save client.json. {0}' }
        SelectExecutableTitle = @{ ru = 'Выберите iperf3.exe'; en = 'Select iperf3.exe' }
        ExecutablePathReadError = @{ ru = 'Не удалось прочитать путь к iperf3. {0}'; en = 'Could not read the iperf3 path. {0}' }
        ExecutableNotFound = @{ ru = '  Не удалось найти iperf3.exe.'; en = '  Could not find iperf3.exe.' }
        ExecutableSearchHint = @{ ru = '  Укажите папку или полный путь к файлу. Скрипт запомнит выбор.'; en = '  Enter a folder or full file path. Your selection will be remembered.' }
        ExecutableSearchControls = @{ ru = '  [Enter] Выбрать файл    [Esc] Выход'; en = '  [Enter] Browse for file    [Esc] Exit' }
        ExecutablePathPrompt = @{ ru = '  ▸ Путь к iperf3'; en = '  ▸ Path to iperf3' }
        FileDialogError = @{ ru = '  Не удалось открыть окно выбора. Введите путь вручную.'; en = '  Could not open the file dialog. Enter the path manually.' }
        ExecutablePathInvalid = @{ ru = '  По этому пути нет файла iperf3.exe. Проверьте путь.'; en = '  No iperf3.exe at this path. Check the path.' }
        ExecutablePathSessionOnly = @{ ru = 'Путь доступен только на время этого запуска. {0}'; en = 'The path is available only for this session. {0}' }
        StartupError = @{ ru = '  [ОШИБКА] {0}'; en = '  [ERROR] {0}' }
        PortCheckError = @{ ru = '  Проверка порта недоступна. {0}'; en = '  Port check unavailable. {0}' }
        PortCheckFallback = @{ ru = '  [Enter] Запустить iperf3 с исходным портом    [Esc] Отмена'; en = '  [Enter] Start iperf3 on the original port    [Esc] Cancel' }
        PortCheckChoice = @{ ru = '  ▸ Ваш выбор'; en = '  ▸ Your choice' }
        HostNameLabel = @{ ru = '  Имя хоста:  {0}'; en = '  Host name:  {0}' }
        PortLabel = @{ ru = '  Порт:       {0}'; en = '  Port:       {0}' }
        ServerArgumentsLabel = @{ ru = '  Параметры:  {0}'; en = '  Options:    {0}' }
        ServerTestError = @{ ru = '  [ОШИБКА] {0}'; en = '  [ERROR] {0}' }
        NewClientMenu = @{ ru = '   1. Клиент — новый тест'; en = '   1. Client - new test' }
        ServerMenu = @{ ru = '   2. Сервер'; en = '   2. Server' }
        RepeatClientMenu = @{ ru = '   3. Повторить клиент ({0})'; en = '   3. Repeat client ({0})' }
        EditClientMenu = @{ ru = '   4. Изменить последний тест'; en = '   4. Edit last test' }
        RepeatUnavailable = @{ ru = '   3. Повторить клиент — нет сохранённого теста'; en = '   3. Repeat client - no saved test' }
        EditUnavailable = @{ ru = '   4. Изменить последний тест — нет сохранённого теста'; en = '   4. Edit last test - no saved test' }
        ExitHint = @{ ru = '   [Q] или [Esc]  Выход'; en = '   [Q] or [Esc] Exit' }
        MainChoicePrompt = @{ ru = '  ▸ Ваш выбор'; en = '  ▸ Your choice' }
        UnavailableMenuItem = @{ ru = '  [ОШИБКА] Выберите доступный пункт меню.'; en = '  [ERROR] Choose an available menu item.' }
        ServerSetupPortPrompt = @{ ru = '  ▸ Порт сервера (Enter — {0}, Esc — меню)'; en = '  ▸ Server port (Enter: {0}, Esc: menu)' }
        ServerSetupPortError = @{ ru = '  [ОШИБКА] {0}'; en = '  [ERROR] {0}' }
        ConnectingTo = @{ ru = '  Подключение к {0} ...'; en = '  Connecting to {0} ...' }
        ClientArgumentsLabel = @{ ru = '  Параметры: {0}'; en = '  Options: {0}' }
        MainActionError = @{ ru = '  [ОШИБКА] {0}'; en = '  [ERROR] {0}' }
        ClientWindowOpen = @{ru='Окно клиента уже открыто. Закройте его перед следующим запуском.'; en='The client window is already open. Close it before starting another test.'}
        JobObjectWarning = @{ru='  [ПРЕДУПРЕЖДЕНИЕ] Job Object недоступен: {0}'; en='  [WARNING] Job Object unavailable: {0}'}
        JobObjectFallback = @{ru='  Тест продолжится без защиты при аварийном завершении окна. Для остановки используйте Q или Esc.'; en='  The test will continue without crash cleanup. Use Q or Esc to stop it.'}
        NativeProtectionUnavailable = @{ru='встроенный C# недоступен'; en='the native C# helper is unavailable'}
        SummaryFailed = @{ru='  Не удалось построить сводку: {0}. Исходный результат доступен для сохранения.'; en='  Could not build the summary: {0}. The raw result can still be saved.'}
        UnusableExecutable = @{ru='  Не удалось использовать {0}: {1}'; en='  Could not use {0}: {1}'}
        BindRaceRetry = @{ru='  Порт оказался занят при запуске. Выберите другой порт или нажмите Esc.'; en='  The port became busy during startup. Choose another port or press Esc.'}
        BindRetriesExceeded = @{ru='  Повторные конфликты порта. Запустите сервер ещё раз с другим портом.'; en='  Repeated port conflicts. Start the server again with another port.'}
        ClientWindowOption = @{ru='4. Выводить клиент в отдельном окне: {0}'; en='4. Run client in a separate window: {0}'}
        ServerWindowOption = @{ru='5. Выводить сервер в новом окне: {0}'; en='5. Run server in a new window: {0}'}
        EnabledValue = @{ru='Включено'; en='On'}
        DisabledValue = @{ru='Выключено'; en='Off'}
        NoClientHistory = @{ru='Нет настроек клиента. Сначала выберите «Новый тест».'; en='No client settings yet. Choose New test first.'}
        NoServerHistory = @{ru='Нет настроек сервера. Сначала выберите «Новый сервер».'; en='No server settings yet. Choose New server first.'}
        KeepAddress = @{ru=' (Enter — {0})'; en=' (Enter: {0})'}
        PrefsRecovered = @{ru='Повреждённые настройки восстановлены. Резервная копия: {0}'; en='Damaged preferences were recovered. Backup: {0}'}
        ExecutablePathItem = @{ru='   3. Путь к iperf3'; en='   3. Path to iperf3'}
        ExecutableSettingsTitle = @{ru='ПУТЬ К IPERF3'; en='IPERF3 PATH'}
        CurrentExecutable = @{ru='  Текущий файл: {0}'; en='  Current executable: {0}'}
        ChangeExecutablePrompt = @{ru='  ▸ Файл или папка'; en='  ▸ File or folder'}
        PathBrowseHint = @{ru='   [Enter] Выбрать файл'; en='   [Enter] Browse for file'}
        ExecutableChanged = @{ru='  Путь изменён: {0}'; en='  Executable changed: {0}'}
        ExecutableChangeError = @{ru='Не удалось изменить путь. Текущий файл сохранён. {0}'; en='Could not change the path. Keeping the current executable. {0}'}
        TestModeLine = @{ru='  Режим: {0} · {1} · {2}'; en='  Mode: {0} · {1} · {2}'}
        AutomaticIp = @{ru='IP автоматически'; en='automatic IP'}
        BothDirections = @{ru='В обе стороны'; en='Bidirectional'}
        PortConflictTitle = @{ru='ПОРТ НЕДОСТУПЕН'; en='PORT UNAVAILABLE'}
        PortOwnerTitle = @{ru='ПРОЦЕССЫ И ПОДКЛЮЧЕНИЯ'; en='PROCESSES AND CONNECTIONS'}
        AcceptAlternativePort = @{ru='[Enter] Использовать порт {0}'; en='[Enter] Use port {0}'}
        EnterPortManually = @{ru='Введите другой порт от 1 до 65535'; en='Enter another port from 1 to 65535'}
        OtherPortInput = @{ru='  ▸ Другой порт'; en='  ▸ Alternative port'}
        ClientMenuTitle = @{ru='КЛИЕНТ'; en='CLIENT'}
        ServerMenuTitle = @{ru='СЕРВЕР'; en='SERVER'}
        ClientSectionItem = @{ru='1. Клиент'; en='1. Client'}
        ServerSectionItem = @{ru='2. Сервер'; en='2. Server'}
        ProfilesSectionItem = @{ru='7. Профили'; en='7. Profiles'}
        ProfilesTitle = @{ru='ПРОФИЛИ'; en='PROFILES'}
        NoProfiles = @{ru='Профилей пока нет. Сохраните параметры последнего запуска.'; en='No profiles yet. Save settings from your last run.'}
        ProfileNameError = @{ru='Введите имя от 1 до {0} символов без управляющих знаков.'; en='Enter a name of 1 to {0} characters without control characters.'}
        ProfilesFormatError = @{ru='Неверный формат profiles.json.'; en='Invalid profiles.json format.'}
        ProfilesDamagedNotice = @{ru='Пропущено повреждённых профилей: {0}. Исправные доступны для запуска. Изменения заблокированы; исходный profiles.json сохранён.'; en='Skipped damaged profiles: {0}. Valid profiles can be run. Changes are blocked; the original profiles.json is preserved.'}
        PreviousProfileTitle = @{ru='ПРЕЖНИЕ ПАРАМЕТРЫ'; en='PREVIOUS SETTINGS'}
        ReplacementProfileTitle = @{ru='НОВЫЕ ПАРАМЕТРЫ'; en='NEW SETTINGS'}
        ProfilesReadError = @{ru='Не удалось прочитать profiles.json. {0}'; en='Could not read profiles.json. {0}'}
        ProfilesLockError = @{ru='Профили заняты другим окном. Повторите действие.'; en='Profiles are busy in another window. Try again.'}
        ProfilesLimitError = @{ru='Достигнут предел количества или размера профилей.'; en='The profile count or storage size limit has been reached.'}
        ProfileChangedError = @{ru='Профиль изменён в другом окне. Откройте его заново.'; en='The profile changed in another window. Open it again.'}
        ProfileExistsError = @{ru='Профиль с таким именем уже существует.'; en='A profile with this name already exists.'}
        ProfileClientDetails = @{ru='{0} · {1}'; en='{0} · {1}'}
        ProfileServerDetails = @{ru='Порт {0} · {1}'; en='Port {0} · {1}'}
        ProfileNamePrompt = @{ru='  ▸ Имя профиля (Esc — назад)'; en='  ▸ Profile name (Esc: back)'}
        EditProfileNamePrompt = @{ru='  ▸ Имя профиля (Enter: {0}, Esc — назад)'; en='  ▸ Profile name (Enter: {0}, Esc: back)'}
        ConfirmProfileAction = @{ru='1. Подтвердить'; en='1. Confirm'}
        CancelProfileAction = @{ru='2. Отмена'; en='2. Cancel'}
        SaveProfileTitle = @{ru='СОХРАНИТЬ ПРОФИЛЬ'; en='SAVE PROFILE'}
        ProfileSettingsTitle = @{ru='ПАРАМЕТРЫ ПРОФИЛЯ'; en='PROFILE SETTINGS'}
        SaveProfileItem = @{ru='1. Сохранить текущие параметры'; en='1. Save current settings'}
        SaveProfileNamePrompt = @{ru='  ▸ Имя профиля (Enter — сохранить, Esc — отмена)'; en='  ▸ Profile name (Enter: save, Esc: cancel)'}
        ProfileSaveControls = @{ru='[Enter] Сохранить   [Esc] Отмена'; en='[Enter] Save   [Esc] Cancel'}
        EditBeforeSavingProfileItem = @{ru='2. Изменить параметры'; en='2. Edit settings'}
        SaveClientProfileItem = @{ru='1. Последний клиент'; en='1. Last client'}
        SaveServerProfileItem = @{ru='2. Последний сервер'; en='2. Last server'}
        ReplaceProfileQuestion = @{ru='Заменить профиль «{0}» последними параметрами?'; en='Replace profile "{0}" with the last settings?'}
        SaveProfileQuestion = @{ru='Сохранить изменения профиля «{0}»?'; en='Save changes to profile "{0}"?'}
        DeleteProfileQuestion = @{ru='Удалить профиль «{0}»?'; en='Delete profile "{0}"?'}
        ProfileSaved = @{ru='Профиль «{0}» сохранён.'; en='Profile "{0}" saved.'}
        ChooseProfileTitle = @{ru='ВЫБРАТЬ ПРОФИЛЬ'; en='CHOOSE PROFILE'}
        SaveLastProfileItem = @{ru='7. Сохранить последние параметры'; en='7. Save last settings'}
        ManageProfilesItem = @{ru='8. Управление профилями'; en='8. Manage profiles'}
        ProfileLaunchHint = @{ru='[Номер] Запустить профиль'; en='[Number] Run profile'}
        ProfilePageHint = @{ru='[← / →] Страница {0} из {1}'; en='[← / →] Page {0} of {1}'}
        ProfileActionError = @{ru='Не удалось выполнить действие. {0}'; en='Could not complete the action. {0}'}
        ManageProfilesTitle = @{ru='УПРАВЛЕНИЕ ПРОФИЛЯМИ'; en='MANAGE PROFILES'}
        EditProfileItem = @{ru='1. Изменить параметры'; en='1. Edit settings'}
        RenameProfileItem = @{ru='2. Переименовать'; en='2. Rename'}
        DeleteProfileItem = @{ru='3. Удалить'; en='3. Delete'}
        EditProfileTitle = @{ru='ПРОФИЛЬ: {0}'; en='PROFILE: {0}'}
        RenameProfileTitle = @{ru='ПЕРЕИМЕНОВАТЬ ПРОФИЛЬ'; en='RENAME PROFILE'}
        ProfileRenamed = @{ru='Профиль переименован: {0}.'; en='Profile renamed: {0}.'}
        ProfileDeleted = @{ru='Профиль «{0}» удалён.'; en='Profile "{0}" deleted.'}
        SaveAsProfileHint = @{ru='  [P] Сохранить как профиль'; en='  [P] Save as profile'}
        FinishTestPrompt = @{ru='  [Enter / Esc] Закрыть тест'; en='  [Enter / Esc] Close test'}
        HistorySectionItem = @{ru='8. История';en='8. History'}
        HistoryOption = @{ru='6. История тестов: {0}';en='6. Test history: {0}'}
        HistoryDisabled = @{ru='История выключена. Включите её в опциях: 9 → 6.';en='History is off. Enable it in Options: 9 -> 6.'}
        HistoryTitle = @{ru='ИСТОРИЯ ТЕСТОВ';en='TEST HISTORY'}
        HistoryEmpty = @{ru='Измерений пока нет.';en='No measurements yet.'}
        HistoryFormatError = @{ru='Неверный формат history.json. Исходный файл сохранён.';en='Invalid history.json format. The original file is preserved.'}
        HistoryReadError = @{ru='Не удалось прочитать историю. {0}';en='Could not read history. {0}'}
        HistoryDamagedNotice = @{ru='Пропущено повреждённых записей: {0}. Исправные доступны. Новые записи заблокированы; исходный history.json сохранён.';en='Skipped damaged entries: {0}. Valid entries remain available. New writes are blocked; the original history.json is preserved.'}
        HistoryWriteError = @{ru='Не удалось записать историю. Тест продолжается. {0}';en='Could not save history. The test continues. {0}'}
        HistoryBusy = @{ru='История занята другим окном.';en='History is busy in another window.'}
        HistoryExcerptNotice = @{ru='История хранит только сокращённый фрагмент вывода.';en='History retains only an output excerpt.'}
        HistoryLogPath = @{ru='  Файл результата: {0}';en='  Result file: {0}'}
        HistoryRepeat = @{ru='1. Повторить запуск';en='1. Repeat test'}
        HistorySaveProfile = @{ru='2. Сохранить как профиль';en='2. Save as profile'}
        HistoryOpenLog = @{ru='3. Посмотреть результат';en='3. View result'}
        HistoryLogMissing = @{ru='Файл результата недоступен. Показан фрагмент из истории.';en='The result file is unavailable. Showing the excerpt from history.'}
        HistoryOpenLogTitle = @{ru='РЕЗУЛЬТАТ ТЕСТА';en='TEST RESULT'}
        ResultExcerptNotice = @{ru='Показан конец результата выбранного измерения.';en='Showing the end of the selected measurement.'}
        HistoryOwnExcerpt = @{ru='Показан сохранённый фрагмент выбранного измерения.';en='Showing the retained excerpt of the selected measurement.'}
        HistoryLogReadFailed = @{ru='Не удалось прочитать файл результата для истории: {0}';en='Could not read the result file for history: {0}'}
        OptionsSectionItem = @{ru='9. Опции'; en='9. Options'}
        NewClientAction = @{ru='1. Новый тест'; en='1. New test'}
        RepeatClientAction = @{ru='2. Повторить последний тест'; en='2. Repeat last test'}
        EditClientAction = @{ru='3. Изменить последний тест'; en='3. Edit last test'}
        NewServerAction = @{ru='4. Новый сервер'; en='4. New server'}
        RepeatServerAction = @{ru='5. Повторить последний сервер'; en='5. Repeat last server'}
        EditServerAction = @{ru='6. Изменить последний сервер'; en='6. Edit last server'}
        NoSavedRole = @{ru='Сохранённых настроек пока нет'; en='No saved settings yet'}
        LastClientDetails = @{ru='Последний: {0}'; en='Last: {0}'}
        LastServerDetails = @{ru='Последний порт: {0}'; en='Last port: {0}'}
        LastRoleOptions = @{ru='Параметры: {0}'; en='Options: {0}'}
        LastSettingsTitle = @{ru='ПОСЛЕДНИЙ ЗАПУСК'; en='LAST RUN'}
        ServerNavigationHint = @{ru='  Esc — предыдущее поле; из порта — назад.'; en='  Esc: previous field; from the port field: go back.'}
        ServerSettingsFormatError = @{ru='Неверный формат server.json.'; en='Invalid server.json format.'}
        ServerSettingsReadError = @{ru='Не удалось прочитать server.json. {0}'; en='Could not read server.json. {0}'}
        ServerSettingsSaveError = @{ru='Не удалось сохранить server.json. {0}'; en='Could not save server.json. {0}'}
        MainMenuTitle = @{ru='ГЛАВНОЕ МЕНЮ'; en='MAIN MENU'}
        MenuSectionTitle = @{ru='МЕНЮ'; en='MENU'}
        ControlsTitle = @{ru='УПРАВЛЕНИЕ'; en='CONTROLS'}
        CurrentFileTitle = @{ru='ТЕКУЩИЙ ФАЙЛ'; en='CURRENT EXECUTABLE'}
        CancelHint = @{ru='   [Esc] Отмена'; en='   [Esc] Cancel'}
        OptionsMenu = @{ru='   5. Опции'; en='   5. Options'}
        OptionsTitle = @{ru='ОПЦИИ'; en='OPTIONS'}
        LanguageItem = @{ru='   1. Язык: {0}'; en='   1. Language: {0}'}
        ThemeItem = @{ru='   2. Оформление: {0}'; en='   2. Appearance: {0}'}
        BackHint = @{ru='   [Esc] Назад'; en='   [Esc] Back'}
        ThemeTitle = @{ru='ОФОРМЛЕНИЕ'; en='APPEARANCE'}
        ThemeClassic = @{ru='Dracula'; en='Dracula'}
        ThemeDark = @{ru='Nord'; en='Nord'}
        ThemeLight = @{ru='GitHub Light'; en='GitHub Light'}
        InvalidChoice = @{ru='Выберите номер из списка.'; en='Choose a number from the list.'}
        PrefsReadError = @{ru='Не удалось прочитать preferences.json. {0}'; en='Could not read preferences.json. {0}'}
        PrefsFormatError = @{ru='Неверный формат preferences.json.'; en='Invalid preferences.json format.'}
        PrefsSaveError = @{ru='Выбор действует в текущем сеансе, но его не удалось сохранить. {0}'; en='The selection applies to this session but could not be saved. {0}'}
        PrefsLockError = @{ru='Настройки заняты другим окном. Повторите выбор.'; en='Preferences are busy in another window. Try again.'}
    }
}

function Get-Text([string]$key, [object[]]$values = @()) {
    Initialize-Messages
    if (!$script:Messages.ContainsKey($key)) { throw "Unknown UI message: $key" }
    $language = if ($script:UiLanguage -in 'ru','en') { $script:UiLanguage } else { 'ru' }
    $template = $script:Messages[$key][$language]
    if ($values.Count) { return [string]::Format((Get-UiCulture), $template, $values) }
    return $template
}

function Get-UiCulture {
    $name = if ($script:UiLanguage -eq 'en') { 'en-US' } else { 'ru-RU' }
    return [Globalization.CultureInfo]::GetCultureInfo($name)
}

function Set-UiLanguage([ValidateSet('ru','en')][string]$language) {
    $script:UiLanguage = $language
    $env:IPERF_TOOL_LANG = $language
    [Threading.Thread]::CurrentThread.CurrentCulture = Get-UiCulture
}

function Set-UiTheme([ValidateSet('classic','dark','light')][string]$theme) {
    $script:Palette=switch($theme){
        'classic' {@{background='282A36';normal='F8F8F2';accent='BD93F9';muted='929BC0';success='50FA7B'}}
        'dark' {@{background='2E3440';normal='ECEFF4';accent='88C0D0';muted='9BA7BA';success='A3BE8C'}}
        'light' {@{background='FFFFFF';normal='24292F';accent='0969DA';muted='57606A';success='1A7F37'}}
    }
    $backgroundCode=Get-ColorCode $script:Palette.background -Background
    $script:UiCodes=@{}
    foreach($role in @('normal','accent','muted','success')){
        $script:UiCodes[$role]=(Get-ColorCode $script:Palette[$role])+$backgroundCode
    }
    $Host.UI.RawUI.BackgroundColor=if($theme -eq 'light'){'White'}else{'Black'}
    $Host.UI.RawUI.ForegroundColor=if($theme -eq 'light'){'Black'}else{'Gray'}
    $script:UiTheme=$theme
    $env:IPERF_TOOL_THEME=$theme
    Initialize-ConsoleOutput
}
function Read-UiPreferences {
    $path = Join-Path $root 'preferences.json'
    $result = [pscustomobject]@{language=$null; theme='dark';clientWindow=$true;serverWindow=$true;historyEnabled=$false}
    if (![IO.File]::Exists($path)) { return $result }
    if ((Get-Item -LiteralPath $path).Length -gt (Get-ToolLimits).PreferencesBytes) { throw [IO.InvalidDataException]::new((Get-Text 'PrefsFormatError')) }
    $json = [IO.File]::ReadAllText($path).Trim()
    if (!$json.StartsWith('{')) { throw [IO.InvalidDataException]::new((Get-Text 'PrefsFormatError')) }
    try { $saved = $json | ConvertFrom-Json }
    catch { throw [IO.InvalidDataException]::new((Get-Text 'PrefsFormatError'), $_.Exception) }
    if ((!([object]::ReferenceEquals($null,$saved.language)) -and
         ($saved.language -isnot [string] -or $saved.language -cnotin 'ru','en')) -or
        (!([object]::ReferenceEquals($null,$saved.theme)) -and
         ($saved.theme -isnot [string] -or $saved.theme -cnotin 'classic','dark','light'))) {
        throw [IO.InvalidDataException]::new((Get-Text 'PrefsFormatError'))
    }
    if ($null -ne $saved.language) { $result.language = [string]$saved.language }
    if ($null -ne $saved.theme) { $result.theme = [string]$saved.theme }
    foreach($field in @('clientWindow','serverWindow','historyEnabled')){
        if($null -ne $saved.$field){
            if($saved.$field -isnot [bool]){throw [IO.InvalidDataException]::new((Get-Text 'PrefsFormatError'))}
            $result.$field=$saved.$field
        }
    }
    return $result
}

function Save-UiPreference([ValidateSet('language','theme','clientWindow','serverWindow','historyEnabled')][string]$name, [object]$value) {
    if (($name -eq 'language' -and $value -cnotin 'ru','en') -or
        ($name -eq 'theme' -and $value -cnotin 'classic','dark','light') -or
        ($name -in 'clientWindow','serverWindow','historyEnabled' -and $value -isnot [bool])) { throw [IO.InvalidDataException]::new((Get-Text 'PrefsFormatError')) }
    $mutex = [Threading.Mutex]::new($false, 'Local\iperf-tools-preferences')
    $owned = $false
    $tmp = $null
    try {
        try { $owned = $mutex.WaitOne((Get-ToolLimits).PreferenceLockMilliseconds) } catch [Threading.AbandonedMutexException] { $owned = $true }
        if (!$owned) { throw (Get-Text 'PrefsLockError') }
        $script:RecoveredPreferencesBackup = $null
        $recover = $false
        try { $saved = Read-UiPreferences }
        catch [IO.InvalidDataException] {
            $recover = $true
            $language = if ($script:UiLanguage -cin 'ru','en') { $script:UiLanguage } else { $null }
            $theme = if ($script:UiTheme -cin 'classic','dark','light') { $script:UiTheme } else { 'dark' }
            $saved = [pscustomobject]@{language=$language;theme=$theme;clientWindow=($script:ClientSeparateWindow -ne $false);serverWindow=($script:ServerSeparateWindow -ne $false);historyEnabled=($script:HistoryEnabled -eq $true)}
        }
        $saved.$name = $value
        [void][IO.Directory]::CreateDirectory($root)
        $path = Join-Path $root 'preferences.json'
        $tmp = Join-Path $root ([guid]::NewGuid().ToString('N') + '.tmp')
        [IO.File]::WriteAllText($tmp, ($saved | ConvertTo-Json))
        if ([IO.File]::Exists($path)) {
            $backup = if ($recover) { $path + '.corrupt-' + (Get-Date -Format 'yyyyMMdd-HHmmss') + '-' + [guid]::NewGuid().ToString('N') + '.bak' } else { [Management.Automation.Language.NullString]::Value }
            [IO.File]::Replace($tmp, $path, $backup)
            if ($recover) { $script:RecoveredPreferencesBackup = $backup }
        }
        else { [IO.File]::Move($tmp, $path) }
    } finally {
        try { if ($tmp -and [IO.File]::Exists($tmp)) { [IO.File]::Delete($tmp) } }
        finally { if ($owned) { $mutex.ReleaseMutex() }; $mutex.Dispose() }
    }
}

function Select-UiLanguage {
    while ($true) {
        Show-Header 'LANGUAGE / ЯЗЫК'
        Write-UiPanel '' @('1. Русский','2. English')
        Write-UiText ''
        Write-UiPanel (Get-Text 'ControlsTitle') @((Get-Text 'CancelHint'))
        Write-UiText ''
        $defaultChoice=if($script:UiLanguage -eq 'en'){'2'}else{'1'}
        $choice = Read-MenuChoice -DefaultChoice $defaultChoice
        if ($null -eq $choice) { return $false }
        if (!$choice) { $language = if ($script:UiLanguage -eq 'en') { 'en' } else { 'ru' } }
        elseif ($choice -eq '1') { $language = 'ru' }
        elseif ($choice -eq '2') { $language = 'en' }
        else { Write-UiText (Get-Text 'InvalidChoice'); Wait-ForKey; continue }
        Set-UiLanguage $language
        try { Save-UiPreference 'language' $language; Show-PreferencesRecovery }
        catch { Write-Warning (Get-Text 'PrefsSaveError' @($_.Exception.Message)); Wait-ForKey }
        return $true
    }
}

function Show-BackHint {
    Write-UiText ''
    Write-UiPanel (Get-Text 'ControlsTitle') @((Get-Text 'BackHint'))
    Write-UiText ''
}
function Select-UiTheme {
    while ($true) {
        Show-Header (Get-Text 'ThemeTitle')
        $themes = @('classic','dark','light')
        $labels = @('ThemeClassic','ThemeDark','ThemeLight')
        $themeRows=@()
        for ($i=0; $i -lt $themes.Count; $i++) {
            $mark = if ($script:UiTheme -eq $themes[$i]) { '*' } else { ' ' }
            $themeRows += [pscustomobject]@{Text=('{0}. [{1}] {2}' -f ($i+1),$mark,(Get-Text $labels[$i]));Role=$(if($mark -eq '*'){'success'}else{'normal'})}
        }
        Write-UiPanel '' $themeRows
        Show-BackHint
        $choice = Read-MenuChoice
        if ($null -eq $choice) { return }
        if ($choice -notmatch '^[1-3]$') { Write-UiText (Get-Text 'InvalidChoice'); Wait-ForKey; continue }
        $theme = $themes[[int]$choice-1]
        Set-UiTheme $theme
        try { Save-UiPreference 'theme' $theme; Show-PreferencesRecovery }
        catch { Write-Warning (Get-Text 'PrefsSaveError' @($_.Exception.Message)); Wait-ForKey }
        return
    }
}

function Show-PreferencesRecovery {
    if ($script:RecoveredPreferencesBackup) {
        Write-Warning (Get-Text 'PrefsRecovered' @($script:RecoveredPreferencesBackup))
        $script:RecoveredPreferencesBackup = $null
    }
}

function Save-IperfPath([string]$path) {
    [void][IO.Directory]::CreateDirectory($root)
    $file = Join-Path $root 'iperf3.path'
    $tmp = Join-Path $root ([guid]::NewGuid().ToString('N') + '.tmp')
    try {
        [IO.File]::WriteAllText($tmp, $path)
        if ([IO.File]::Exists($file)) { [IO.File]::Replace($tmp, $file, [Management.Automation.Language.NullString]::Value) }
        else { [IO.File]::Move($tmp, $file) }
    } finally { if ([IO.File]::Exists($tmp)) { [IO.File]::Delete($tmp) } }
}

function Select-IperfPathOptions {
    while ($true) {
        Show-Header (Get-Text 'ExecutableSettingsTitle')
        Write-UiPanel (Get-Text 'CurrentFileTitle') @($script:exe)
        Write-UiText ''
        Write-UiPanel (Get-Text 'ControlsTitle') @((Get-Text 'PathBrowseHint'),(Get-Text 'BackHint'))
        Write-UiText ''
        $path = Read-OptionLine (Get-Text 'ChangeExecutablePrompt')
        if ($null -eq $path) { return }
        try {
            if ([string]::IsNullOrWhiteSpace($path)) { $path = Select-IperfFile; if (!$path) { continue } }
            else { $path = [Environment]::ExpandEnvironmentVariables($path) }
            $chosen = Resolve-IperfPath $path
            if (!$chosen) { throw (Get-Text 'ExecutablePathInvalid') }
            $details = Get-IperfDetails $chosen
            Save-IperfPath $chosen
            Set-IperfDetails $details
            Write-UiText (Get-Text 'ExecutableChanged' @($chosen))
            return
        } catch { Write-Warning (Get-Text 'ExecutableChangeError' @($_.Exception.Message)); Wait-ForKey }
    }
}

function Show-UiOptions {
    while ($true) {
        Show-Header (Get-Text 'OptionsTitle')
        $language = if ($script:UiLanguage -eq 'en') { 'English' } else { 'Русский' }
        $themeKey = switch ($script:UiTheme) { 'dark' {'ThemeDark'}; 'light' {'ThemeLight'}; default {'ThemeClassic'} }
        $clientState=if($script:ClientSeparateWindow){Get-Text 'EnabledValue'}else{Get-Text 'DisabledValue'}
        $serverState=if($script:ServerSeparateWindow){Get-Text 'EnabledValue'}else{Get-Text 'DisabledValue'}
        $historyState=if($script:HistoryEnabled){Get-Text 'EnabledValue'}else{Get-Text 'DisabledValue'}
        Write-UiPanel '' @((Get-Text 'LanguageItem' @($language)),(Get-Text 'ThemeItem' @((Get-Text $themeKey))),(Get-Text 'ExecutablePathItem'),(Get-Text 'ClientWindowOption' @($clientState)),(Get-Text 'ServerWindowOption' @($serverState)),(Get-Text 'HistoryOption' @($historyState)))
        Show-BackHint
        $choice = Read-MenuChoice
        if ($null -eq $choice) { return }
        if ($choice -eq '1') { $null = Select-UiLanguage }
        elseif ($choice -eq '2') { Select-UiTheme }
        elseif ($choice -eq '3') { Select-IperfPathOptions }
        elseif ($choice -in '4','5') {
            $field=if($choice -eq '4'){'clientWindow'}else{'serverWindow'}
            $value=if($choice -eq '4'){!$script:ClientSeparateWindow}else{!$script:ServerSeparateWindow}
            if($choice -eq '4'){$script:ClientSeparateWindow=$value}else{$script:ServerSeparateWindow=$value}
            try{Save-UiPreference $field $value;Show-PreferencesRecovery}
            catch{Write-Warning (Get-Text 'PrefsSaveError' @($_.Exception.Message));Wait-ForKey}
        }
        elseif($choice -eq '6'){
            Set-HistoryEnabled (!$script:HistoryEnabled)
            try{Save-UiPreference historyEnabled $script:HistoryEnabled;Show-PreferencesRecovery}
            catch{Write-Warning (Get-Text 'PrefsSaveError' @($_.Exception.Message));Wait-ForKey}
        }
        else { Write-UiText (Get-Text 'InvalidChoice'); Wait-ForKey }
    }
}

function Initialize-Interface {
    Initialize-Messages
    Set-UiLanguage 'ru'
    try { $saved = Read-UiPreferences }
    catch { Write-Warning (Get-Text 'PrefsReadError' @($_.Exception.Message)); $saved = [pscustomobject]@{language=$null;theme='dark';clientWindow=$true;serverWindow=$true;historyEnabled=$false} }
    $script:ClientSeparateWindow=$saved.clientWindow
    $script:ServerSeparateWindow=$saved.serverWindow
    Set-HistoryEnabled ([bool]$saved.historyEnabled)
    if ($env:IPERF_MODE -in '--server','--client') {
        if($script:InheritedHistory -in '0','1'){Set-HistoryEnabled ($script:InheritedHistory -eq '1')}
        # Test windows inherit active selections, including session-only changes.
        $language = $script:InheritedLanguage
        if ($language -cin 'ru','en') { Set-UiLanguage $language }
        elseif ($saved.language) { Set-UiLanguage $saved.language }
        $theme = if ($script:InheritedTheme -cin 'classic','dark','light') { $script:InheritedTheme } else { $saved.theme }
        Set-UiTheme $theme
        return $true
    }
    Set-UiTheme $saved.theme
    if ($saved.language) { Set-UiLanguage $saved.language; return $true }
    return (Select-UiLanguage)
}


$ErrorActionPreference = 'Stop'
Set-Location -LiteralPath (Split-Path -LiteralPath $env:IPERF_TOOL_FILE)
$root = Join-Path $env:LOCALAPPDATA 'iperf-tools'
$settings = Join-Path $root 'client.json'




function Show-Header([string]$caption,[switch]$Compact) {
    Clear-UiScreen
    Write-UiText ''
        $headerRows=@()
    if($script:version){$headerRows += [pscustomobject]@{Text=$script:version;Role='normal';Clip=[bool]$Compact}}
    $headerRows += [pscustomobject]@{Text='https://github.com/Kichiro72/iperf-tools';Role='accent'}
    Write-UiPanel $caption $headerRows
    if(!$Compact){Write-UiText ''}
}
function Get-TestModeLine([string]$server, [string[]]$options) {
    $protocol = if ($options -ccontains '-u' -or $options -ccontains '--udp') { 'UDP' }
                elseif ($options -ccontains '--sctp') { 'SCTP' } else { 'TCP' }
    $ip = $null
    $family = if ($options -ccontains '-4' -or $options -ccontains '--version4') { 'IPv4' }
              elseif ($options -ccontains '-6' -or $options -ccontains '--version6') { 'IPv6' }
              elseif ([Net.IPAddress]::TryParse($server,[ref]$ip)) { if ($ip.AddressFamily -eq 'InterNetworkV6') { 'IPv6' } else { 'IPv4' } }
              else { Get-Text 'AutomaticIp' }
    $direction = if ($options -ccontains '--bidir') { Get-Text 'BothDirections' }
                 elseif ($options -ccontains '-R' -or $options -ccontains '--reverse') { Get-Text 'JsonReverseLabel' }
                 else { Get-Text 'JsonForwardLabel' }
    return Get-Text 'TestModeLine' @($protocol,$family,$direction)
}
function Format-Endpoint([string]$address, [int]$port) {
    if ($address.Contains(':')) { return "[$address]:$port" }
    return "${address}:$port"
}

function Wait-ForKey {
    Write-UiText ''
    if ([Console]::IsInputRedirected) { return }
    Write-UiText (Get-Text 'PressAnyKey') -NoNewline
    [void][Console]::ReadKey($true)
    Write-UiText ''
}

function Get-Port([string]$value) {
    if (!$value) { return 5201 }
    [uint16]$number = 0
    if ($value -notmatch '^[0-9]+$' -or ![uint16]::TryParse($value, [ref]$number) -or $number -eq 0) {
        throw (Get-Text 'PortError')
    }
    return [int]$number
}

function Test-Address([string]$value) {
    if ([Uri]::CheckHostName($value) -eq 'Unknown' -or $value -notmatch '^[a-zA-Z0-9:][a-zA-Z0-9:._%\-]*$') {
        throw (Get-Text 'AddressError')
    }
}

function Get-Options([string]$line) {
    if ([string]::IsNullOrWhiteSpace($line)) { return }
    if ([regex]::Matches($line, '"').Count % 2) { throw (Get-Text 'UnclosedQuote') }
    $words=[Collections.Generic.List[string]]::new()
    foreach ($match in [regex]::Matches($line,'(?:[^\s"]+|"[^"]*")+')) {
        $word = $match.Value.Replace('"','')
        if ($word -cmatch '^--(?:port|client|server)(?:=|$)|^-(?:[46uRVJd1DZNhv]*[psc])' -or $word -eq '--') {
            throw (Get-Text 'ModePortInMenu' @(($word)))
        }
        if ($word -cmatch '^--da(?:e(?:m(?:o(?:n)?)?)?)?(?:=|$)|^-D') {
            throw (Get-Text 'DaemonUnavailable')
        }
        if ($word -cmatch '^-[46uRVJd1DZNhv].+') {
            throw (Get-Text 'SeparateShortFlags' @(($word)))
        }
        $words.Add($word)
    }
    $bindEnds=@{};$lastBind=-1
    for($i=0;$i -lt $words.Count;$i++){
        $word=$words[$i];$end=$i;$value=$null
        if($word -cin '-B','--bind'){
            if($i+1 -ge $words.Count){throw (Get-Text 'BindAddressRequired')}
            $end=$i+1;$value=$words[$end]
        }elseif($word -cmatch '^(?:-B|--bind=)(.*)$'){$value=$Matches[1]}
        else{continue}
        if([string]::IsNullOrWhiteSpace($value) -or $value.StartsWith('-')){throw (Get-Text 'BindAddressRequired')}
        $bindEnds[$i]=$end;$lastBind=$i;$i=$end
    }
    # Apply the same last-bind rule to both preflight checks and the executable.
    for($i=0;$i -lt $words.Count;$i++){
        if($bindEnds.ContainsKey($i)){
            if($i -eq $lastBind){for($j=$i;$j -le $bindEnds[$i];$j++){$words[$j]}}
            $i=$bindEnds[$i]
        }else{$words[$i]}
    }
}

function New-OptionItem([string]$flag, [string]$label, [string]$example = '', [string]$pattern = '^[1-9][0-9]*$') {
    [pscustomobject]@{ Flag = $flag; Label = $label; Example = $example; Pattern = $pattern }
}

function Get-ServerSettingsStamp {
    try{
        $file=[IO.FileInfo]::new((Join-Path $root 'server.json'))
        if(!$file.Exists){return 'missing'}
        return "$($file.LastWriteTimeUtc.Ticks):$($file.Length)"
    }catch{return 'unavailable'}
}

function Read-MenuChoice([switch]$MainMenu,[string]$DefaultChoice='', [string]$ServerSettingsStamp='', [switch]$Paged, $keyboard=$Host.UI.RawUI) {
    $limits=Get-ToolLimits
    $settingsTimer=[Diagnostics.Stopwatch]::StartNew()
    $checkSettings=$true
    while($true){
        if($MainMenu){
            if($script:MainNoticeTimer -and $script:MainNoticeTimer.ElapsedMilliseconds -ge $limits.NoticeMilliseconds){
                $script:MainNotice=$null;$script:MainNoticeTimer=$null
                return 'refresh'
            }
            if($checkSettings -or $settingsTimer.ElapsedMilliseconds -ge $limits.SettingsMilliseconds){
                if((Get-ServerSettingsStamp) -cne $ServerSettingsStamp){return 'refresh'}
                $settingsTimer.Restart()
                $checkSettings=$false
            }
            if(!$keyboard.KeyAvailable){Start-Sleep -Milliseconds $limits.KeyboardMilliseconds;continue}
        }
        $key=$keyboard.ReadKey('NoEcho,IncludeKeyDown,IncludeKeyUp')
        if($key.KeyDown -eq $false){continue}
        if($key.VirtualKeyCode -eq 27 -or [int]$key.Character -eq 27 -or
            ($MainMenu -and ($key.VirtualKeyCode -eq 81 -or [string]$key.Character -match '^[qй]$'))){return $null}
        if($Paged -and $key.VirtualKeyCode -eq 37){return 'previous'}
        if($Paged -and $key.VirtualKeyCode -eq 39){return 'next'}
        if($key.VirtualKeyCode -eq 13 -and $DefaultChoice){return $DefaultChoice}
        $value=[string]$key.Character
        if($MainMenu -and $value -match '^[2356]$'){return $value}
        if($value -match '^[1-9]$' -and $script:MenuChoices -contains [int]$value){return $value}
    }
}

# Esc returns $null; Enter confirms even an empty string.
function Read-TextKey {
    Initialize-ConsoleOutput
    if($script:UiNative){
        try{return [IperfTools.UnicodeOutput]::ReadKey()}catch{
            # Fall back to the host input if native console reading is unavailable.
        }
    }
    return $Host.UI.RawUI.ReadKey('NoEcho,IncludeKeyDown')
}
function Read-OptionLine([string]$prompt, [switch]$MainMenu) {
    Write-UiText "${prompt}: " -NoNewline
    $text = ''
    while ($true) {
        $key = Read-TextKey
        $code = [int]$key.Character
        if ($MainMenu -and ($key.VirtualKeyCode -eq 81 -or [string]$key.Character -match '^[qй]$')) {
            Write-UiText ''
            return $null
        }
        if ($key.VirtualKeyCode -eq 27 -or $code -eq 27) {
            Write-UiText ''
            return $null
        }
        if ($key.VirtualKeyCode -eq 13 -or $code -eq 13) {
            Write-UiText ''
            return $text
        }
        if ($key.VirtualKeyCode -eq 8 -or $code -eq 8) {
            if ($text.Length -gt 0) {
                $text = $text.Substring(0, $text.Length - 1)
                Write-UiText "`b `b" -NoNewline
            }
            continue
        }
        if (![char]::IsControl($key.Character)) {
            $text += $key.Character
            Write-UiText $key.Character -NoNewline
        }
    }
}

function Test-ServerPort([Net.IPAddress]$address, [int]$number, [bool]$dual) {
    $socket = [Net.Sockets.Socket]::new($address.AddressFamily, 'Stream', 'Tcp')
    try {
        if ($address.AddressFamily -eq 'InterNetworkV6') { $socket.DualMode = $dual }
        $socket.ExclusiveAddressUse = $true
        $socket.Bind([Net.IPEndPoint]::new($address, $number))
        return $true
    } catch {
        $cause = $_.Exception.GetBaseException()
        if ($cause -is [Net.Sockets.SocketException] -and $cause.NativeErrorCode -in 10048,10013) { return $false }
        throw
    } finally { $socket.Dispose() }
}

function Show-PortOwner([int]$number) {
    Show-Header "IPERF3 TOOLS v$env:IPERF_TOOL_VERSION"
    Write-UiPanel (Get-Text 'PortConflictTitle') @((Get-Text 'PortOccupied' @($number)))
    Write-UiText ''
    $ownerRows = @()
    $found = $false
    # A listening socket has remote port 0 in netstat, regardless of Windows language.
    $pattern = '^\s*TCP\s+(\S+:' + $number + ')\s+\S+:0\s+\S+\s+(\d+)\s*$'
    foreach ($row in (& "$env:SystemRoot\System32\netstat.exe" -ano)) {
        if ($row -notmatch $pattern) { continue }
        $endpoint = $Matches[1]
        $ownerId = [int]$Matches[2]
        $owner = Get-Process -Id $ownerId -ErrorAction SilentlyContinue
        $name = if ($owner) { $owner.ProcessName } else { (Get-Text 'ProcessNameUnavailable') }
        $ownerRows += "$endpoint    $name    PID $ownerId"
        $found = $true
    }
    if (!$found) { $ownerRows += (Get-Text 'PortOwnerUnavailable') }
    Write-UiPanel (Get-Text 'PortOwnerTitle') $ownerRows
    Write-UiText ''
}

function Get-NetworkOptions([string[]]$options) {
    $ipv4 = $options -ccontains '-4' -or $options -ccontains '--version4'
    $ipv6 = $options -ccontains '-6' -or $options -ccontains '--version6'
    if ($ipv4 -and $ipv6) { throw (Get-Text 'IpVersionConflict') }

    $bind = $null
    for ($i = 0; $i -lt $options.Count; $i++) {
        $word = $options[$i]
        if ($word -cmatch '^(-B|--bind)$') {
            $i++; $bind = $options[$i]
        } elseif ($word -cmatch '^(?:-B|--bind=)(.*)$') {
            $bind = $Matches[1]
        } else {
            continue
        }
        if ([string]::IsNullOrWhiteSpace($bind) -or $bind.StartsWith('-')) {
            throw (Get-Text 'BindAddressRequired')
        }
        # Repeated bind options use the last value.
    }

    $ip = $null
    if ($bind -and [Net.IPAddress]::TryParse($bind, [ref]$ip)) {
        if (($ipv4 -and $ip.AddressFamily -eq 'InterNetworkV6') -or
            ($ipv6 -and $ip.AddressFamily -eq 'InterNetwork')) {
            throw (Get-Text 'BindVersionMismatch' @(($bind)))
        }
    }
    $dual = [Net.Sockets.Socket]::OSSupportsIPv6 -and !$ipv4 -and !$ipv6
    if ($ip) {
        $dual = $dual -and $ip.Equals([Net.IPAddress]::IPv6Any)
    } elseif (!$bind) {
        $ip = if ($dual -or $ipv6) { [Net.IPAddress]::IPv6Any } else { [Net.IPAddress]::Any }
    }
    [pscustomobject]@{ Bind = $bind; Address = $ip; Dual = $dual }
}

function Select-ServerPort([int]$number, $network) {
    $address = $network.Address
    $dual = $network.Dual
    if (!$address) { throw (Get-Text 'NumericBindRequired' @(($($network.Bind)))) }
    while (!(Test-ServerPort $address $number $dual)) {
        Show-PortOwner $number
        $portCount = (Get-ToolLimits).PortCandidates
        $candidate = [Math]::Max(1023, $number)
        for ($attempt = 0; $attempt -lt $portCount; $attempt++) {
            $candidate++
            if ($candidate -gt (Get-ToolLimits).MaxPort) { $candidate = 1024 }
            if (Test-ServerPort $address $candidate $dual) { break }
        }
        if ($attempt -eq $portCount) {
            Write-UiText (Get-Text 'NoAlternativePort' @($portCount))
            $candidate = $null
        }
        while ($true) {
            $action = if ($null -ne $candidate) { Get-Text 'AcceptAlternativePort' @($candidate) }
                      else { Get-Text 'EnterPortManually' }
            Write-UiPanel (Get-Text 'ControlsTitle') @($action,(Get-Text 'CancelHint'))
            Write-UiText ''
            $answer = Read-OptionLine (Get-Text 'OtherPortInput')
            if ($null -eq $answer) { return $null }
            try {
                if (!$answer -and $null -eq $candidate) { throw (Get-Text 'PortOrEscape') }
                $number = if ($answer) { Get-Port $answer } else { $candidate }
                break
            } catch { Write-UiText (Get-Text 'PortChoiceError' @(($_))) }
        }
    }
    return $number
}

function Select-TestOptions([string]$role) {
    $items = @(
        if ($role -eq 'client') {
            New-OptionItem '-t' (Get-Text 'DurationOption') '30'
            New-OptionItem '-P' (Get-Text 'StreamsOption') '4'
            New-OptionItem '-R' (Get-Text 'ReverseOption')
            if ($helpText -cmatch '--bidir\b') {
                New-OptionItem '--bidir' (Get-Text 'BidirOption')
            }
            New-OptionItem '-u' (Get-Text 'UdpOption')
            New-OptionItem '-b' (Get-Text 'BitrateOption') '100M' '^(0|[1-9][0-9]*[KMG]?)$'
            New-OptionItem '-w' (Get-Text 'SocketBufferOption') '1M' '^[1-9][0-9]*[KMG]?$'
            New-OptionItem '-O' (Get-Text 'OmitOption') '3'
            New-OptionItem '-N' (Get-Text 'NoDelayOption')
            if ($helpText -cmatch '--get-server-output\b') {
                New-OptionItem '--get-server-output' (Get-Text 'ServerOutputOption')
            }
        } else {
            New-OptionItem '-1' (Get-Text 'OneClientOption')
            if ($helpText -cmatch '--idle-timeout\b') {
                New-OptionItem '--idle-timeout' (Get-Text 'IdleTimeoutOption') '60'
            }
            if ($helpText -cmatch '--server-max-duration\b') {
                New-OptionItem '--server-max-duration' (Get-Text 'MaxDurationOption') '60'
            }
        }
        New-OptionItem '-i' (Get-Text 'ReportIntervalOption') '1' '^(0|[1-9][0-9]*)(\.[0-9]+)?$'
        New-OptionItem '-B' (Get-Text 'BindOption') '127.0.0.1' '^[a-f0-9:.%]+$'
        New-OptionItem '-4' (Get-Text 'Ipv4Option')
        New-OptionItem '-6' (Get-Text 'Ipv6Option')
        New-OptionItem '-J' (Get-Text 'JsonOption')
        if ($helpText -cmatch '--timestamps\b') {
            New-OptionItem '--timestamps' (Get-Text 'TimestampsOption')
        }
    )
    $title = if ($role -eq 'client') { (Get-Text 'ClientOptionsTitle') } else { (Get-Text 'ServerOptionsTitle') }
    # Option names are case-sensitive: -B and -b have different meanings.
    $selected = [System.Collections.Specialized.OrderedDictionary]::new([StringComparer]::Ordinal)
    $message = ''
    while ($true) {
        Show-Header $title
        for ($i = 0; $i -lt $items.Count; $i++) {
            $item = $items[$i]
            $mark = if ($selected.Contains($item.Flag)) { 'x' } else { ' ' }
            Write-UiText ('  {0,2}. [{1}] {2,-12} {3}' -f ($i+1),$mark,$item.Flag,$item.Label)
        }
        $line = $selected.Values -join ' '
        Write-UiText ''
        if ($line) { Write-UiText (Get-Text 'SelectedOptions' @(($line))) } else { Write-UiText (Get-Text 'DefaultOptions') }
        Write-UiText (Get-Text 'PickerControls')
        Write-UiText (Get-Text 'PickerHelp')
        if ($message) {
            Write-UiText "  $message"
            $message = ''
        }
        $pick = Read-OptionLine (Get-Text 'ChoicePrompt')
        if ($null -eq $pick) { return $null }
        if ([string]::IsNullOrWhiteSpace($pick)) {
            try {
                $null = Get-NetworkOptions @(Get-Options $line)
                return $line
            } catch {
                $message = $_.Exception.Message
                continue
            }
        }
        $pick = $pick.Trim()
        if ($pick -eq '0') { $selected.Clear(); continue }
        if ($pick -eq '?') {
            $helpText | ForEach-Object { Write-UiText "  $_" }
            Wait-ForKey
            continue
        }
        if ($pick -notmatch '^[1-9][0-9]?$' -or [int]$pick -gt $items.Count) {
            $message = (Get-Text 'PickerNumberError')
            continue
        }
        $item = $items[([int]$pick - 1)]
        $flag = $item.Flag
        if ($selected.Contains($flag)) {
            $selected.Remove($flag)
            continue
        }
        $entry = $flag
        if ($item.Example) {
            $value = Read-OptionLine (Get-Text 'OptionValuePrompt' @(($($item.Label)),($($item.Example))))
            if ($null -eq $value -or $value -eq '-') { continue }
            if ([string]::IsNullOrWhiteSpace($value)) { $value = $item.Example }
            $value = $value.Trim()
            $ip = $null
            if ($value -notmatch $item.Pattern -or ($flag -ceq '-B' -and ![Net.IPAddress]::TryParse($value,[ref]$ip))) {
                $message = (Get-Text 'OptionValueError' @(($flag),($($item.Example))))
                continue
            }
            $entry = "$flag $value"
        }
        foreach ($pair in @('-R --bidir','-4 -6','-u -N','-J --timestamps')) {
            $flags = $pair.Split(' ')
            if ($flag -ceq $flags[0]) { $selected.Remove($flags[1]) }
            if ($flag -ceq $flags[1]) { $selected.Remove($flags[0]) }
        }
        $selected.Add($flag,$entry)
    }
}

function Read-Options([string]$role, [string]$defaultLine = '', [switch]$Editing) {
    while ($true) {
        if ($Editing) { Write-UiText (Get-Text 'CurrentOptions' @(($(if ($defaultLine) { $defaultLine } else { (Get-Text 'DefaultValue') })))) }
        $prompt = if ($Editing) { (Get-Text 'EditOptionsPrompt') }
                  else { (Get-Text 'ManualOptionsPrompt') }
        $line = Read-OptionLine $prompt
        if ($null -eq $line) { return $null }
        if ($line -eq '?') {
            $line = Select-TestOptions $role
            if ($null -eq $line) { continue }
        } elseif ($Editing -and [string]::IsNullOrWhiteSpace($line)) { $line = $defaultLine }
        elseif ($line -eq '-') { $line = '' }
        try {
            $null = Get-NetworkOptions @(Get-Options $line)
            return $line
        } catch { Write-UiText (Get-Text 'ManualOptionsError' @(($_))) }
    }
}

function Read-ClientForm($previous) {
    $editing = $null -ne $previous
    $server = if ($editing) { [string]$previous.server } else { '' }
    $port = if ($editing) { [int]$previous.port } else { (Get-ToolLimits).DefaultPort }
    $line = if ($editing) { [string]$previous.options } else { '' }
    $step = 0
    Write-UiText (Get-Text 'ClientNavigationHint')
    while ($true) {
        try {
            switch ($step) {
                0 {
                    $hint = if ($server) { (Get-Text 'KeepAddress' @($server)) } else { '' }
                    $value = Read-OptionLine (Get-Text 'ServerAddressPrompt' @(($hint)))
                    if ($null -eq $value) { return $null }
                    $candidate = if ($value) { $value.Trim() } else { $server }
                    Test-Address $candidate
                    $server = $candidate
                    $step = 1
                }
                1 {
                    $value = Read-OptionLine (Get-Text 'ServerPortPrompt' @(($port)))
                    if ($null -eq $value) { $step = 0; continue }
                    if ($value) { $port = Get-Port $value }
                    $step = 2
                }
                2 {
                    $value = Read-Options 'client' $line -Editing:($editing -or !!$line)
                    if ($null -eq $value) { $step = 1; continue }
                    return [ordered]@{server=$server;port=$port;options=$value}
                }
            }
        } catch { Write-UiText (Get-Text 'ClientFormError' @(($_))) }
    }
}

function Format-Measure([double]$value, [string[]]$units, [double]$radix) {
    $i = 0
    while ($value -ge $radix -and $i -lt $units.Count - 1) { $value /= $radix; $i++ }
    return ('{0:0.##} {1}' -f $value,$units[$i])
}

function Write-Measurement([string]$label, [double]$rate, [double]$bytes, [double]$seconds, $jitter, $loss) {
    $speed = Format-Measure $rate @((Get-Text 'BitsUnit'),(Get-Text 'KbitsUnit'),(Get-Text 'MbitsUnit'),(Get-Text 'GbitsUnit'),(Get-Text 'TbitsUnit'),(Get-Text 'PbitsUnit')) 1000
    $volume = Format-Measure $bytes @((Get-Text 'BytesUnit'),(Get-Text 'KibUnit'),(Get-Text 'MibUnit'),(Get-Text 'GibUnit'),(Get-Text 'TibUnit'),(Get-Text 'PibUnit')) 1024
    Write-UiText ((Get-Text 'MeasurementLine') -f $label,$speed,$volume,$seconds)
    $details = @()
    if ($null -ne $jitter) { $details += ((Get-Text 'JitterValue') -f [double]$jitter) }
    if ($null -ne $loss) { $details += ((Get-Text 'LossValue') -f [double]$loss) }
    if ($details.Count) { Write-UiText ('  UDP: ' + ($details -join '; ')) }
}

function Show-TestSummary([Text.StringBuilder]$buffer, [bool]$cancelled, [int]$code, [bool]$truncated, [string]$role = 'client') {
    $text = $buffer.ToString()
    if($role -eq 'client' -and !$text.TrimStart().StartsWith('{')){
        # Remote output is diagnostic text, not additional local streams.
        $remoteOutput=[regex]::Match($text,'(?im)^[^\r\n]*?\bServer output:\s*\r?$')
        if($remoteOutput.Success){$text=$text.Substring(0,$remoteOutput.Index)}
    }
    # Native server output contains multiple tests: only the current connection is relevant.
    $serverState = Get-ServerState $text
    if ($role -eq 'server' -and $serverState.Idle) {
        Write-UiText (Get-Text 'ServerStoppedIdle')
        return
    }
    if ($role -eq 'server' -and $serverState.ConnectionStart -ge 0) { $text = $text.Substring($serverState.ConnectionStart) }
    Write-UiText ''
    $status = if ($cancelled) { (Get-Text 'InterruptedStatus') } elseif ($code -eq 0) { (Get-Text 'CompletedStatus') } else { (Get-Text 'ErrorStatus' @(($code))) }
    Write-UiText (Get-Text 'SummaryTitle' @(($status)))
    if ($cancelled -or $truncated) { Write-UiText (Get-Text 'IncompleteMeasurements') }
    if ($text.TrimStart().StartsWith('{') -and !$truncated) {
        # A persistent JSON server emits nothing while the next test is in progress.
        # Do not present an older completed JSON object as the interrupted test.
        if ($role -eq 'server' -and $cancelled) {
            Write-UiText (Get-Text 'UnconfirmedServerJson')
            return
        }
        try {
            $json = ConvertFrom-IperfJsonOutput $text
            if(!$json){Write-UiText (Get-Text 'NoFinalStatistics');return}
            $groups = ,@('sum_received','sum_sent',(Get-Text 'JsonSpeedLabel'))
            if ($json.start.test_start.bidir) {
                $groups = @(@('sum_received','sum_sent',(Get-Text 'JsonForwardLabel')),
                            @('sum_received_bidir_reverse','sum_sent_bidir_reverse',(Get-Text 'JsonReverseLabel')))
            }
            $shown = $false
            foreach ($group in $groups) {
                $sum = $json.end.($group[0])
                if ($null -eq $sum -or $null -eq $sum.bits_per_second) { $sum = $json.end.($group[1]) }
                if (($null -eq $sum -or $null -eq $sum.bits_per_second) -and !$json.start.test_start.bidir) { $sum = $json.end.sum }
                if ($null -eq $sum -or $null -eq $sum.bits_per_second) { Write-UiText ((Get-Text 'NoDirectionData') -f $group[2]); continue }
                $loss = $sum.lost_percent
                if ($null -eq $loss -and $null -ne $sum.lost_packets -and $sum.packets -gt 0) {
                    $loss = 100.0 * $sum.lost_packets / $sum.packets
                }
                Write-Measurement $group[2] $sum.bits_per_second $sum.bytes $sum.seconds $sum.jitter_ms $loss
                $shown = $true
            }
            if (!$shown) { Write-UiText (Get-Text 'NoFinalStatistics') }
            return
        } catch { Write-UiText (Get-Text 'InvalidSummaryJson'); return }
    }
    $number = '\d+(?:[.,]\d+)?'
    $pattern = '\[\s*(?<id>SUM|\d+)\]\s*(?:\[(?<flow>TX-C|RX-C|TX-S|RX-S)\]\s*)?' +
        '(?<start>'+ $number +')\s*-\s*(?<end>'+ $number +')\s+sec\s+' +
        '(?<bytes>'+ $number +')\s+(?<bu>[KMGTPE]?)Bytes\s+' +
        '(?<rate>'+ $number +')\s+(?<ru>[KMGTPE]?)(?<ratekind>bits|Bytes)/sec(?<extra>[^\r\n]*)'
    $rows = [Collections.Generic.List[object]]::new()
    foreach ($m in [regex]::Matches($text,$pattern)) {
        if ($m.Groups['extra'].Value -match '\(omitted\)') { continue }
        $flow = switch -CaseSensitive ($m.Groups['flow'].Value) {
            'TX-C' { (Get-Text 'ClientTxLabel') }; 'RX-S' { (Get-Text 'ServerRxLabel') }
            'RX-C' { (Get-Text 'ClientRxLabel') }; 'TX-S' { (Get-Text 'ServerTxLabel') }; default { (Get-Text 'TextSpeedLabel') }
        }
        $extra = $m.Groups['extra'].Value
        $kind = if ($extra -match '\breceiver\s*$') { 'receiver' } elseif ($extra -match '\bsender\s*$') { 'sender' } else { 'interval' }
        $rows.Add([pscustomobject]@{
            Id=$m.Groups['id'].Value; Flow=$flow; Kind=$kind; Index=$m.Index; Extra=$extra
            Rate=[double]::Parse($m.Groups['rate'].Value.Replace(',','.'),[Globalization.CultureInfo]::InvariantCulture) * $(if ($m.Groups['ratekind'].Value -ceq 'Bytes') { 8 * [Math]::Pow(1024,(' KMGTPE'.IndexOf($m.Groups['ru'].Value))) } else { [Math]::Pow(1000,(' KMGTPE'.IndexOf($m.Groups['ru'].Value))) })
            Bytes=[double]::Parse($m.Groups['bytes'].Value.Replace(',','.'),[Globalization.CultureInfo]::InvariantCulture) * [Math]::Pow(1024,(' KMGTPE'.IndexOf($m.Groups['bu'].Value)))
            Start=[double]::Parse($m.Groups['start'].Value.Replace(',','.'),[Globalization.CultureInfo]::InvariantCulture)
            End=[double]::Parse($m.Groups['end'].Value.Replace(',','.'),[Globalization.CultureInfo]::InvariantCulture)
        })
    }
    if (!$rows.Count) { Write-UiText (Get-Text 'NoCurrentMeasurements'); return }
    foreach ($flowRows in ($rows | Group-Object Flow)) {
        $items = @($flowRows.Group)
        $selected = @($items | Where-Object Kind -eq 'receiver')
        if (!$selected.Count) { $selected = @($items | Where-Object Kind -eq 'sender') }
        if (!$selected.Count) {
            $lastEnd = ($items | Measure-Object End -Maximum).Maximum
            $selected = @($items | Where-Object End -eq $lastEnd)
        }
        $sums = @($selected | Where-Object Id -eq 'SUM')
        if ($sums.Count) { $selected = @($sums | Select-Object -Last 1) }
        else { $selected = @($selected | Group-Object Id | ForEach-Object { $_.Group | Select-Object -Last 1 }) }
        $rate = ($selected | Measure-Object Rate -Sum).Sum
        $bytes = ($selected | Measure-Object Bytes -Sum).Sum
        $seconds = ($selected | ForEach-Object { $_.End - $_.Start } | Measure-Object -Maximum).Maximum
        $jitter=$null; $loss=$null
        if ($selected.Count -eq 1 -and $selected[0].Extra -match ('(?<j>'+ $number +')\s+ms\s+\d+\s*/\s*\d+\s*\((?<l>'+ $number +')%\)')) {
            $jitter=[double]::Parse($Matches.j.Replace(',','.'),[Globalization.CultureInfo]::InvariantCulture)
            $loss=[double]::Parse($Matches.l.Replace(',','.'),[Globalization.CultureInfo]::InvariantCulture)
        }
        Write-Measurement $flowRows.Name $rate $bytes $seconds $jitter $loss
    }
}
function Get-IperfInfo([string]$path, [ValidateSet('--help','--version')][string]$argument) {
    $process = New-Object System.Diagnostics.Process
    $started = $false
    try {
        $process.StartInfo.FileName = $path
        $process.StartInfo.Arguments = $argument
        $process.StartInfo.UseShellExecute = $false
        $process.StartInfo.CreateNoWindow = $true
        $process.StartInfo.RedirectStandardOutput = $true
        $process.StartInfo.RedirectStandardError = $true
        $started = $process.Start()
        if (!$started) { throw (Get-Text 'ProcessNotStarted') }
        $stdout = $process.StandardOutput.ReadToEndAsync()
        $stderr = $process.StandardError.ReadToEndAsync()
        if (!$process.WaitForExit((Get-ToolLimits).InfoTimeoutMilliseconds)) { throw (Get-Text 'StartupTimeout') }
        $outText = $stdout.GetAwaiter().GetResult()
        $errText = $stderr.GetAwaiter().GetResult()
        if ($process.ExitCode -ne 0) {
            throw (Get-Text 'StartupExitError' @(($($process.ExitCode)),($errText),($outText)))
        }
        if ([string]::IsNullOrWhiteSpace($outText)) { throw (Get-Text 'EmptyStartupResponse' @(($errText))) }
        return $outText -split '\r?\n'
    } catch {
        throw (Get-Text 'ExecutableInfoError' @(($argument),($path),($($_.Exception.Message))))
    } finally {
        try { if ($started -and !$process.HasExited) { $process.Kill() } }
        finally { $process.Dispose() }
    }
}

function Get-IperfDetails([string]$path) {
    $help=@(Get-IperfInfo $path '--help')
    $version=Get-IperfInfo $path '--version' | Select-Object -First 1
    return [pscustomobject]@{Path=$path;HelpText=$help;Version=$version}
}

function Set-IperfDetails($details) {
    $script:exe=$details.Path
    $env:IPERF_TOOL_EXE=$details.Path
    $script:helpText=$details.HelpText
    $script:version=$details.Version
    $script:supportsFlush=[bool]($details.HelpText -match '--forceflush')
    $script:logs=Join-Path $root 'log'
}

# Limit the saved buffer to 2 million UTF-16 characters (about 4 MiB).
# Keep the end of the output, including the latest measurements and summary.
function Add-ResultLine([Text.StringBuilder]$buffer, [string]$line, [int]$limit = $script:ToolLimits.ResultCharacters, [switch]$NoNewline) {
    if($limit -eq 0 -and !$PSBoundParameters.ContainsKey('limit')){$limit=(Get-ToolLimits).ResultCharacters}
    if ($limit -lt [Environment]::NewLine.Length) { throw (Get-Text 'BufferLimitError') }
    $text = if ($NoNewline) { $line } else { $line + [Environment]::NewLine }
    $truncated = $buffer.Length + $text.Length -gt $limit
    if ($text.Length -ge $limit) {
        [void]$buffer.Clear()
        [void]$buffer.Append($text.Substring($text.Length - $limit))
    } else {
        $excess = $buffer.Length + $text.Length - $limit
        if ($excess -gt 0) {
            # Evict in blocks at the production limit instead of shifting the buffer for every line.
            if($limit -eq $script:ToolLimits.ResultCharacters){
                $excess=[Math]::Min($buffer.Length,[Math]::Max($excess,$script:ToolLimits.EvictCharacters))
                if($excess -lt $buffer.Length -and $buffer[$excess-1] -ne [char]10){
                    $scan=[Math]::Min($script:ToolLimits.PendingCharacters,$buffer.Length-$excess)
                    $newline=$buffer.ToString($excess,$scan).IndexOf("`n")
                    if($newline -ge 0){$excess+=$newline+1}
                }
            }
            [void]$buffer.Remove(0, $excess)
        }
        [void]$buffer.Append($text)
    }
    return $truncated
}
function Request-ResultSave([System.Text.StringBuilder]$buffer, [string]$role, [switch]$Interrupted, [switch]$Truncated, $keyboard = $Host.UI.RawUI, $ProfileConfig, [switch]$NoResult, [int]$ExitCode=0, [switch]$Cancelled) {
    Write-UiText ''
    Write-UiText (Get-Text $(if($NoResult){'FinishTestPrompt'}else{'SaveResultPrompt'}))
    if($ProfileConfig){Write-UiText (Get-Text 'SaveAsProfileHint')}
    while ($true) {
        $key = $keyboard.ReadKey('NoEcho,IncludeKeyDown')
        if ($key.VirtualKeyCode -in 13,27 -or [int]$key.Character -in 13,27) {
            return
        }
        if($ProfileConfig -and ($key.VirtualKeyCode -eq 80 -or [string]$key.Character -match '^[pз]$')){
            $notice=''
            try{$notice=Save-ConfigurationProfile $role $ProfileConfig -Edit}
            catch{$notice=Get-Text 'ProfileActionError' @($_.Exception.Message)}
            Show-Header ('IPERF3 '+$role.ToUpperInvariant())
            if($buffer.Length){Write-UiText ([regex]::Replace($buffer.ToString(),'(?m)^','  '))}
            if(!$Cancelled){Write-UiText (Get-Text 'IperfExitCode' @($ExitCode))}
            if(!$NoResult){
                try{Show-TestSummary $buffer $Interrupted $ExitCode $Truncated $role}
                catch{Write-UiText (Get-Text 'SummaryFailed' @($_.Exception.GetBaseException().Message)) -Role muted}
            }
            if($Interrupted){Write-UiText (Get-Text 'InterruptedNotice')}
            if($Truncated){Write-UiText (Get-Text 'TruncatedNotice')}
            if($notice){Write-UiText ('  '+$notice) -Role muted}
            Write-UiText ''
            Write-UiText (Get-Text $(if($NoResult){'FinishTestPrompt'}else{'SaveResultPrompt'}))
            Write-UiText (Get-Text 'SaveAsProfileHint')
            continue
        }
        if($NoResult){continue}
        if ($key.VirtualKeyCode -ne 83 -and [string]$key.Character -notmatch '^[sы]$') { continue }
        try {
            [void][IO.Directory]::CreateDirectory($logs)
            $suffix = if ($Interrupted) { '-interrupted' } else { '' }
            $name = '{0:yyyyMMdd-HHmmss-fff}-{1}{2}-{3}.txt' -f (Get-Date),$role,$suffix,$PID
            $path = Join-Path $logs $name
            $notice = ''
            if ($Interrupted) { $notice += (Get-Text 'InterruptedFileNotice') }
            if ($Truncated) { $notice += (Get-Text 'TruncatedFileNotice') }
            [IO.File]::WriteAllText($path, $notice + $buffer.ToString())
            Write-UiText (Get-Text 'ResultSaved' @(($path)))
            return $path
        } catch {
            Write-UiText (Get-Text 'SaveResultError' @(($_)))
            Write-UiText (Get-Text 'SaveResultRetry')
        }
    }
}

function Get-ServerState([string]$text) {
    $accepted=[regex]::Matches($text,'(?m)^[^\r\n]*?Accepted connection from .*')
    $listening=[regex]::Matches($text,'(?m)^[^\r\n]*?Server listening on .*')
    $connectionStart = if ($accepted.Count) { $accepted[$accepted.Count-1].Index } else { -1 }
    $idle = $listening.Count -gt 0 -and $listening[$listening.Count-1].Index -gt $connectionStart
    return [pscustomobject]@{Idle=$idle;ConnectionStart=$connectionStart}
}
function Test-ServerIdle([Text.StringBuilder]$buffer, [string]$role) {
    return ($role -eq 'server' -and (Get-ServerState $buffer.ToString()).Idle)
}
function Show-JobFallback([string]$reason) {
    Write-UiText (Get-Text 'JobObjectWarning' @($reason)) -Role muted
    Write-UiText (Get-Text 'JobObjectFallback') -Role muted
    Write-UiText ''
}

function Get-ServerSocketState([int]$port,[int]$processId) {
    $listening=$false;$active=$false;$socketFound=$false;$success=$false;$queryError=$null
    try{
        $rows=@(& "$env:SystemRoot\System32\netstat.exe" -ano 2>$null)
        $success=$LASTEXITCODE -eq 0
        if(!$success){$queryError='netstat exited with code '+$LASTEXITCODE;$rows=@()}
        foreach($line in $rows){
            $parts=$line.Trim() -split '\s+'
            if($parts.Count -ne 5 -or $parts[0] -ne 'TCP' -or
                $parts[1] -notmatch (':'+$port+'$') -or $parts[4] -ne [string]$processId){continue}
            $socketFound=$true
            if($parts[2] -match ':0$'){$listening=$true}
            elseif($parts[3] -eq 'ESTABLISHED'){$active=$true}
        }
    }catch{$success=$false;$listening=$false;$active=$false;$socketFound=$false;$queryError=$_.Exception.GetBaseException().Message}
    return [pscustomobject]@{Success=$success;SocketFound=$socketFound;Listening=$listening;ActiveConnection=$active;Error=$queryError}
}

function Test-ServerListening([int]$port,[int]$processId) {
    $state=Get-ServerSocketState $port $processId
    return ($state.Success -and $state.Listening)
}

function Test-ServerLogStarted([string]$text) {
    return ($text -match '\bServer listening on \d+|\bAccepted connection from |"connected"\s*:\s*\[\s*\{|"bits_per_second"\s*:\s*\d|\d+(?:[.,]\d+)?\s*-\s*\d+(?:[.,]\d+)?\s+sec\s+\d')
}

function Invoke-ServerSettingsSave([hashtable]$state) {
    $quiet=[bool]$state.SettingsSaveAttempted
    $state.SettingsSaved=Save-ServerSettings $state.ServerConfig -Quiet:$quiet
    $state.SettingsSaveAttempted=$true
    if(!$state.SettingsSaved -and $quiet){
        $state.SettingsRetryMilliseconds=[Math]::Min((Get-ToolLimits).SettingsSaveRetryMaxMilliseconds,2*$state.SettingsRetryMilliseconds)
    }
}

function Get-ExplicitLogPath([string[]]$options) {
    for($i=0;$i -lt $options.Count;$i++){
        $path=$null
        if($options[$i] -ceq '--logfile' -and $i+1 -lt $options.Count){$path=$options[$i+1]}
        elseif($options[$i].StartsWith('--logfile=')){$path=$options[$i].Substring(10)}
        if($path){try{return $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($path)}catch{return $null}}
    }
}

function Read-NewLogTail([string]$path,[long]$initialLength) {
    if(!$path){return ''}
    $stream=$null
    try{
        $stream=[IO.File]::Open($path,[IO.FileMode]::Open,[IO.FileAccess]::Read,([IO.FileShare]::ReadWrite -bor [IO.FileShare]::Delete))
        $length=$stream.Length
        if($length -lt $initialLength){$initialLength=0}
        $start=[Math]::Max($initialLength,$length-(Get-ToolLimits).ErrorTailBytes)
        $null=$stream.Seek($start,[IO.SeekOrigin]::Begin)
        $bytes=[byte[]]::new([int]($length-$start));$count=0
        while($count -lt $bytes.Length){$read=$stream.Read($bytes,$count,$bytes.Length-$count);if(!$read){break};$count+=$read}
        return [Text.Encoding]::UTF8.GetString($bytes,0,$count)
    }catch{return ''}finally{if($stream){$stream.Dispose()}}
}

function Invoke-Test([string[]]$options, $keyboard = $Host.UI.RawUI, [hashtable]$RunState) {
    $sessionHistoryIds=[Collections.Generic.List[string]]::new()
    $historySavedAtIdle=$false
    $historyLogState=$null
    $limits=Get-ToolLimits
    if($RunState){$RunState.BindConflict=$false;$RunState.SettingsSaved=$false;$RunState.SettingsSaveAttempted=$false;$RunState.SettingsRetryMilliseconds=$limits.SettingsSaveRetryMilliseconds}
    if ($supportsFlush -and $options -cnotcontains '--forceflush') {
        $options += '--forceflush'
    }
    # Keyboard can be supplied by an automated console test.
    try {
        $null = $keyboard.KeyAvailable
    } catch {
        throw (Get-Text 'KeyboardUnsupported' @(($_)))
    }
    $role = if ($options[0] -eq '-s') { 'server' } else { 'client' }
    $serverPort=$limits.DefaultPort
    if($role -eq 'server'){
        $portIndex=[Array]::IndexOf($options,'-p')
        if($portIndex -ge 0 -and $portIndex+1 -lt $options.Count){$serverPort=[int]$options[$portIndex+1]}
    }
    $explicitLog = [bool]($options -cmatch '^--logfile(?:=|$)')
    $explicitLogPath=if($explicitLog){Get-ExplicitLogPath $options}else{$null}
    $initialLogLength=0L
    if($explicitLogPath){try{$file=[IO.FileInfo]::new($explicitLogPath);if($file.Exists){$initialLogLength=$file.Length}}catch{}}
    if($script:HistoryEnabled -and $explicitLogPath){
        try{
            $historyConfig=if($RunState){if($role -eq 'server'){$RunState.ServerConfig}else{$RunState.ClientConfig}}else{$null}
            $historyJson=($options -ccontains '-J' -or $options -ccontains '--json' -or $options -ccontains '--json-stream')
            $historyLogState=New-HistoryLogState $explicitLogPath $initialLogLength $role $historyConfig $historyJson $sessionHistoryIds
        }catch{Show-HistoryWriteError $_.Exception.Message}
    }
    $hasMeasurement = $false
    $bufferTruncated = $false
    $buffer = New-Object System.Text.StringBuilder
    Write-UiText (Get-Text 'StopTestHint')
    if ($explicitLog) { Write-UiText (Get-Text 'ExplicitLogNotice') }
    Write-UiText ''

    $process = New-Object System.Diagnostics.Process
    $started = $false
    $cancelled = $false
    $cancelledServerIdle=$null
    $processJob=[IntPtr]::Zero
    try {
        $info = $process.StartInfo
        $info.FileName = $exe
        $info.WorkingDirectory = (Get-Location).ProviderPath
        $info.UseShellExecute = $false
        $info.CreateNoWindow = $false
        $info.RedirectStandardInput = $true
        $info.RedirectStandardOutput = $true
        $info.RedirectStandardError = $true
        # Double trailing backslashes before the closing quote in Windows arguments.
        $quoted = foreach ($arg in $options) {
            if ($arg -match '\s|^$') { '"' + ($arg -replace '(\\+)$','$1$1') + '"' }
            else { $arg }
        }
        $info.Arguments = $quoted -join ' '
        try { $started = $process.Start() }
        catch { throw (Get-Text 'ProcessStartError' @(($exe),($($_.Exception.Message)))) }
        if($role -in 'client','server'){
            if($script:UiNative){
                try{$processJob=[IperfTools.UnicodeOutput]::TrackProcess($process.Handle)}
                catch{
                    if(!$process.HasExited){Show-JobFallback $_.Exception.GetBaseException().Message}
                }
            }elseif(!$process.HasExited){Show-JobFallback (Get-Text 'NativeProtectionUnavailable')}
        }
        if (!$started) { throw (Get-Text 'IperfNotStarted') }

        $streams = @($process.StandardOutput, $process.StandardError)
        # Fixed-size reads also bound memory for a single very long JSON/output line.
        $chunks = @([char[]]::new($limits.ReadCharacters), [char[]]::new($limits.ReadCharacters))
        $pending = @('', '')
        $reads = @($streams[0].ReadAsync($chunks[0], 0, $limits.ReadCharacters), $streams[1].ReadAsync($chunks[1], 0, $limits.ReadCharacters))
        $listenerTimer=[Diagnostics.Stopwatch]::StartNew()
        $settingsSaveTimer=[Diagnostics.Stopwatch]::StartNew()
        $serverReady=$false
        while ($reads[0] -or $reads[1] -or !$process.HasExited) {
            if (!$cancelled -and $keyboard.KeyAvailable) {
                $key = $keyboard.ReadKey('NoEcho,IncludeKeyDown,IncludeKeyUp')
                # VK_ESCAPE = 27, VK_Q = 81. Some terminals provide only the character.
                $stopKey = $key.VirtualKeyCode -eq 27 -or $key.VirtualKeyCode -eq 81 -or
                           [int]$key.Character -eq 27 -or [string]$key.Character -match '^[qQйЙ]$'
                if ($key.KeyDown -and $stopKey) {
                    Write-UiText (Get-Text 'StoppingIperf')
                    if($role -eq 'server'){
                        $socketState=Get-ServerSocketState $serverPort $process.Id
                        # An empty snapshot is inconclusive; fall back to the fresh log.
                        if($socketState.Success -and $socketState.SocketFound){
                            $cancelledServerIdle=!$socketState.ActiveConnection
                            $serverReady=$serverReady -or $socketState.Listening
                        }
                    }
                    try {
                        if (!$process.HasExited) { $process.Kill() }
                    } catch { if (!$process.HasExited) { throw } }
                    $cancelled = $true
                }
            }
            $idle = $true
            for ($i = 0; $i -lt 2; $i++) {
                if (!$reads[$i] -or !$reads[$i].IsCompleted) { continue }
                $idle = $false
                $count = $reads[$i].GetAwaiter().GetResult()
                $lines = [Collections.Generic.List[string]]::new()
                if ($count -eq 0) {
                    $reads[$i] = $null
                    if ($pending[$i].Length) { $lines.Add($pending[$i]); $pending[$i] = '' }
                } else {
                    $text = $pending[$i] + [string]::new($chunks[$i], 0, $count)
                    $parts = @($text -split "`n")
                    $pending[$i] = $parts[-1]
                    for ($j = 0; $j -lt $parts.Count - 1; $j++) { $lines.Add($parts[$j].TrimEnd("`r")) }
                    # Preserve long lines exactly in saved output; display them in bounded chunks.
                    if ($lines.Count -eq 0 -and $pending[$i].Length -ge $limits.PendingCharacters) {
                        Write-UiText ('  ' + $pending[$i]) -NoNewline
                        if (!$explicitLog) {
                            $bufferTruncated = (Add-ResultLine $buffer $pending[$i] -NoNewline) -or $bufferTruncated
                            if ($pending[$i] -match '"bits_per_second"\s*:\s*\d') { $hasMeasurement = $true }
                        }
                        $pending[$i] = ''
                    }
                    $reads[$i] = $streams[$i].ReadAsync($chunks[$i], 0, $limits.ReadCharacters)
                }
                foreach ($line in $lines) {
                    if($script:HistoryEnabled -and $role -eq 'server' -and !$explicitLog -and $RunState){
                        if($line -match '\bAccepted connection from '){$historySavedAtIdle=$false}
                        if($line -match '\bServer listening on \d+'){
                            $id=Add-TestHistory $buffer.ToString() server $RunState.ServerConfig $false 0 $bufferTruncated
                            if($id){Add-HistoryId $sessionHistoryIds $id;$historySavedAtIdle=$true}
                        }
                    }
                    Write-UiText "  $line"
                    if($role -eq 'server' -and $line -match '\bServer listening on \d+'){$serverReady=$true}
                    if (!$explicitLog) {
                        $bufferTruncated = (Add-ResultLine $buffer $line) -or $bufferTruncated
                        if (!$hasMeasurement -and $line -match '\d+(?:[.,]\d+)?\s*-\s*\d+(?:[.,]\d+)?\s+sec\s+\d|"bits_per_second"\s*:\s*\d') {
                            $hasMeasurement = $true
                        }
                    }
                }
            }
            if($historyLogState -and (Read-HistoryLog $historyLogState) -gt 0){$idle=$false}
            if($role -eq 'server' -and $RunState -and !$RunState.SettingsSaved){
                if(!$serverReady -and !$process.HasExited -and $listenerTimer.ElapsedMilliseconds -ge $limits.ListenerProbeMilliseconds){
                    $serverReady=Test-ServerListening $RunState.ServerConfig.port $process.Id
                    $listenerTimer.Restart()
                }
                if(($serverReady -or $hasMeasurement) -and (!$RunState.SettingsSaveAttempted -or $settingsSaveTimer.ElapsedMilliseconds -ge $RunState.SettingsRetryMilliseconds)){
                    Invoke-ServerSettingsSave $RunState
                    $settingsSaveTimer.Restart()
                }
            }
            if ($idle) {
                $activeReads = @($reads | Where-Object { $null -ne $_ })
                if ($activeReads.Count) { [void][Threading.Tasks.Task]::WaitAny([Threading.Tasks.Task[]]$activeReads, $limits.ReadWaitMilliseconds) }
                else { [Threading.Thread]::Sleep($limits.ReadWaitMilliseconds) }
            }
        }
        if($historyLogState){while((Read-HistoryLog $historyLogState) -gt 0){}}
        if (!$process.WaitForExit($limits.ExitTimeoutMilliseconds)) { throw (Get-Text 'ProcessExitTimeout') }
        if (!$cancelled) { Write-UiText (Get-Text 'IperfExitCode' @(($($process.ExitCode)))) }
        $code = $process.ExitCode
    } finally {
        try {
            if ($started -and !$process.HasExited) { $process.Kill() }
        } finally {
            $process.Dispose()
            Close-HistoryLog $historyLogState
            if($processJob -ne [IntPtr]::Zero){[IperfTools.UnicodeOutput]::ReleaseProcess($processJob)}
        }
    }
    $loggedOutput=if($explicitLog){Read-NewLogTail $explicitLogPath $initialLogLength}else{''}
    if($role -eq 'server' -and $RunState -and !$RunState.SettingsSaveAttempted -and ($serverReady -or (Test-ServerLogStarted $loggedOutput))){
        # A one-off logged test may finish before the first live listener probe.
        Invoke-ServerSettingsSave $RunState
    }
    $idleServer=if($role -eq 'server' -and $explicitLog){
        if($null -ne $cancelledServerIdle){[bool]$cancelledServerIdle}else{(Get-ServerState $loggedOutput).Idle}
    }else{Test-ServerIdle $buffer $role}
    $interruptedMeasurement = $cancelled -and !$idleServer
    if($RunState -and $role -eq 'server' -and !$cancelled -and !$hasMeasurement -and $code -ne 0){
        $failureText=$buffer.ToString()
        if($explicitLog){$failureText += $loggedOutput}
        $RunState.BindConflict=($failureText -match '(?i)address already in use|only one usage of each socket address|WSAEADDRINUSE|\b10048\b')
    }
    if ($hasMeasurement -and !$explicitLog) {
        try{Show-TestSummary $buffer $cancelled $code $bufferTruncated $role}
        catch{Write-UiText (Get-Text 'SummaryFailed' @($_.Exception.GetBaseException().Message)) -Role muted}
    }
    if ($interruptedMeasurement -and ($hasMeasurement -or $explicitLog)) {
        Write-UiText (Get-Text 'InterruptedNotice')
        if ($explicitLog) { Write-UiText (Get-Text 'IncompleteExplicitLog') }
    }
    if ($bufferTruncated) { Write-UiText (Get-Text 'TruncatedNotice') }
    $profileConfig=if($RunState){if($role -eq 'server'){$RunState.ServerConfig}else{$RunState.ClientConfig}}else{$null}
    if($script:HistoryEnabled -and !$explicitLog){
    $historyText=$buffer.ToString()
    if(!($role -eq 'server' -and $historySavedAtIdle -and $idleServer)){
        $historyCode=if($role -eq 'server' -and $idleServer){0}else{$code}
        $historyLog=''
        $historyStreamStart=$null;$historyLastInterval=$null;$historyGotEnd=$false
        $historyChunks=@(Get-HistoryChunks $historyText $role)
        # Completed text-server tests were already saved at the listening boundaries.
        if($role -eq 'server' -and $sessionHistoryIds.Count -gt 0 -and !$historyText.TrimStart().StartsWith('{')){$historyChunks=@($historyChunks|Select-Object -Last 1)}
        for($historyIndex=0;$historyIndex -lt $historyChunks.Count;$historyIndex++){
            $lastChunk=$historyIndex -eq $historyChunks.Count-1
            $chunkInterrupted=$lastChunk -and $interruptedMeasurement
            $chunkCode=if($lastChunk){$historyCode}else{0}
            if($role -eq 'server' -and $historyChunks[$historyIndex].TrimStart().StartsWith('{')){
                try{$parsedHistory=$historyChunks[$historyIndex]|ConvertFrom-Json;if($null -ne $parsedHistory.end -or $parsedHistory.event -eq 'end'){$chunkInterrupted=$false;$chunkCode=0}}catch{}
            }
            try{
                $streamEvent=$historyChunks[$historyIndex]|ConvertFrom-Json
                if($streamEvent.event -eq 'start'){$historyStreamStart=$streamEvent.data;$historyLastInterval=$null;$historyGotEnd=$false;continue}
                if($streamEvent.event -eq 'interval'){$historyLastInterval=$historyChunks[$historyIndex];continue}
                if($streamEvent.event -eq 'end'){$historyGotEnd=$true}
            }catch{}
            $id=Add-TestHistory $historyChunks[$historyIndex] $role $profileConfig $chunkInterrupted $chunkCode $bufferTruncated $historyLog -StreamStart $historyStreamStart
            if($id){Add-HistoryId $sessionHistoryIds $id}
        }
        if($interruptedMeasurement -and !$historyGotEnd -and $historyLastInterval){
            $id=Add-TestHistory $historyLastInterval $role $profileConfig $true $code $bufferTruncated $historyLog -StreamStart $historyStreamStart
            Add-HistoryId $sessionHistoryIds $id
        }
    }
    }
    if($script:HistoryEnabled -and $historyLogState){Finish-HistoryLog $historyLogState $interruptedMeasurement $code}
    $savedLog=$null
    if ($explicitLog -or !$hasMeasurement) {
        if (!$cancelled -and !($RunState -and $RunState.BindConflict)) {
            if($profileConfig){$savedLog=Request-ResultSave $buffer $role -NoResult -ProfileConfig $profileConfig -ExitCode $code -keyboard $keyboard -Cancelled:$cancelled}
            else{Wait-ForKey}
        }
    } else {
        $savedLog=Request-ResultSave $buffer $role -Interrupted:$interruptedMeasurement -Truncated:$bufferTruncated -keyboard $keyboard -ProfileConfig $profileConfig -ExitCode $code -Cancelled:$cancelled
    }
    if($savedLog){Set-HistoryLog $sessionHistoryIds.ToArray() $savedLog}
    if ($cancelled) { return 130 }
    return $code
}

function Show-ConnectionExamples([int]$port, $network) {
    $bind = $network.Bind
    $family = if ($network.Dual) { 'InterNetwork' } else { $network.Address.AddressFamily }
    if ($bind -and $bind -notin '0.0.0.0','::') {
        Write-UiText "  iperf3.exe -c $bind -p $port"
        Write-UiText ''
        return
    }
    try {
        foreach ($nic in [Net.NetworkInformation.NetworkInterface]::GetAllNetworkInterfaces()) {
            if ($nic.OperationalStatus -ne 'Up') { continue }
            foreach ($entry in $nic.GetIPProperties().UnicastAddresses) {
                $ip = $entry.Address
                if ($ip.AddressFamily -ne $family -or [Net.IPAddress]::IsLoopback($ip)) { continue }
                Write-UiText ('  {0,-15} ({1})' -f $ip,$nic.Name)
                Write-UiText "    iperf3.exe -c $ip -p $port"
                Write-UiText ''
            }
        }
    } catch { Write-Warning (Get-Text 'InterfaceAddressesError' @(($_))) }
}

function Read-ClientSettings {
    if (!(Test-Path -LiteralPath $settings -PathType Leaf)) { return }
    try {
        if((Get-Item -LiteralPath $settings).Length -gt (Get-ToolLimits).SettingsBytes){throw (Get-Text 'ClientSettingsFormatError')}
        $saved = Get-Content -LiteralPath $settings -Raw -Encoding UTF8 | ConvertFrom-Json
        if ($saved -is [array] -or $saved.server -isnot [string] -or
            [string]::IsNullOrWhiteSpace($saved.port) -or
            ($null -ne $saved.options -and $saved.options -isnot [string])) {
            throw (Get-Text 'ClientSettingsFormatError')
        }
        Test-Address $saved.server
        $saved.port = Get-Port $saved.port
        $null = Get-NetworkOptions @(Get-Options $saved.options)
        return $saved
    } catch {
        Write-Warning (Get-Text 'ClientSettingsReadError' @(($_)))
        Wait-ForKey
    }
}

function Save-ClientSettings($client) {
    $tmp = Join-Path $root ([guid]::NewGuid().ToString('N') + '.tmp')
    try {
        [void][IO.Directory]::CreateDirectory($root)
        [IO.File]::WriteAllText($tmp, ($client | ConvertTo-Json))
        if ([IO.File]::Exists($settings)) {
            [IO.File]::Replace($tmp, $settings, [System.Management.Automation.Language.NullString]::Value)
        } else {
            [IO.File]::Move($tmp, $settings)
        }
    } catch {
        Write-Warning (Get-Text 'ClientSettingsSaveError' @(($_)))
    } finally {
        if ([IO.File]::Exists($tmp)) { [IO.File]::Delete($tmp) }
    }
}

function Read-ServerSettings {
    $path=Join-Path $root 'server.json'
    if (![IO.File]::Exists($path)) { return $null }
    try {
        if ((Get-Item -LiteralPath $path).Length -gt (Get-ToolLimits).SettingsBytes) { throw (Get-Text 'ServerSettingsFormatError') }
        $text=[IO.File]::ReadAllText($path).Trim()
        if (!$text.StartsWith('{')) { throw (Get-Text 'ServerSettingsFormatError') }
        $saved=$text | ConvertFrom-Json
        if ([string]::IsNullOrWhiteSpace($saved.port) -or
            ($null -ne $saved.options -and $saved.options -isnot [string])) { throw (Get-Text 'ServerSettingsFormatError') }
        $number=Get-Port ([string]$saved.port)
        $null=Get-NetworkOptions @(Get-Options $saved.options)
        return [pscustomobject]@{port=$number;options=[string]$saved.options}
    } catch { Write-Warning (Get-Text 'ServerSettingsReadError' @($_.Exception.Message));Wait-ForKey;return $null }
}

function Save-ServerSettings($server,[switch]$Quiet) {
    $tmp=Join-Path $root ([guid]::NewGuid().ToString('N')+'.tmp')
    try {
        [void][IO.Directory]::CreateDirectory($root)
        $path=Join-Path $root 'server.json'
        [IO.File]::WriteAllText($tmp,($server|ConvertTo-Json))
        if ([IO.File]::Exists($path)) { [IO.File]::Replace($tmp,$path,[Management.Automation.Language.NullString]::Value) }
        else { [IO.File]::Move($tmp,$path) }
        return $true
    } catch {
        if(!$Quiet){Write-UiText (Get-Text 'ServerSettingsSaveError' @($_.Exception.Message)) -Role muted}
        return $false
    }
    finally { if([IO.File]::Exists($tmp)){try{[IO.File]::Delete($tmp)}catch{}} }
}

function Read-ServerForm($previous) {
    $editing=$null -ne $previous
    $port=if($editing){[int]$previous.port}else{(Get-ToolLimits).DefaultPort}
    $line=if($editing){[string]$previous.options}else{''}
    $step=0
    Write-UiText (Get-Text 'ServerNavigationHint')
    while($true){
        if($step -eq 0){
            $value=Read-OptionLine (Get-Text 'ServerSetupPortPrompt' @($port))
            if($null -eq $value){return $null}
            try{if($value){$port=Get-Port $value};$step=1}
            catch{Write-UiText (Get-Text 'ServerSetupPortError' @($_))}
        }else{
            $value=Read-Options 'server' $line -Editing:($editing -or !!$line)
            if($null -eq $value){$step=0;continue}
            return [ordered]@{port=$port;options=$value}
        }
    }
}

function Show-RolePanel([ValidateSet('client','server')][string]$role, $last) {
    $items=if($role -eq 'client'){@('NewClientAction','RepeatClientAction','EditClientAction')}else{@('NewServerAction','RepeatServerAction','EditServerAction')}
    $rows=@((Get-Text $items[0]))
    for($i=1;$i -lt 3;$i++){
        $rows += [pscustomobject]@{Text=(Get-Text $items[$i]);Role=$(if($last){'normal'}else{'muted'})}
    }
    $rows += ''
    if($last){
        $details=if($role -eq 'client'){Get-Text 'LastClientDetails' @((Format-Endpoint $last.server $last.port))}else{Get-Text 'LastServerDetails' @($last.port)}
        $options=if($last.options){[string]$last.options}else{Get-Text 'DefaultValue'}
        $rows += [pscustomobject]@{Text=$details;Role='muted';Clip=$true}
        $rows += [pscustomobject]@{Text=(Get-Text 'LastRoleOptions' @($options));Role='muted';Clip=$true}
    }else{
        $notice=if($script:RoleNoticeRole -eq $role -and $script:RoleNoticeText){$script:RoleNoticeText}else{Get-Text 'NoSavedRole'}
        $rows += [pscustomobject]@{Text=$notice;Role='muted';Clip=$true}
    }
    $title=if($role -eq 'client'){'ClientMenuTitle'}else{'ServerMenuTitle'}
    Write-UiPanel (Get-Text $title) $rows
}

function Invoke-ClientSession($client) {
    Test-Address $client.server
    $port=Get-Port ([string]$client.port)
    $testOptions=@(Get-Options $client.options)
    $null=Get-NetworkOptions $testOptions
    $endpoint=Format-Endpoint $client.server $port
    $Host.UI.RawUI.WindowTitle="iperf3 client $endpoint"
    Show-Header 'IPERF3 CLIENT'
    Write-UiText (Get-Text 'ConnectingTo' @($endpoint))
    if($client.options){Write-UiText (Get-Text 'ClientArgumentsLabel' @($client.options))}
    Write-UiText (Get-TestModeLine $client.server $testOptions) -Role accent
    Write-UiText ''
    return Invoke-Test (@('-c',$client.server,'-p',"$port")+$testOptions) -RunState @{ClientConfig=[ordered]@{server=$client.server;port=$port;options=[string]$client.options}}
}

function Invoke-ServerSession([int]$port,[string]$optionsLine) {
    $serverOptions=@(Get-Options $optionsLine)
    $network=Get-NetworkOptions $serverOptions
    $attempt=0
    while($true){
        try{
            $selectedPort=Select-ServerPort $port $network
            if($null -eq $selectedPort){return 0}
            $port=$selectedPort
        }catch{
            Write-UiText (Get-Text 'PortCheckError' @($_))
            Write-UiText (Get-Text 'PortCheckFallback')
            if($null -eq (Read-OptionLine (Get-Text 'PortCheckChoice'))){return 0}
        }
        $Host.UI.RawUI.WindowTitle="iperf3 server :$port"
        Show-Header 'IPERF3 SERVER'
        Write-UiText (Get-Text 'HostNameLabel' @($env:COMPUTERNAME))
        Write-UiText (Get-Text 'PortLabel' @($port))
        if($optionsLine){Write-UiText (Get-Text 'ServerArgumentsLabel' @($optionsLine))}
        Write-UiText ''
        Show-ConnectionExamples $port $network
        $state=@{ServerConfig=[ordered]@{port=$port;options=$optionsLine}}
        $result=Invoke-Test (@('-s','-p',"$port")+$serverOptions) -RunState $state
        if(!$state.BindConflict){return $result}
        $attempt++
        if($attempt -ge (Get-ToolLimits).BindRetries){Write-UiText (Get-Text 'BindRetriesExceeded');Wait-ForKey;return $result}
        Write-UiText (Get-Text 'BindRaceRetry')
    }
}

function Invoke-RoleAction([ValidateSet('client','server')][string]$role,[ValidateSet('new','repeat','edit')][string]$action) {
    if($role -eq 'client' -and (Test-ClientWindowOpen)){
        Write-UiText (Get-Text 'ClientWindowOpen') -Role muted;Wait-ForKey;return
    }
    $last=if($role -eq 'client'){Read-ClientSettings}else{Read-ServerSettings}
    if($action -ne 'new' -and !$last){
        $script:RoleNoticeRole=$role
        $script:RoleNoticeText=Get-Text $(if($role -eq 'client'){'NoClientHistory'}else{'NoServerHistory'})
        return
    }
    if($action -in 'new','edit'){
        Show-Header "IPERF3 TOOLS $env:IPERF_TOOL_VERSION"
        $previous=if($action -eq 'edit'){$last}else{$null}
        $candidate=if($role -eq 'client'){Read-ClientForm $previous}else{Read-ServerForm $previous}
        if($null -eq $candidate){return}
        $last=$candidate
    }
    Start-RoleSession $role $last
}

function Get-ProfileName([string]$name) {
    $name=$name.Trim()
    if(!$name -or $name.Length -gt (Get-ToolLimits).ProfileNameCharacters -or $name -match '[\x00-\x1f\x7f-\x9f]'){
        throw (Get-Text 'ProfileNameError' @((Get-ToolLimits).ProfileNameCharacters))
    }
    return $name
}

function ConvertTo-ProfileConfig([string]$role,$config) {
    if($role -cnotin 'client','server' -or $null -eq $config -or $config -is [array] -or
        [string]::IsNullOrWhiteSpace([string]$config.port) -or
        ($null -ne $config.options -and $config.options -isnot [string])){throw (Get-Text 'ProfilesFormatError')}
    $port=Get-Port ([string]$config.port)
    $line=[string]$config.options
    if($line.Length -gt (Get-ToolLimits).ProfileOptionsCharacters){throw (Get-Text 'ProfilesFormatError')}
    $null=Get-NetworkOptions @(Get-Options $line)
    if($role -eq 'client'){
        if($config.server -isnot [string]){throw (Get-Text 'ProfilesFormatError')}
        Test-Address $config.server
        return [pscustomobject][ordered]@{server=$config.server;port=$port;options=$line}
    }
    return [pscustomobject][ordered]@{port=$port;options=$line}
}

function ConvertTo-SavedProfile($profile) {
    if($null -eq $profile -or $profile -is [array] -or $profile.id -isnot [string] -or
        $profile.id -cnotmatch '^[a-f0-9]{32}$' -or $profile.name -isnot [string]){throw (Get-Text 'ProfilesFormatError')}
    $name=Get-ProfileName $profile.name
    $config=ConvertTo-ProfileConfig $profile.role $profile.config
    return [pscustomobject][ordered]@{id=$profile.id;name=$name;role=[string]$profile.role;config=$config}
}

function Read-Profiles([switch]$Strict) {
    $path=Join-Path $root 'profiles.json'
    if(![IO.File]::Exists($path)){return [pscustomobject]@{version=1;items=@()}}
    if((Get-Item -LiteralPath $path).Length -gt (Get-ToolLimits).ProfilesBytes){throw (Get-Text 'ProfilesFormatError')}
    try{
        $text=[IO.File]::ReadAllText($path).Trim()
        if(!$text.StartsWith('{')){throw (Get-Text 'ProfilesFormatError')}
        $saved=$text|ConvertFrom-Json
        if($saved.version -isnot [int] -or $saved.version -ne 1 -or $saved.items -isnot [array] -or
            $saved.items.Count -gt (Get-ToolLimits).ProfilesCount){throw (Get-Text 'ProfilesFormatError')}
        $items=[Collections.Generic.List[object]]::new();$ids=@{};$names=@{};$damaged=0
        foreach($item in $saved.items){
            try{
            $profile=ConvertTo-SavedProfile $item
            $nameKey=$profile.role+':'+$profile.name
            if($ids.ContainsKey($profile.id) -or $names.ContainsKey($nameKey)){throw (Get-Text 'ProfilesFormatError')}
            $ids[$profile.id]=$true;$names[$nameKey]=$true;$items.Add($profile)
            }catch{$damaged++}
        }
        if($Strict -and $damaged){throw (Get-Text 'ProfilesDamagedNotice' @($damaged))}
        $document=[pscustomobject]@{version=1;items=@($items.ToArray())}
        if(!$Strict){$document|Add-Member NoteProperty DamagedCount $damaged}
        return $document
    }catch{throw (Get-Text 'ProfilesReadError' @($_.Exception.Message))}
}

function Get-ProfileSignature($profile) {
    return ((ConvertTo-SavedProfile $profile)|ConvertTo-Json -Depth 4 -Compress)
}

function Invoke-ProfileUpdate([scriptblock]$update) {
    $mutex=[Threading.Mutex]::new($false,'Local\iperf-tools-profiles')
    $owned=$false;$tmp=$null
    try{
        try{$owned=$mutex.WaitOne((Get-ToolLimits).PreferenceLockMilliseconds)}catch [Threading.AbandonedMutexException]{$owned=$true}
        if(!$owned){throw (Get-Text 'ProfilesLockError')}
        $document=Read-Profiles -Strict
        $null=& $update $document
        $json=$document|ConvertTo-Json -Depth 5
        if([Text.Encoding]::UTF8.GetByteCount($json) -gt (Get-ToolLimits).ProfilesBytes){throw (Get-Text 'ProfilesLimitError')}
        [void][IO.Directory]::CreateDirectory($root)
        $path=Join-Path $root 'profiles.json';$tmp=Join-Path $root ([guid]::NewGuid().ToString('N')+'.tmp')
        [IO.File]::WriteAllText($tmp,$json)
        if([IO.File]::Exists($path)){[IO.File]::Replace($tmp,$path,[Management.Automation.Language.NullString]::Value)}
        else{[IO.File]::Move($tmp,$path)}
    }finally{
        try{if($tmp -and [IO.File]::Exists($tmp)){[IO.File]::Delete($tmp)}}
        finally{if($owned){$mutex.ReleaseMutex()};$mutex.Dispose()}
    }
}

function Set-SavedProfile($profile,$expected=$null) {
    $candidate=ConvertTo-SavedProfile $profile
    Invoke-ProfileUpdate {
        param($document)
        $existing=@($document.items|Where-Object id -eq $candidate.id)
        if($expected){
            if($candidate.role -cne $expected.role){throw (Get-Text 'ProfilesFormatError')}
            if($expected.id -ne $candidate.id -or $existing.Count -ne 1 -or
                (Get-ProfileSignature $existing[0]) -cne (Get-ProfileSignature $expected)){throw (Get-Text 'ProfileChangedError')}
        }elseif($existing.Count){throw (Get-Text 'ProfileChangedError')}
        if(@($document.items|Where-Object {$_.id -ne $candidate.id -and $_.role -eq $candidate.role -and $_.name -eq $candidate.name}).Count){throw (Get-Text 'ProfileExistsError')}
        if(!$existing.Count -and $document.items.Count -ge (Get-ToolLimits).ProfilesCount){throw (Get-Text 'ProfilesLimitError')}
        $document.items=@($document.items|Where-Object id -ne $candidate.id)+@($candidate)
    }
}

function Remove-SavedProfile($expected) {
    $expected=ConvertTo-SavedProfile $expected
    Invoke-ProfileUpdate {
        param($document)
        $existing=@($document.items|Where-Object id -eq $expected.id)
        if($existing.Count -ne 1 -or (Get-ProfileSignature $existing[0]) -cne (Get-ProfileSignature $expected)){throw (Get-Text 'ProfileChangedError')}
        $document.items=@($document.items|Where-Object id -ne $expected.id)
    }
}

function Get-ProfilePage([object[]]$items,[int]$page=0) {
    $sorted=@($items|Sort-Object @{Expression={if($_.role -eq 'client'){0}else{1}}},name)
    $size=(Get-ToolLimits).ProfilesPageItems
    $pages=[Math]::Max(1,[int][Math]::Ceiling($sorted.Count/[double]$size))
    $page=[Math]::Max(0,[Math]::Min($page,$pages-1))
    return [pscustomobject]@{Index=$page;Pages=$pages;Items=@($sorted|Select-Object -Skip ($page*$size) -First $size)}
}

function Get-ProfileDetails($profile) {
    $options=if($profile.config.options){$profile.config.options}else{Get-Text 'DefaultValue'}
    if($profile.role -eq 'client'){return Get-Text 'ProfileClientDetails' @((Format-Endpoint $profile.config.server $profile.config.port),$options)}
    return Get-Text 'ProfileServerDetails' @($profile.config.port,$options)
}

function Write-ProfilePage($view) {
    if(!$view.Items.Count){Write-UiPanel (Get-Text 'ProfilesTitle') @([pscustomobject]@{Text=(Get-Text 'NoProfiles');Role='muted'});return}
    $number=0
    foreach($role in @('client','server')){
        $rows=[Collections.Generic.List[object]]::new()
        foreach($profile in $view.Items){
            if($profile.role -ne $role){continue}
            $number++
            $rows.Add([pscustomobject]@{Text=('{0}. {1}' -f $number,$profile.name);Clip=$true})
            $rows.Add([pscustomobject]@{Text=(Get-ProfileDetails $profile);Role='muted';Clip=$true})
        }
        if($rows.Count){
            if($number -gt $rows.Count/2){Write-UiText ''}
            $title=if($role -eq 'client'){'ClientMenuTitle'}else{'ServerMenuTitle'}
            Write-UiPanel (Get-Text $title) $rows.ToArray()
        }
    }
}

function Read-ProfileName([string]$current='', [switch]$Saving) {
    while($true){
        $prompt=if($current){Get-Text 'EditProfileNamePrompt' @($current)}elseif($Saving){Get-Text 'SaveProfileNamePrompt'}else{Get-Text 'ProfileNamePrompt'}
        $value=Read-OptionLine $prompt
        if($null -eq $value){return $null}
        if($current -and [string]::IsNullOrWhiteSpace($value)){return $current}
        try{return Get-ProfileName $value}catch{Write-UiText $_.Exception.Message -Role muted}
    }
}

function Confirm-ProfileAction([string]$questionKey,$profile,$replacement=$null) {
    Show-Header (Get-Text 'ProfilesTitle')
    if($replacement){
        Write-UiPanel (Get-Text 'PreviousProfileTitle') @($profile.name,(Get-ProfileDetails $profile))
        Write-UiText ''
        Write-UiPanel (Get-Text 'ReplacementProfileTitle') @($replacement.name,(Get-ProfileDetails $replacement))
    }else{Write-UiPanel $profile.name @([pscustomobject]@{Text=(Get-ProfileDetails $profile);Role='muted';Clip=$true})}
    Write-UiText ''
    Write-UiText (Get-Text $questionKey @($profile.name))
    Write-UiText ''
    Write-UiPanel (Get-Text 'MenuSectionTitle') @((Get-Text 'ConfirmProfileAction'),(Get-Text 'CancelProfileAction'))
    Show-BackHint
    return ((Read-MenuChoice) -eq '1')
}

function Save-LastProfile {
    $notice=''
    while($true){
        Show-Header (Get-Text 'SaveProfileTitle')
        Write-UiPanel (Get-Text 'MenuSectionTitle') @((Get-Text 'SaveClientProfileItem'),(Get-Text 'SaveServerProfileItem'))
        if($notice){Write-UiText '';Write-UiText ('  '+$notice) -Role muted}
        Show-BackHint
        $choice=Read-MenuChoice
        if($null -eq $choice){return $null}
        $role=if($choice -eq '1'){'client'}else{'server'}
        $config=if($role -eq 'client'){Read-ClientSettings}else{Read-ServerSettings}
        if(!$config){$notice=Get-Text $(if($role -eq 'client'){'NoClientHistory'}else{'NoServerHistory'});continue}
        $notice=Save-ConfigurationProfile $role $config -Edit
        if($notice){return $notice}
    }
}

function Save-ConfigurationProfile([ValidateSet('client','server')][string]$role,$config,[switch]$Edit) {
    $store=Read-Profiles
    if($store.DamagedCount){throw (Get-Text 'ProfilesDamagedNotice' @($store.DamagedCount))}
    $config=ConvertTo-ProfileConfig $role $config
    $candidate=[pscustomobject]@{id=[guid]::NewGuid().ToString('N');name='';role=$role;config=$config}
    $roleTitle=Get-Text $(if($role -eq 'client'){'ClientMenuTitle'}else{'ServerMenuTitle'})
    if($Edit){
        while($true){
            Show-Header (Get-Text 'SaveProfileTitle')
            Write-UiPanel $roleTitle @([pscustomobject]@{Text=(Get-ProfileDetails $candidate);Role='muted';Clip=$true})
            Write-UiText ''
            Write-UiPanel (Get-Text 'MenuSectionTitle') @((Get-Text 'SaveProfileItem'),(Get-Text 'EditBeforeSavingProfileItem'))
            Write-UiText ''
            Write-UiPanel (Get-Text 'ControlsTitle') @([pscustomobject]@{Text=(Get-Text 'ProfileSaveControls');Role='muted'})
            $choice=Read-MenuChoice -DefaultChoice '1'
            if($null -eq $choice){return $null}
            if($choice -eq '1'){break}
            if($choice -eq '2'){
                Show-Header (Get-Text 'ProfileSettingsTitle')
                $edited=if($role -eq 'client'){Read-ClientForm $candidate.config}else{Read-ServerForm $candidate.config}
                if($null -ne $edited){$candidate.config=ConvertTo-ProfileConfig $role $edited}
            }
        }
    }
    Show-Header (Get-Text 'SaveProfileTitle')
    Write-UiPanel $roleTitle @([pscustomobject]@{Text=(Get-ProfileDetails $candidate);Role='muted';Clip=$true})
    Write-UiText ''
    $name=Read-ProfileName -Saving
    if($null -eq $name){return $null}
    $candidate.name=$name
    $document=Read-Profiles
    $existing=@($document.items|Where-Object {$_.role -eq $role -and $_.name -eq $name})
    $expected=$null
    if($existing.Count){
        if(!(Confirm-ProfileAction 'ReplaceProfileQuestion' $existing[0] $candidate)){return $null}
        $candidate.id=$existing[0].id;$expected=$existing[0]
    }
    Set-SavedProfile $candidate $expected
    return Get-Text 'ProfileSaved' @($name)
}

function Read-ProfileSelection([switch]$Actions,[string]$Notice='') {
    $page=0
    while($true){
        $document=Read-Profiles
        $view=Get-ProfilePage $document.items $page;$page=$view.Index
        $title=if($Actions){'ProfilesTitle'}else{'ChooseProfileTitle'}
        Show-Header (Get-Text $title)
        Write-ProfilePage $view
        if($document.DamagedCount){Write-UiText '';Write-UiText (Get-Text 'ProfilesDamagedNotice' @($document.DamagedCount)) -Role muted}
        if($Actions){
            Write-UiText ''
            $actionRole=if($document.DamagedCount){'muted'}else{'normal'}
            $canSaveLast=[bool]((Read-ClientSettings) -or (Read-ServerSettings))
            $saveRole=if($canSaveLast){$actionRole}else{'muted'}
            Write-UiPanel (Get-Text 'MenuSectionTitle') @([pscustomobject]@{Text=(Get-Text 'SaveLastProfileItem');Role=$saveRole},[pscustomobject]@{Text=(Get-Text 'ManageProfilesItem');Role=$actionRole})
        }
        if($Notice){Write-UiText '';Write-UiText ('  '+$Notice) -Role muted}
        Write-UiText ''
        $controls=@()
        if($Actions -and $view.Items.Count){$controls+=Get-Text 'ProfileLaunchHint'}
        if($view.Pages -gt 1){$controls+=Get-Text 'ProfilePageHint' @(($page+1),$view.Pages)}
        $controls+=Get-Text 'BackHint'
        Write-UiPanel (Get-Text 'ControlsTitle') @($controls|ForEach-Object{[pscustomobject]@{Text=$_;Role='muted'}})
        $choice=Read-MenuChoice -Paged:($view.Pages -gt 1)
        $Notice=''
        if($null -eq $choice){return $null}
        if($choice -eq 'previous'){$page=($page+$view.Pages-1)%$view.Pages;continue}
        if($choice -eq 'next'){$page=($page+1)%$view.Pages;continue}
        try{
            if($Actions -and $choice -eq '7' -and !$canSaveLast){$Notice=Get-Text 'NoSavedRole';continue}
            if($Actions -and $document.DamagedCount -and $choice -in '7','8'){$Notice=Get-Text 'ProfilesDamagedNotice' @($document.DamagedCount);continue}
            if($Actions -and $choice -eq '7'){$Notice=Save-LastProfile;continue}
            if($Actions -and $choice -eq '8'){
                if(!$document.items.Count){$Notice=Get-Text 'NoProfiles';continue}
                $Notice=Show-ProfileManagement;continue
            }
            $index=[int]$choice-1
            if($index -ge 0 -and $index -lt $view.Items.Count){return $view.Items[$index]}
        }catch{$Notice=Get-Text 'ProfileActionError' @($_.Exception.Message)}
    }
}

function Show-ProfileManagement {
    $profile=Read-ProfileSelection
    if($null -eq $profile){return $null}
    Show-Header (Get-Text 'ManageProfilesTitle')
    Write-UiPanel $profile.name @([pscustomobject]@{Text=(Get-ProfileDetails $profile);Role='muted';Clip=$true})
    Write-UiText ''
    Write-UiPanel (Get-Text 'MenuSectionTitle') @((Get-Text 'EditProfileItem'),(Get-Text 'RenameProfileItem'),(Get-Text 'DeleteProfileItem'))
    Show-BackHint
    $choice=Read-MenuChoice
    if($null -eq $choice){return $null}
    $candidate=ConvertTo-SavedProfile $profile
    switch($choice){
        '1'{
            Show-Header (Get-Text 'EditProfileTitle' @($profile.name))
            $config=if($profile.role -eq 'client'){Read-ClientForm $profile.config}else{Read-ServerForm $profile.config}
            if($null -eq $config){return $null}
            $candidate.config=ConvertTo-ProfileConfig $profile.role $config
            if(!(Confirm-ProfileAction 'SaveProfileQuestion' $candidate)){return $null}
            Set-SavedProfile $candidate $profile
            return Get-Text 'ProfileSaved' @($profile.name)
        }
        '2'{
            Show-Header (Get-Text 'RenameProfileTitle')
            $name=Read-ProfileName $profile.name
            if($null -eq $name -or $name -ceq $profile.name){return $null}
            $candidate.name=$name;Set-SavedProfile $candidate $profile
            return Get-Text 'ProfileRenamed' @($name)
        }
        '3'{
            if(!(Confirm-ProfileAction 'DeleteProfileQuestion' $profile)){return $null}
            Remove-SavedProfile $profile
            return Get-Text 'ProfileDeleted' @($profile.name)
        }
    }
}

function Show-Profiles {
    $profile=Read-ProfileSelection -Actions
    if($null -eq $profile){return}
    Start-RoleSession $profile.role (ConvertTo-ProfileConfig $profile.role $profile.config)
}

function Test-ClientWindowOpen {
    if(!$script:ClientWindow){return $false}
    if(!$script:ClientWindow.HasExited){return $true}
    $script:ClientWindow.Dispose();$script:ClientWindow=$null
    return $false
}

function Start-RoleSession([ValidateSet('client','server')][string]$role,$configuration) {
    if($role -eq 'client' -and (Test-ClientWindowOpen)){
        Write-UiText (Get-Text 'ClientWindowOpen') -Role muted;Wait-ForKey;return
    }
    if($role -eq 'server'){
        if($script:ServerSeparateWindow){
            $env:IPERF_TOOL_ARGS=[string]$configuration.options
            Start-Process $env:ComSpec -ArgumentList ('/d /v:off /s /c ""%IPERF_TOOL_FILE%" --server '+$configuration.port+'"')
        }else{$null=Invoke-ServerSession $configuration.port $configuration.options}
    }else{
        if($script:ClientSeparateWindow){
            $env:IPERF_TOOL_CLIENT=$configuration|ConvertTo-Json -Compress
            try{$script:ClientWindow=Start-Process $env:ComSpec -ArgumentList '/d /v:off /s /c ""%IPERF_TOOL_FILE%" --client"' -PassThru}
            finally{$env:IPERF_TOOL_CLIENT=$null}
        }
        Save-ClientSettings $configuration
        if(!$script:ClientSeparateWindow){$null=Invoke-ClientSession $configuration}
    }
}

function Add-HistoryId([Collections.Generic.List[string]]$ids,[string]$id) {
    if(!$id){return}
    $ids.Add($id)
    $extra=$ids.Count-(Get-ToolLimits).HistoryCount
    if($extra -gt 0){$ids.RemoveRange(0,$extra)}
}

function New-HistoryLogState([string]$path,[long]$offset,[string]$role,$config,[bool]$json,[Collections.Generic.List[string]]$ids) {
    return @{
        Path=[IO.Path]::GetFullPath($path);Offset=$offset;Role=$role;Config=$config;Json=$json;Ids=$ids
        Stream=$null;Decoder=[Text.Encoding]::UTF8.GetDecoder();Bytes=[byte[]]::new(4096);Chars=[char[]]::new(8192)
        Buffer=[Text.StringBuilder]::new();Pending='';Truncated=$false;Depth=0;InString=$false;Escape=$false;Failed=$false
        BytePosition=$offset;LineOffset=$offset;LineEnd=$offset;RecordStart=$offset;RecordEnd=$offset
        StreamStart=$null;StreamStartOffset=-1L;StreamInterval=$null;StreamIntervalEnd=-1L;ClientStreamEnd=$null;LastReadError=''
    }
}

function Complete-HistoryLogTest([hashtable]$state,[bool]$cancelled,[int]$code) {
    if($state.Buffer.Length){
        $id=Add-TestHistory $state.Buffer.ToString() $state.Role $state.Config $cancelled $code $state.Truncated $state.Path -LogStart $state.RecordStart -LogEnd $state.RecordEnd
        Add-HistoryId $state.Ids $id
    }
    $null=$state.Buffer.Clear();$state.Truncated=$false
}

function Add-HistoryLogBuffer([hashtable]$state,[string]$text) {
    $state.Truncated=(Add-ResultLine $state.Buffer $text (Get-ToolLimits).HistoryInputCharacters -NoNewline) -or $state.Truncated
}

function Add-HistoryLogLine([hashtable]$state,[string]$line) {
    if($state.Role -eq 'server'){
        if($line -match '\bServer listening on \d+'){
            $state.RecordEnd=$state.LineOffset
            Complete-HistoryLogTest $state $false 0
            $state.RecordStart=$state.LineEnd
            return
        }
        if($line -match '\bAccepted connection from '){$state.RecordEnd=$state.LineOffset;Complete-HistoryLogTest $state $false 0;$state.RecordStart=$state.LineOffset}
    }
    Add-HistoryLogBuffer $state ($line+"`n")
    $state.RecordEnd=$state.LineEnd
}

function ConvertFrom-IperfJsonOutput([string]$text) {
    try{$single=$text|ConvertFrom-Json;if(!$single.event){return $single}}catch{}
    $start=$null;$end=$null
    foreach($part in @(Get-HistoryChunks $text server)){
        try{$event=$part|ConvertFrom-Json}catch{continue}
        if($event.event -eq 'start'){$start=$event.data;$end=$null}
        elseif($event.event -eq 'end'){$end=$event.data}
    }
    if(!$end){return $null}
    if(!$start){$start=@{test_start=@{bidir=($null -ne $end.sum_received_bidir_reverse -or $null -ne $end.sum_sent_bidir_reverse)}}}
    return [pscustomobject]@{start=$start;end=$end}
}

function Get-HistoryRangeHash([string]$path,[long]$start,[long]$end,[IO.Stream]$stream=$null) {
    if($start -lt 0 -or $end -le $start -or $end-$start -gt (Get-ToolLimits).HistoryRangeBytes){return ''}
    $owned=$false;$hash=$null
    try{
        if(!$stream){$stream=[IO.File]::Open($path,[IO.FileMode]::Open,[IO.FileAccess]::Read,([IO.FileShare]::ReadWrite -bor [IO.FileShare]::Delete));$owned=$true}
        if($stream.Length -lt $end){return ''}
        $null=$stream.Seek($start,[IO.SeekOrigin]::Begin);$left=$end-$start;$bytes=[byte[]]::new(65536)
        $hash=[Security.Cryptography.SHA256]::Create()
        while($left -gt 0){
            $read=$stream.Read($bytes,0,[int][Math]::Min($bytes.Length,$left));if(!$read){return ''}
            $null=$hash.TransformBlock($bytes,0,$read,$bytes,0);$left-=$read
        }
        $null=$hash.TransformFinalBlock([byte[]]::new(0),0,0)
        return [BitConverter]::ToString($hash.Hash).Replace('-','')
    }catch{return ''}finally{if($hash){$hash.Dispose()};if($owned -and $stream){$stream.Dispose()}}
}

function Read-HistoryResult($entry) {
    $stream=$null
    try{
        if($entry.log -and $null -ne $entry.logStart -and $null -ne $entry.logEnd -and $entry.logHash -match '^[A-Fa-f0-9]{64}$'){
            # Keep one read-only handle through verification and reading, so the file cannot change between them.
            $stream=[IO.File]::Open($entry.log,[IO.FileMode]::Open,[IO.FileAccess]::Read,[IO.FileShare]::Read)
            $hash=Get-HistoryRangeHash $entry.log $entry.logStart $entry.logEnd $stream
            if($hash -and $hash -ceq $entry.logHash){
                $start=[Math]::Max([long]$entry.logStart,[long]$entry.logEnd-(Get-ToolLimits).ErrorTailBytes)
                $null=$stream.Seek($start,[IO.SeekOrigin]::Begin);$bytes=[byte[]]::new([int]($entry.logEnd-$start));$read=0
                while($read -lt $bytes.Length){$n=$stream.Read($bytes,$read,$bytes.Length-$read);if(!$n){break};$read+=$n}
                if($read -eq $bytes.Length){
                    $text=[Text.Encoding]::UTF8.GetString($bytes)
                    if($start -gt $entry.logStart){$text=(Get-Text 'ResultExcerptNotice')+"`n`n"+$text}
                    return $text
                }
            }
        }
    }catch{}finally{if($stream){$stream.Dispose()}}
    $notice=if($entry.log -and ![IO.File]::Exists($entry.log)){Get-Text 'HistoryLogMissing'}else{Get-Text 'HistoryOwnExcerpt'}
    return $notice+"`n`n"+$entry.output
}

function Publish-HistoryJsonObject([hashtable]$state) {
    $text=$state.Buffer.ToString()
    try{$parsed=$text|ConvertFrom-Json}catch{$parsed=$null}
    if($parsed -and $parsed.event){
        if($parsed.event -eq 'start'){$state.StreamStart=$parsed.data;$state.StreamStartOffset=$state.RecordStart;$state.StreamInterval=$null}
        elseif($parsed.event -eq 'interval'){$state.StreamInterval=$text;$state.StreamIntervalEnd=$state.RecordEnd}
        elseif($parsed.event -eq 'end'){
            $start=if($state.StreamStartOffset -ge 0){$state.StreamStartOffset}else{$state.RecordStart}
            if($state.Role -eq 'client'){
                # The event closes the measurement; the client process can still exit with an error.
                $state.ClientStreamEnd=@{Text=$text;Start=$state.StreamStart;ByteStart=$start;ByteEnd=$state.RecordEnd;Truncated=$state.Truncated}
            }else{
                $id=Add-TestHistory $text $state.Role $state.Config $false 0 $state.Truncated $state.Path -StreamStart $state.StreamStart -LogStart $start -LogEnd $state.RecordEnd
                Add-HistoryId $state.Ids $id
            }
            $state.StreamStart=$null;$state.StreamStartOffset=-1L;$state.StreamInterval=$null
        }
        $null=$state.Buffer.Clear();$state.Truncated=$false
    }elseif($state.Role -eq 'server'){Complete-HistoryLogTest $state $false 0}
}

function Add-HistoryLogText([hashtable]$state,[string]$text) {
    $base=$state.BytePosition
    $state.BytePosition+=[Text.Encoding]::UTF8.GetByteCount($text)
    if(!$state.Json){
        $parts=@(($state.Pending+$text) -split "`n");$state.Pending=$parts[-1]
        for($i=0;$i -lt $parts.Count-1;$i++){
            $state.LineEnd=$state.LineOffset+[Text.Encoding]::UTF8.GetByteCount($parts[$i]+"`n")
            Add-HistoryLogLine $state $parts[$i].TrimEnd("`r")
            $state.LineOffset=$state.LineEnd
        }
        if($state.Pending.Length -gt (Get-ToolLimits).PendingCharacters){
            Add-HistoryLogBuffer $state $state.Pending
            $state.LineOffset+=[Text.Encoding]::UTF8.GetByteCount($state.Pending);$state.RecordEnd=$state.BytePosition;$state.Pending=''
        }
        return
    }
    # Scan only JSON syntax tokens in native regex code; ordinary payload characters need no PowerShell loop.
    if(!$script:HistoryJsonTokens){$script:HistoryJsonTokens=[regex]::new('["\\{}]',[Text.RegularExpressions.RegexOptions]::Compiled)}
    $depth=$state.Depth;$inString=$state.InString;$escape=$state.Escape;$escapeIndex=-1
    $start=if($depth -gt 0){0}else{-1}
    foreach($token in $script:HistoryJsonTokens.Matches($text)){
        $i=$token.Index;$c=$token.Value
        if($depth -eq 0){
            if($c -ne '{'){continue}
            $start=$i;$depth=1;$state.RecordStart=$base+[Text.Encoding]::UTF8.GetByteCount($text.Substring(0,$i));continue
        }
        if($inString){
            if($escape){$escape=$false;if($i -eq $escapeIndex+1){continue}}
            if($c -eq '\'){$escape=$true;$escapeIndex=$i}
            elseif($c -eq '"'){$inString=$false}
        }else{
            if($c -eq '"'){$inString=$true}
            elseif($c -eq '{'){$depth++}
            elseif($c -eq '}'){$depth--}
        }
        if($depth -eq 0){
            Add-HistoryLogBuffer $state $text.Substring($start,$i-$start+1)
            $state.RecordEnd=$base+[Text.Encoding]::UTF8.GetByteCount($text.Substring(0,$i+1))
            Publish-HistoryJsonObject $state;$start=-1
        }
    }
    if($escape -and $escapeIndex -lt $text.Length-1){$escape=$false}
    if($start -ge 0){Add-HistoryLogBuffer $state $text.Substring($start)}
    $state.Depth=$depth;$state.InString=$inString;$state.Escape=$escape
}

function Read-HistoryLog([hashtable]$state) {
    if($state.Failed){return 0}
    $total=0
    try{
        if(!$state.Stream){
            if(![IO.File]::Exists($state.Path)){return 0}
            $state.Stream=[IO.File]::Open($state.Path,[IO.FileMode]::Open,[IO.FileAccess]::Read,([IO.FileShare]::ReadWrite -bor [IO.FileShare]::Delete))
            $offset=if($state.Stream.Length -lt $state.Offset){0L}else{$state.Offset}
            $null=$state.Stream.Seek($offset,[IO.SeekOrigin]::Begin)
            $state.BytePosition=$offset;$state.LineOffset=$offset;$state.RecordStart=$offset;$state.RecordEnd=$offset;$state.LastReadError=''
        }
        if($state.Stream.Length -lt $state.Stream.Position){
            $null=$state.Stream.Seek(0,[IO.SeekOrigin]::Begin);$state.Decoder.Reset()
            $null=$state.Buffer.Clear();$state.Pending='';$state.Depth=0;$state.InString=$false;$state.Escape=$false;$state.Truncated=$false
            $state.BytePosition=0L;$state.LineOffset=0L;$state.RecordStart=0L;$state.RecordEnd=0L;$state.StreamStart=$null;$state.StreamStartOffset=-1L
            $state.StreamInterval=$null;$state.StreamIntervalEnd=-1L;$state.ClientStreamEnd=$null
        }
        while($total -lt (Get-ToolLimits).HistoryReadBytes){
            $read=$state.Stream.Read($state.Bytes,0,$state.Bytes.Length)
            if(!$read){break}
            $total+=$read
            $count=$state.Decoder.GetChars($state.Bytes,0,$read,$state.Chars,0,$false)
            if($count){Add-HistoryLogText $state ([string]::new($state.Chars,0,$count))}
        }
    }catch{
        # A sharing conflict during log creation can be retried on the next poll.
        if(!$state.Stream -and $_.Exception.GetBaseException() -is [IO.IOException]){$state.LastReadError=$_.Exception.GetBaseException().Message;return 0}
        $state.Failed=$true;Show-HistoryWriteError $_.Exception.Message
    }
    return $total
}

function Close-HistoryLog([hashtable]$state) {
    if($state -and $state.Stream){$state.Stream.Dispose();$state.Stream=$null}
}

function Finish-HistoryLog([hashtable]$state,[bool]$cancelled,[int]$code) {
    if(!$state -or $state.Failed){return}
    if($state.LastReadError){Show-HistoryWriteError (Get-Text 'HistoryLogReadFailed' @($state.LastReadError))}
    if($state.ClientStreamEnd){
        $pending=$state.ClientStreamEnd
        $id=Add-TestHistory $pending.Text client $state.Config $cancelled $code $pending.Truncated $state.Path -StreamStart $pending.Start -LogStart $pending.ByteStart -LogEnd $pending.ByteEnd
        Add-HistoryId $state.Ids $id;$state.ClientStreamEnd=$null;$null=$state.Buffer.Clear()
        return
    }
    if($state.Json -and $cancelled -and $state.StreamInterval){
        $start=if($state.StreamStartOffset -ge 0){$state.StreamStartOffset}else{$state.RecordStart}
        $id=Add-TestHistory $state.StreamInterval $state.Role $state.Config $true $code $state.Truncated $state.Path -StreamStart $state.StreamStart -LogStart $start -LogEnd $state.StreamIntervalEnd
        Add-HistoryId $state.Ids $id;$null=$state.Buffer.Clear();$state.StreamInterval=$null
    }
    if(!$state.Json -and $state.Pending){$state.LineEnd=$state.BytePosition;Add-HistoryLogLine $state $state.Pending;$state.Pending=''}
    Complete-HistoryLogTest $state $cancelled $code
}

function Read-TestHistory([switch]$Strict) {
    $path=Join-Path $root 'history.json'
    if(![IO.File]::Exists($path)){return [pscustomobject]@{version=1;items=@()}}
    if((Get-Item -LiteralPath $path).Length -gt (Get-ToolLimits).HistoryBytes){throw (Get-Text 'HistoryFormatError')}
    try{
        $document=[IO.File]::ReadAllText($path)|ConvertFrom-Json
        if($document.version -ne 1 -or $document.items -isnot [array] -or $document.items.Count -gt (Get-ToolLimits).HistoryCount){throw (Get-Text 'HistoryFormatError')}
        $ids=@{};$valid=[Collections.Generic.List[object]]::new();$damaged=0
        foreach($item in $document.items){
            try{
            if($item.id -cnotmatch '^[a-f0-9]{32}$' -or $ids.ContainsKey($item.id) -or
                $item.time -isnot [string] -or $item.time -notmatch '^\d{4}-\d{2}-\d{2}T' -or
                $item.output -isnot [string] -or $item.output.Length -gt (Get-ToolLimits).HistoryOutputCharacters -or
                $item.summary.ru -isnot [string] -or $item.summary.en -isnot [string] -or
                $item.summary.ru.Length -gt 8192 -or $item.summary.en.Length -gt 8192 -or
                $item.log -isnot [string]){throw (Get-Text 'HistoryFormatError')}
            if($null -ne $item.logStart -or $null -ne $item.logEnd -or $null -ne $item.logHash){
                if($item.logStart -isnot [int] -and $item.logStart -isnot [long]){throw (Get-Text 'HistoryFormatError')}
                if($item.logEnd -isnot [int] -and $item.logEnd -isnot [long]){throw (Get-Text 'HistoryFormatError')}
                if(!$item.log -or $item.logStart -lt 0 -or $item.logEnd -le $item.logStart -or $item.logEnd-$item.logStart -gt (Get-ToolLimits).HistoryRangeBytes -or $item.logHash -isnot [string] -or $item.logHash -notmatch '^[A-Fa-f0-9]{64}$'){throw (Get-Text 'HistoryFormatError')}
            }
            $date=[datetime]::Parse($item.time,[Globalization.CultureInfo]::InvariantCulture,[Globalization.DateTimeStyles]::RoundtripKind)
            $null=ConvertTo-ProfileConfig $item.role $item.config
            $ids[$item.id]=$true
            $valid.Add($item)
            }catch{$damaged++}
        }
        if($Strict -and $damaged){throw (Get-Text 'HistoryDamagedNotice' @($damaged))}
        $document.items=@($valid.ToArray())
        if(!$Strict){$document|Add-Member NoteProperty DamagedCount $damaged -Force}
        return $document
    }catch{throw (Get-Text 'HistoryReadError' @($_.Exception.Message))}
}

function Set-HistoryEnabled([bool]$enabled) {
    $script:HistoryEnabled=$enabled
    $env:IPERF_TOOL_HISTORY=if($enabled){'1'}else{'0'}
}

function Update-TestHistory([scriptblock]$update) {
    $mutex=[Threading.Mutex]::new($false,'Local\iperf-tools-history');$owned=$false;$tmp=$null
    try{
        try{$owned=$mutex.WaitOne((Get-ToolLimits).PreferenceLockMilliseconds)}catch [Threading.AbandonedMutexException]{$owned=$true}
        if(!$owned){throw (Get-Text 'HistoryBusy')}
        $document=Read-TestHistory -Strict
        $null=& $update $document
        $document.items=@($document.items|Select-Object -Last (Get-ToolLimits).HistoryCount)
        $json=$document|ConvertTo-Json -Depth 7
        while([Text.Encoding]::UTF8.GetByteCount($json) -gt (Get-ToolLimits).HistoryBytes -and $document.items.Count -gt 1){
            $document.items=@($document.items|Select-Object -Skip 1);$json=$document|ConvertTo-Json -Depth 7
        }
        if([Text.Encoding]::UTF8.GetByteCount($json) -gt (Get-ToolLimits).HistoryBytes){throw (Get-Text 'HistoryFormatError')}
        [void][IO.Directory]::CreateDirectory($root)
        $path=Join-Path $root 'history.json';$tmp=Join-Path $root ([guid]::NewGuid().ToString('N')+'.tmp')
        [IO.File]::WriteAllText($tmp,$json)
        if([IO.File]::Exists($path)){[IO.File]::Replace($tmp,$path,[Management.Automation.Language.NullString]::Value)}else{[IO.File]::Move($tmp,$path)}
        $script:HistoryWriteWarning=$false
    }finally{
        try{if($tmp -and [IO.File]::Exists($tmp)){[IO.File]::Delete($tmp)}}finally{if($owned){$mutex.ReleaseMutex()};$mutex.Dispose()}
    }
}

function Get-HistoryTestText([string]$text,[string]$role) {
    if($role -eq 'server' -and !$text.TrimStart().StartsWith('{')){
        $state=Get-ServerState $text
        if($state.ConnectionStart -ge 0){$text=$text.Substring($state.ConnectionStart)}
        $next=[regex]::Match($text,'(?m)^[^\r\n]*?Server listening on .*')
        if($next.Success){$text=$text.Substring(0,$next.Index)}
    }
    return $text
}

function Get-HistoryChunks([string]$text,[string]$role) {
    if($role -ne 'server' -and !$text.TrimStart().StartsWith('{')){return $text}
    $pattern=if($text.TrimStart().StartsWith('{')){'(?m)^\{'}else{'(?m)^[^\r\n]*?Accepted connection from .*'}
    $starts=[regex]::Matches($text,$pattern)
    if($starts.Count -lt 2){return $text}
    for($i=0;$i -lt $starts.Count;$i++){
        $end=if($i+1 -lt $starts.Count){$starts[$i+1].Index}else{$text.Length}
        $text.Substring($starts[$i].Index,$end-$starts[$i].Index)
    }
}

function Add-TestHistory([string]$text,[string]$role,$config,[bool]$cancelled,[int]$code,[bool]$truncated,[string]$log='', $StreamStart=$null,[long]$LogStart=-1,[long]$LogEnd=-1) {
    if(!$script:HistoryEnabled){return $null}
    $text=Get-HistoryTestText $text $role
    if(!$config -or $text -notmatch '\d+(?:[.,]\d+)?\s*-\s*\d+(?:[.,]\d+)?\s+sec\s+\d|"bits_per_second"\s*:\s*\d'){return $null}
    try{
        $summaryText=$text;$summaryRole=$role;$parsed=$null
        if($text.TrimStart().StartsWith('{')){
            try{
                $parsed=$text|ConvertFrom-Json
                if($parsed.event){
                    if($null -eq $parsed.data){return $null}
                    $eventEnd=$parsed.data
                    if($parsed.event -eq 'interval' -and $cancelled -and $null -ne $parsed.data.sum){
                        $eventEnd=@{sum_received=$parsed.data.sum;sum_received_bidir_reverse=$parsed.data.sum_bidir_reverse}
                        # This is the current observed interval, not an older completed server JSON object.
                        $summaryRole='client'
                    }
                    elseif($parsed.event -ne 'end'){return $null}
                    if(!$StreamStart){$StreamStart=@{test_start=@{bidir=($null -ne $eventEnd.sum_received_bidir_reverse -or $null -ne $eventEnd.sum_sent_bidir_reverse)}}}
                    $summaryText=@{start=$StreamStart;end=$eventEnd}|ConvertTo-Json -Depth 64
                }elseif($null -eq $parsed.end){return $null}
            }catch{if(!$cancelled -and !$truncated){return $null}}
        }
        $config=ConvertTo-ProfileConfig $role $config
        $summaries=@{};$oldLanguage=$script:UiLanguage;$oldCapture=$script:UiCapture
        try{
            foreach($language in @('ru','en')){
                $script:UiLanguage=$language;$script:UiCapture=[Text.StringBuilder]::new()
                Show-TestSummary ([Text.StringBuilder]::new($summaryText)) $cancelled $code $truncated $summaryRole
                $summary=$script:UiCapture.ToString().Trim()
                if($summary.Length -gt 8192){$summary=$summary.Substring(0,8192)}
                $summaries[$language]=$summary
            }
        }finally{$script:UiLanguage=$oldLanguage;$script:UiCapture=$oldCapture}
        $limit=(Get-ToolLimits).HistoryOutputCharacters
        $excerpt=if($text.Length -gt $limit){$text.Substring($text.Length-$limit)}else{$text}
        $entry=[pscustomobject][ordered]@{
            id=[guid]::NewGuid().ToString('N');time=[datetime]::UtcNow.ToString('o');role=$role;config=$config
            interrupted=$cancelled;exitCode=$code;truncated=$truncated;outputClipped=($text.Length -gt $limit)
            summary=[pscustomobject]$summaries;output=$excerpt;log=$log
        }
        if($log -and $LogStart -ge 0 -and $LogEnd -gt $LogStart){
            $rangeHash=Get-HistoryRangeHash $log $LogStart $LogEnd
            if($rangeHash){$entry|Add-Member NoteProperty logStart $LogStart;$entry|Add-Member NoteProperty logEnd $LogEnd;$entry|Add-Member NoteProperty logHash $rangeHash}
        }
        Update-TestHistory {param($document);$document.items=@($document.items)+@($entry)}
        return $entry.id
    }catch{Show-HistoryWriteError $_.Exception.Message;return $null}
}

function Show-HistoryWriteError([string]$message) {
    if(!$script:HistoryWriteWarning){Write-UiText (Get-Text 'HistoryWriteError' @($message)) -Role muted;$script:HistoryWriteWarning=$true}
}

function Set-HistoryLog([string[]]$ids,[string]$path) {
    if(!$script:HistoryEnabled){return}
    if(!$path -or !$ids.Count){return}
    try{
        $length=if([IO.File]::Exists($path)){(Get-Item -LiteralPath $path).Length}else{0L}
        $hash=if($ids.Count -eq 1 -and $length -gt 0){Get-HistoryRangeHash $path 0 $length}else{''}
        $savedText=if($length -gt 0 -and $length -le (Get-ToolLimits).HistoryRangeBytes){[IO.File]::ReadAllText($path)}else{''}
        Update-TestHistory {
            param($document)
            foreach($entry in $document.items){
                if($ids -contains $entry.id){
                    $entry.log=$path
                    foreach($field in @('logStart','logEnd','logHash')){$entry.PSObject.Properties.Remove($field)}
                    if($hash -and $entry.role -eq 'client'){$entry|Add-Member NoteProperty logStart 0L;$entry|Add-Member NoteProperty logEnd $length;$entry|Add-Member NoteProperty logHash $hash}
                    elseif($savedText -and !$entry.outputClipped -and $entry.output){
                        $at=$savedText.IndexOf($entry.output,[StringComparison]::Ordinal)
                        # Only an unambiguous exact match is safe to associate with this measurement.
                        if($at -ge 0 -and $savedText.IndexOf($entry.output,$at+1,[StringComparison]::Ordinal) -lt 0){
                            $start=[Text.Encoding]::UTF8.GetByteCount($savedText.Substring(0,$at));$end=$start+[Text.Encoding]::UTF8.GetByteCount($entry.output)
                            $rangeHash=Get-HistoryRangeHash $path $start $end
                            if($rangeHash){$entry|Add-Member NoteProperty logStart ([long]$start);$entry|Add-Member NoteProperty logEnd ([long]$end);$entry|Add-Member NoteProperty logHash $rangeHash}
                        }
                    }
                }
            }
        }
    }
    catch{Show-HistoryWriteError $_.Exception.Message}
}

function Show-HistoryText([string]$title,[string]$text) {
    Show-Header $title
    Write-UiText ([regex]::Replace($text,'(?m)^','  '))
    Show-BackHint
    $null=Read-MenuChoice
}

function Show-HistoryEntry($entry) {
    $notice=''
    while($true){
        Show-Header (Get-Text 'HistoryTitle')
        $profile=[pscustomobject]@{role=$entry.role;config=$entry.config}
        $roleTitle=Get-Text $(if($entry.role -eq 'client'){'ClientMenuTitle'}else{'ServerMenuTitle'})
        $date=([datetime]::Parse($entry.time,[Globalization.CultureInfo]::InvariantCulture,[Globalization.DateTimeStyles]::RoundtripKind)).ToLocalTime().ToString('yyyy-MM-dd HH:mm:ss')
        Write-UiPanel ($roleTitle+' · '+$date) @((Get-ProfileDetails $profile))
        Write-UiText $entry.summary.($script:UiLanguage)
        if($entry.outputClipped){Write-UiText (Get-Text 'HistoryExcerptNotice') -Role muted}
        if($entry.log){Write-UiText (Get-Text 'HistoryLogPath' @($entry.log)) -Role muted}
        Write-UiText ''
        Write-UiPanel (Get-Text 'MenuSectionTitle') @((Get-Text 'HistoryRepeat'),(Get-Text 'HistorySaveProfile'),(Get-Text 'HistoryOpenLog'))
        if($notice){Write-UiText ('  '+$notice) -Role muted}
        Show-BackHint;$choice=Read-MenuChoice;$notice=''
        if($null -eq $choice){return}
        try{
            switch($choice){
                '1'{Start-RoleSession $entry.role (ConvertTo-ProfileConfig $entry.role $entry.config);return}
                '2'{$notice=Save-ConfigurationProfile $entry.role $entry.config -Edit}
                '3'{
                    $text=Read-HistoryResult $entry
                    Show-HistoryText (Get-Text 'HistoryOpenLogTitle') $text
                }
            }
        }catch{$notice=Get-Text 'ProfileActionError' @($_.Exception.Message)}
    }
}

function Show-TestHistory {
    if(!$script:HistoryEnabled){$script:MainNotice=Get-Text 'HistoryDisabled';return}
    $page=0
    while($true){
        $document=Read-TestHistory
        $items=@($document.items);[array]::Reverse($items)
        $pages=[Math]::Max(1,[int][Math]::Ceiling($items.Count/4.0));$page=[Math]::Min($page,$pages-1)
        $entries=@($items|Select-Object -Skip ($page*4) -First 4)
        Show-Header (Get-Text 'HistoryTitle')
        $rows=[Collections.Generic.List[object]]::new();$number=0
        if($document.DamagedCount){Write-UiText ('  '+(Get-Text 'HistoryDamagedNotice' @($document.DamagedCount))) -Role muted;Write-UiText ''}
        foreach($entry in $entries){
            $number++;$date=([datetime]::Parse($entry.time,[Globalization.CultureInfo]::InvariantCulture,[Globalization.DateTimeStyles]::RoundtripKind)).ToLocalTime().ToString('MM-dd HH:mm')
            $role=Get-Text $(if($entry.role -eq 'client'){'ClientMenuTitle'}else{'ServerMenuTitle'})
            $status=if($entry.interrupted){Get-Text 'InterruptedStatus'}elseif($entry.exitCode -eq 0){Get-Text 'CompletedStatus'}else{Get-Text 'ErrorStatus' @($entry.exitCode)}
            $rows.Add([pscustomobject]@{Text=('{0}. {1} · {2} · {3}' -f $number,$date,$role,$status);Clip=$true})
            $detail=Get-ProfileDetails ([pscustomobject]@{role=$entry.role;config=$entry.config})
            $rows.Add([pscustomobject]@{Text=$detail;Role='muted';Clip=$true})
            $metricPattern='\d.*'+[regex]::Escape((Get-Text 'BitsUnit'))
            $metric=@($entry.summary.($script:UiLanguage) -split '\r?\n'|Where-Object {$_ -match $metricPattern})
            if($metric.Count){$rows.Add([pscustomobject]@{Text=($metric -join ' · ');Role='muted';Clip=$true})}
        }
        if(!$rows.Count){$rows.Add([pscustomobject]@{Text=(Get-Text 'HistoryEmpty');Role='muted'})}
        Write-UiPanel (Get-Text 'HistoryTitle') $rows.ToArray()
        Write-UiText ''
        $controls=@((Get-Text 'BackHint'))
        if($pages -gt 1){$controls=@((Get-Text 'ProfilePageHint' @(($page+1),$pages)))+$controls}
        Write-UiPanel (Get-Text 'ControlsTitle') $controls
        $choice=Read-MenuChoice -Paged:($pages -gt 1)
        if($null -eq $choice){return}
        if($choice -eq 'previous'){$page=($page+$pages-1)%$pages;continue}
        if($choice -eq 'next'){$page=($page+1)%$pages;continue}
        $index=[int]$choice-1
        if($index -ge 0 -and $index -lt $entries.Count){Show-HistoryEntry $entries[$index]}
    }
}

function Resolve-IperfPath([string]$path) {
    if ([string]::IsNullOrWhiteSpace($path)) { return }
    try {
        $path = $path.Trim().Trim('"')
        if (!$path) { return }
        $full = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($path)
        if ([IO.Directory]::Exists($full)) {
            $full = [IO.Path]::Combine($full, 'iperf3.exe')
        }
        if ([IO.Path]::GetFileName($full) -ieq 'iperf3.exe' -and [IO.File]::Exists($full)) {
            return $full
        }
    } catch { return }
}

function Select-IperfFile {
    Add-Type -AssemblyName System.Windows.Forms
    $dialog = New-Object System.Windows.Forms.OpenFileDialog
    try {
        $dialog.Title = (Get-Text 'SelectExecutableTitle')
        $dialog.Filter = 'iperf3.exe|iperf3.exe'
        $dialog.InitialDirectory = (Get-Location).ProviderPath
        $dialog.RestoreDirectory = $true
        if ($dialog.ShowDialog() -eq 'OK') { return $dialog.FileName }
    } finally { $dialog.Dispose() }
}

function Find-Iperf {
    $candidates=[Collections.Generic.List[string]]::new()
    if ($env:IPERF_MODE -in '--server','--client') {
        $inherited = Resolve-IperfPath $env:IPERF_TOOL_EXE
        if ($inherited) { $candidates.Add($inherited) }
    }
    $pathFile = Join-Path $root 'iperf3.path'
    if ([IO.File]::Exists($pathFile)) {
        try {
            $savedExe = Resolve-IperfPath ([IO.File]::ReadAllText($pathFile))
            if ($savedExe) { $candidates.Add($savedExe) }
        } catch { Write-Warning (Get-Text 'ExecutablePathReadError' @(($_))) }
    }
    $localExe = Resolve-IperfPath '.\iperf3.exe'
    if ($localExe) { $candidates.Add($localExe) }
    $cmd = Get-Command iperf3.exe -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($cmd) { $candidates.Add($cmd.Source) }
    $seen=[Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    foreach($candidate in $candidates){
        if(!$seen.Add($candidate)){continue}
        try{
            $details=Get-IperfDetails $candidate
            Set-IperfDetails $details
            return $candidate
        }catch{Write-UiText (Get-Text 'UnusableExecutable' @($candidate,$_.Exception.GetBaseException().Message)) -Role muted}
    }

    Show-Header "IPERF3 TOOLS v$env:IPERF_TOOL_VERSION"
    Write-UiText (Get-Text 'ExecutableNotFound')
    Write-UiText (Get-Text 'ExecutableSearchHint')
    Write-UiText (Get-Text 'ExecutableSearchControls')
    Write-UiText ''
    while ($true) {
        $path = Read-OptionLine (Get-Text 'ExecutablePathPrompt')
        if ($null -eq $path) { return }
        if ([string]::IsNullOrWhiteSpace($path)) {
            try { $path = Select-IperfFile }
            catch {
                Write-UiText (Get-Text 'FileDialogError')
                continue
            }
            if (!$path) { continue }
        } else {
            $path = [Environment]::ExpandEnvironmentVariables($path)
        }
        $chosen = Resolve-IperfPath $path
        if (!$chosen) {
            Write-UiText (Get-Text 'ExecutablePathInvalid')
            continue
        }
        try{$details=Get-IperfDetails $chosen}
        catch{Write-UiText (Get-Text 'UnusableExecutable' @($chosen,$_.Exception.GetBaseException().Message));continue}
        try {
            [void][IO.Directory]::CreateDirectory($root)
            [IO.File]::WriteAllText($pathFile, $chosen)
        } catch {
            Write-Warning (Get-Text 'ExecutablePathSessionOnly' @(($_)))
            Wait-ForKey
        }
        Set-IperfDetails $details
        return $chosen
    }
}

$script:InheritedLanguage = $env:IPERF_TOOL_LANG
$script:InheritedTheme = $env:IPERF_TOOL_THEME
$script:InheritedHistory = $env:IPERF_TOOL_HISTORY
if (!(Initialize-Interface)) { exit 0 }
$script:exe = Find-Iperf
if (!$exe) { exit 0 }

if ($env:IPERF_MODE -eq '--client') {
    try{
        $client=$env:IPERF_TOOL_CLIENT|ConvertFrom-Json
        $env:IPERF_TOOL_CLIENT=$null
        if($client -is [array] -or $client.server -isnot [string] -or
            ($null -ne $client.options -and $client.options -isnot [string])){throw (Get-Text 'ClientSettingsFormatError')}
        $result=Invoke-ClientSession $client
    }catch{
        Write-UiText (Get-Text 'MainActionError' @($_))
        Wait-ForKey
        exit 1
    }
    exit $result
}

if ($env:IPERF_MODE -eq '--server') {
    try {
        $result=Invoke-ServerSession (Get-Port $env:IPERF_PORT) ([string]$env:IPERF_TOOL_ARGS)
    } catch {
        Write-UiText (Get-Text 'ServerTestError' @(($_)))
        Wait-ForKey
        exit 1
    }
    exit $result
}

while($true){
    $Host.UI.RawUI.WindowTitle="iperf3 tools $env:IPERF_TOOL_VERSION"
    $serverSettingsStamp=Get-ServerSettingsStamp
    Show-Header "IPERF3 TOOLS $env:IPERF_TOOL_VERSION" -Compact
    Show-RolePanel 'client' (Read-ClientSettings)
    Write-UiText ''
    Show-RolePanel 'server' (Read-ServerSettings)
    $script:RoleNoticeRole=$null
    $script:RoleNoticeText=$null
    Write-UiText ''
    Write-MenuFooter
    if($script:MainNotice){
        if(!$script:MainNoticeTimer){$script:MainNoticeTimer=[Diagnostics.Stopwatch]::StartNew()}
        Write-UiText ('  '+$script:MainNotice) -Role muted
    }
    $choice=Read-MenuChoice -MainMenu -ServerSettingsStamp $serverSettingsStamp
    if($choice -eq 'refresh'){continue}
    $script:MainNotice=$null;$script:MainNoticeTimer=$null
    if($null -eq $choice){break}
    if($choice -notmatch '^[1-9]$'){Write-UiText (Get-Text 'UnavailableMenuItem');Wait-ForKey;continue}
    try{
        switch($choice){
            '1'{Invoke-RoleAction 'client' 'new'}
            '2'{Invoke-RoleAction 'client' 'repeat'}
            '3'{Invoke-RoleAction 'client' 'edit'}
            '4'{Invoke-RoleAction 'server' 'new'}
            '5'{Invoke-RoleAction 'server' 'repeat'}
            '6'{Invoke-RoleAction 'server' 'edit'}
            '7'{Show-Profiles}
            '8'{Show-TestHistory}
            '9'{Show-UiOptions}
        }
    }catch{Write-UiText (Get-Text 'MainActionError' @($_));Wait-ForKey}
}
exit 0
