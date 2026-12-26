@echo off
setlocal DisableDelayedExpansion
color 8E
set "IPERF_TOOL_VERSION=4.5.2"
title iperf3 tools v%IPERF_TOOL_VERSION%
set "IPERF_TOOL_FILE=%~f0"
set "IPERF_MODE=%~1"
set "IPERF_PORT=%~2"
powershell.exe -STA -NoLogo -NoProfile -Command "$source = [IO.File]::ReadAllText($env:IPERF_TOOL_FILE); $body = $source -split '(?m)^#!powershell\r?$', 2; if ($body.Count -ne 2) { exit 1 }; & ([scriptblock]::Create($body[1])); exit $LASTEXITCODE"
exit /b %errorlevel%
#!powershell
$ErrorActionPreference = 'Stop'
Set-Location -LiteralPath (Split-Path -LiteralPath $env:IPERF_TOOL_FILE)
$root = Join-Path $env:LOCALAPPDATA 'iperf-tools'
$settings = Join-Path $root 'client.json'

$Host.UI.RawUI.BackgroundColor = 'DarkGray'
$Host.UI.RawUI.ForegroundColor = 'Yellow'

function Show-Header([string]$caption) {
    Clear-Host
    Write-Host ''
    Write-Host '  ########################################'
    $left = [int][Math]::Floor((38 - $caption.Length) / 2)
    Write-Host ('  #' + ((' ' * $left) + $caption).PadRight(38) + '#')
    Write-Host '  ########################################'
    Write-Host ''
}

function Format-Endpoint([string]$address, [int]$port) {
    if ($address.Contains(':')) { return "[$address]:$port" }
    return "${address}:$port"
}

function Wait-ForKey {
    Write-Host ''
    if ([Console]::IsInputRedirected) { return }
    Write-Host '  Для продолжения нажмите любую клавишу . . .' -NoNewline
    [void][Console]::ReadKey($true)
    Write-Host ''
}

function Get-Port([string]$value) {
    if (!$value) { return 5201 }
    [uint16]$number = 0
    if ($value -notmatch '^[0-9]+$' -or ![uint16]::TryParse($value, [ref]$number) -or $number -eq 0) {
        throw 'Введите порт от 1 до 65535.'
    }
    return [int]$number
}

function Test-Address([string]$value) {
    if ([Uri]::CheckHostName($value) -eq 'Unknown' -or $value -notmatch '^[a-zA-Z0-9:][a-zA-Z0-9:._%\-]*$') {
        throw 'Введите имя сервера или IP-адрес. IPv6 указывайте без скобок.'
    }
}

function Get-Options([string]$line) {
    if ([string]::IsNullOrWhiteSpace($line)) { return }
    if ([regex]::Matches($line, '"').Count % 2) { throw 'Закройте двойные кавычки.' }
    foreach ($match in [regex]::Matches($line,'(?:[^\s"]+|"[^"]*")+')) {
        $word = $match.Value.Replace('"','')
        if ($word -cmatch '^--(?:port|client|server)(?:=|$)|^-(?:[46uRVJd1DZNhv]*[psc])' -or $word -eq '--') {
            throw "Режим и порт задаются через меню. Уберите $word."
        }
        if ($word -cmatch '^--da(?:e(?:m(?:o(?:n)?)?)?)?(?:=|$)|^-D') {
            throw 'Фоновый режим -D/--daemon недоступен: сервер должен оставаться под управлением этого окна.'
        }
        if ($word -cmatch '^-[46uRVJd1DZNhv].+') {
            throw "Указывайте короткие флаги отдельно, например -V -4 вместо -V4. Уберите $word."
        }
        $word
    }
}

function New-OptionItem([string]$flag, [string]$label, [string]$example = '', [string]$pattern = '^[1-9][0-9]*$') {
    [pscustomobject]@{ Flag = $flag; Label = $label; Example = $example; Pattern = $pattern }
}

# Esc возвращает $null, Enter подтверждает даже пустую строку.
function Read-OptionLine([string]$prompt, [switch]$MainMenu) {
    Write-Host "${prompt}: " -NoNewline
    $text = ''
    while ($true) {
        $key = $Host.UI.RawUI.ReadKey('NoEcho,IncludeKeyDown')
        $code = [int]$key.Character
        if ($MainMenu -and ($key.VirtualKeyCode -eq 81 -or [string]$key.Character -match '^[qй]$')) {
            Write-Host ''
            return $null
        }
        if ($key.VirtualKeyCode -eq 27 -or $code -eq 27) {
            Write-Host ''
            return $null
        }
        if ($key.VirtualKeyCode -eq 13 -or $code -eq 13) {
            Write-Host ''
            return $text
        }
        if ($key.VirtualKeyCode -eq 8 -or $code -eq 8) {
            if ($text.Length -gt 0) {
                $text = $text.Substring(0, $text.Length - 1)
                Write-Host "`b `b" -NoNewline
            }
            continue
        }
        if (![char]::IsControl($key.Character)) {
            $text += $key.Character
            Write-Host $key.Character -NoNewline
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
    Write-Host "  TCP-порт $number занят или зарезервирован."
    $found = $false
    # В netstat у слушающего сокета удалённый порт равен 0 при любом языке Windows.
    $pattern = '^\s*TCP\s+(\S+:' + $number + ')\s+\S+:0\s+\S+\s+(\d+)\s*$'
    foreach ($row in (& "$env:SystemRoot\System32\netstat.exe" -ano)) {
        if ($row -notmatch $pattern) { continue }
        $endpoint = $Matches[1]
        $ownerId = [int]$Matches[2]
        $owner = Get-Process -Id $ownerId -ErrorAction SilentlyContinue
        $name = if ($owner) { $owner.ProcessName } else { 'Имя недоступно' }
        Write-Host "    $endpoint    $name    PID $ownerId"
        $found = $true
    }
    if (!$found) { Write-Host '  Не удалось определить процесс для этого порта.' }
}

function Get-NetworkOptions([string[]]$options) {
    $ipv4 = $options -ccontains '-4' -or $options -ccontains '--version4'
    $ipv6 = $options -ccontains '-6' -or $options -ccontains '--version6'
    if ($ipv4 -and $ipv6) { throw 'Выберите один режим IP, -4 или -6.' }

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
            throw 'Укажите адрес после -B или --bind.'
        }
        # Повторный bind: последнее значение.
    }

    $ip = $null
    if ($bind -and [Net.IPAddress]::TryParse($bind, [ref]$ip)) {
        if (($ipv4 -and $ip.AddressFamily -eq 'InterNetworkV6') -or
            ($ipv6 -and $ip.AddressFamily -eq 'InterNetwork')) {
            throw "Адрес $bind несовместим с выбранной версией IP."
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
    if (!$address) { throw "Для проверки порта нужен IP-адрес. Указано $($network.Bind)." }
    while (!(Test-ServerPort $address $number $dual)) {
        Show-PortOwner $number
        $portCount = 100
        $candidate = [Math]::Max(1023, $number)
        for ($attempt = 0; $attempt -lt $portCount; $attempt++) {
            $candidate++
            if ($candidate -gt 65535) { $candidate = 1024 }
            if (Test-ServerPort $address $candidate $dual) { break }
        }
        if ($attempt -eq $portCount) {
            Write-Host '  Среди следующих 100 портов свободный не найден. Введите порт вручную.'
            $candidate = $null
        }
        while ($true) {
            $prompt = if ($null -ne $candidate) { "  ▸ Другой порт (Enter — $candidate, Esc — отмена)" }
                      else { '  ▸ Другой порт (1–65535, Esc — отмена)' }
            $answer = Read-OptionLine $prompt
            if ($null -eq $answer) { return $null }
            try {
                if (!$answer -and $null -eq $candidate) { throw 'Введите номер порта или нажмите Esc.' }
                $number = if ($answer) { Get-Port $answer } else { $candidate }
                break
            } catch { Write-Host "  [ОШИБКА] $_" }
        }
    }
    return $number
}

function Select-TestOptions([string]$role) {
    $items = @(
        if ($role -eq 'client') {
            New-OptionItem '-t' 'Длительность теста, секунд' '30'
            New-OptionItem '-P' 'Число параллельных потоков' '4'
            New-OptionItem '-R' 'Обратное направление, от сервера к клиенту'
            if ($helpText -cmatch '--bidir\b') {
                New-OptionItem '--bidir' 'Передача в обе стороны одновременно'
            }
            New-OptionItem '-u' 'Передавать данные по UDP'
            New-OptionItem '-b' 'Скорость на поток, бит/с (100M, 1G, 0 без лимита)' '100M' '^(0|[1-9][0-9]*[KMG]?)$'
            New-OptionItem '-w' 'Размер буфера сокета (256K, 1M)' '1M' '^[1-9][0-9]*[KMG]?$'
            New-OptionItem '-O' 'Пропустить первые секунды в статистике' '3'
            New-OptionItem '-N' 'TCP без задержки Нейгла'
            if ($helpText -cmatch '--get-server-output\b') {
                New-OptionItem '--get-server-output' 'Получить также результаты сервера'
            }
        } else {
            New-OptionItem '-1' 'Завершить сервер после одного клиента'
            if ($helpText -cmatch '--idle-timeout\b') {
                New-OptionItem '--idle-timeout' 'Простой до перезапуска, с -1 до выхода (сек.)' '60'
            }
            if ($helpText -cmatch '--server-max-duration\b') {
                New-OptionItem '--server-max-duration' 'Максимальная длительность теста, секунд' '60'
            }
        }
        New-OptionItem '-i' 'Интервал отчётов, секунд (0 только итог)' '1' '^(0|[1-9][0-9]*)(\.[0-9]+)?$'
        New-OptionItem '-B' 'Привязка к локальному IP-адресу' '127.0.0.1' '^[a-f0-9:.%]+$'
        New-OptionItem '-4' 'Только IPv4'
        New-OptionItem '-6' 'Только IPv6'
        New-OptionItem '-J' 'Результаты в формате JSON'
        if ($helpText -cmatch '--timestamps\b') {
            New-OptionItem '--timestamps' 'Добавлять время к строкам отчёта'
        }
    )
    $title = if ($role -eq 'client') { 'ПАРАМЕТРЫ КЛИЕНТА' } else { 'ПАРАМЕТРЫ СЕРВЕРА' }
    # Регистр важен для -B и -b.
    $selected = [System.Collections.Specialized.OrderedDictionary]::new([StringComparer]::Ordinal)
    $message = ''
    while ($true) {
        Show-Header $title
        for ($i = 0; $i -lt $items.Count; $i++) {
            $item = $items[$i]
            $mark = if ($selected.Contains($item.Flag)) { 'x' } else { ' ' }
            Write-Host ('  {0,2}. [{1}] {2,-12} {3}' -f ($i+1),$mark,$item.Flag,$item.Label)
        }
        $line = $selected.Values -join ' '
        Write-Host ''
        if ($line) { Write-Host "  Выбрано: $line" } else { Write-Host '  Параметры по умолчанию' }
        Write-Host '  Номер — добавить или убрать. Enter — применить. 0 — очистить.'
        Write-Host '  ? — полная справка iperf3. [Esc] — вернуться к ручному вводу.'
        if ($message) {
            Write-Host "  $message"
            $message = ''
        }
        $pick = Read-OptionLine '  ▸ Ваш выбор'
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
            $helpText | ForEach-Object { Write-Host "  $_" }
            Wait-ForKey
            continue
        }
        if ($pick -notmatch '^[1-9][0-9]?$' -or [int]$pick -gt $items.Count) {
            $message = 'Введите номер из списка.'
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
            $value = Read-OptionLine "  ▸ $($item.Label) (Enter = $($item.Example), Esc — отмена)"
            if ($null -eq $value -or $value -eq '-') { continue }
            if ([string]::IsNullOrWhiteSpace($value)) { $value = $item.Example }
            $value = $value.Trim()
            $ip = $null
            if ($value -notmatch $item.Pattern -or ($flag -ceq '-B' -and ![Net.IPAddress]::TryParse($value,[ref]$ip))) {
                $message = "Проверьте значение $flag. Пример ввода — $($item.Example)."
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
        if ($Editing) { Write-Host "  Текущие параметры: $(if ($defaultLine) { $defaultLine } else { 'по умолчанию' })" }
        $prompt = if ($Editing) { '  ▸ Параметры: Enter — оставить, - — очистить, ? — список, Esc — назад' }
                  else { '  ▸ Параметры вручную: ? — список, Enter — пропустить, Esc — назад' }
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
        } catch { Write-Host "  [ОШИБКА] $_" }
    }
}

function Read-ClientForm($previous) {
    $editing = $null -ne $previous
    $server = if ($editing) { [string]$previous.server } else { '' }
    $port = if ($editing) { [int]$previous.port } else { 5201 }
    $line = if ($editing) { [string]$previous.options } else { '' }
    $step = 0
    Write-Host '  Esc — предыдущее поле; из адреса — главное меню.'
    while ($true) {
        try {
            switch ($step) {
                0 {
                    $hint = if ($server) { " (Enter — $server)" } else { '' }
                    $value = Read-OptionLine "  ▸ Адрес сервера$hint"
                    if ($null -eq $value) { return $null }
                    $candidate = if ($value) { $value.Trim() } else { $server }
                    Test-Address $candidate
                    $server = $candidate
                    $step = 1
                }
                1 {
                    $value = Read-OptionLine "  ▸ Порт сервера (Enter — $port)"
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
        } catch { Write-Host "  [ОШИБКА] $_" }
    }
}

function Format-Measure([double]$value, [string[]]$units, [double]$radix) {
    $i = 0
    while ($value -ge $radix -and $i -lt $units.Count - 1) { $value /= $radix; $i++ }
    return ('{0:0.##} {1}' -f $value,$units[$i])
}

function Write-Measurement([string]$label, [double]$rate, [double]$bytes, [double]$seconds, $jitter, $loss) {
    $speed = Format-Measure $rate @('бит/с','Кбит/с','Мбит/с','Гбит/с','Тбит/с','Пбит/с') 1000
    $volume = Format-Measure $bytes @('байт','КиБ','МиБ','ГиБ','ТиБ','ПиБ') 1024
    Write-Host ('  {0}: {1} | {2} | {3:0.##} с' -f $label,$speed,$volume,$seconds)
    $details = @()
    if ($null -ne $jitter) { $details += ('jitter {0:0.###} мс' -f [double]$jitter) }
    if ($null -ne $loss) { $details += ('потери {0:0.##} %' -f [double]$loss) }
    if ($details.Count) { Write-Host ('  UDP: ' + ($details -join '; ')) }
}

function Show-TestSummary([Text.StringBuilder]$buffer, [bool]$cancelled, [int]$code, [bool]$truncated, [string]$role = 'client') {
    $text = $buffer.ToString()
    # Native server output contains multiple tests: only the current connection is relevant.
    $accepted = [regex]::Matches($text, '(?m)^[^\r\n]*?Accepted connection from .*')
    $listening = [regex]::Matches($text, '(?m)^[^\r\n]*?Server listening on .*')
    if ($role -eq 'server' -and $listening.Count -and
        (!$accepted.Count -or $listening[$listening.Count - 1].Index -gt $accepted[$accepted.Count - 1].Index)) {
        Write-Host '  Сервер остановлен в ожидании подключения; активного измерения нет.'
        return
    }
    if ($role -eq 'server' -and $accepted.Count) { $text = $text.Substring($accepted[$accepted.Count - 1].Index) }
    Write-Host ''
    $status = if ($cancelled) { 'Прерван' } elseif ($code -eq 0) { 'Завершён' } else { "Ошибка, код $code" }
    Write-Host "  ИТОГ ТЕСТА: $status"
    if ($cancelled -or $truncated) { Write-Host '  Данные неполные; приведены доступные измерения.' }
    if ($text.TrimStart().StartsWith('{') -and !$truncated) {
        # A persistent JSON server emits nothing while the next test is in progress.
        # Do not present an older completed JSON object as the interrupted test.
        if ($role -eq 'server' -and $cancelled) {
            Write-Host '  Текущее измерение JSON не подтверждено. Завершённые тесты доступны в журнале.'
            return
        }
        try {
            $json = $text | ConvertFrom-Json
            $groups = ,@('sum_received','sum_sent','Скорость')
            if ($json.start.test_start.bidir) {
                $groups = @(@('sum_received','sum_sent','Клиент -> сервер'),
                            @('sum_received_bidir_reverse','sum_sent_bidir_reverse','Сервер -> клиент'))
            }
            $shown = $false
            foreach ($group in $groups) {
                $sum = $json.end.($group[0])
                if ($null -eq $sum -or $null -eq $sum.bits_per_second) { $sum = $json.end.($group[1]) }
                if (($null -eq $sum -or $null -eq $sum.bits_per_second) -and !$json.start.test_start.bidir) { $sum = $json.end.sum }
                if ($null -eq $sum -or $null -eq $sum.bits_per_second) { Write-Host ("  {0}: нет итоговых данных" -f $group[2]); continue }
                $loss = $sum.lost_percent
                if ($null -eq $loss -and $null -ne $sum.lost_packets -and $sum.packets -gt 0) {
                    $loss = 100.0 * $sum.lost_packets / $sum.packets
                }
                Write-Measurement $group[2] $sum.bits_per_second $sum.bytes $sum.seconds $sum.jitter_ms $loss
                $shown = $true
            }
            if (!$shown) { Write-Host '  Итоговая статистика iperf ещё не сформирована.' }
            return
        } catch { Write-Host '  JSON неполный или содержит диагностику; подробности в выводе выше.'; return }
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
            'TX-C' { 'Клиент -> сервер' }; 'RX-S' { 'Клиент -> сервер' }
            'RX-C' { 'Сервер -> клиент' }; 'TX-S' { 'Сервер -> клиент' }; default { 'Скорость' }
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
    if (!$rows.Count) { Write-Host '  В текущем тесте ещё нет измерений.'; return }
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
        if (!$started) { throw 'Процесс не запустился.' }
        $stdout = $process.StandardOutput.ReadToEndAsync()
        $stderr = $process.StandardError.ReadToEndAsync()
        if (!$process.WaitForExit(10000)) { throw 'Нет ответа за 10 секунд.' }
        $outText = $stdout.GetAwaiter().GetResult()
        $errText = $stderr.GetAwaiter().GetResult()
        if ($process.ExitCode -ne 0) {
            throw "Код $($process.ExitCode). $errText $outText"
        }
        if ([string]::IsNullOrWhiteSpace($outText)) { throw "Пустой ответ. $errText" }
        return $outText -split '\r?\n'
    } catch {
        throw "Не удалось выполнить $argument для '$path'. Проверьте EXE и DLL рядом с ним. $($_.Exception.Message)"
    } finally {
        try { if ($started -and !$process.HasExited) { $process.Kill() } }
        finally { $process.Dispose() }
    }
}

# Не более 2 млн символов UTF-16 (около 4 МиБ) в сохраняемом буфере.
# Оставляем конец вывода, где находятся последние измерения и итог.
function Add-ResultLine([Text.StringBuilder]$buffer, [string]$line, [int]$limit = 2097152, [switch]$NoNewline) {
    if ($limit -lt [Environment]::NewLine.Length) { throw 'Слишком маленький лимит буфера.' }
    $text = if ($NoNewline) { $line } else { $line + [Environment]::NewLine }
    $truncated = $buffer.Length + $text.Length -gt $limit
    if ($text.Length -ge $limit) {
        [void]$buffer.Clear()
        [void]$buffer.Append($text.Substring($text.Length - $limit))
    } else {
        $excess = $buffer.Length + $text.Length - $limit
        if ($excess -gt 0) { [void]$buffer.Remove(0, $excess) }
        [void]$buffer.Append($text)
    }
    return $truncated
}
function Request-ResultSave([System.Text.StringBuilder]$buffer, [string]$role, [switch]$Interrupted, [switch]$Truncated, $keyboard = $Host.UI.RawUI) {
    Write-Host ''
    Write-Host '  [S / Ы] Сохранить результат    [Enter / Esc] Пропустить'
    while ($true) {
        $key = $keyboard.ReadKey('NoEcho,IncludeKeyDown')
        if ($key.VirtualKeyCode -in 13,27 -or [int]$key.Character -in 13,27) { return }
        if ($key.VirtualKeyCode -ne 83 -and [string]$key.Character -notmatch '^[sы]$') { continue }
        try {
            [void][IO.Directory]::CreateDirectory($logs)
            $suffix = if ($Interrupted) { '-interrupted' } else { '' }
            $name = '{0:yyyyMMdd-HHmmss-fff}-{1}{2}-{3}.txt' -f (Get-Date),$role,$suffix,$PID
            $path = Join-Path $logs $name
            $notice = ''
            if ($Interrupted) { $notice += "[ТЕСТ ПРЕРВАН] Итоговая статистика и JSON могут быть неполными.`r`n" }
            if ($Truncated) { $notice += "[ВЫВОД СОКРАЩЁН] Сохранён конец вывода; JSON может быть неполным.`r`n" }
            [IO.File]::WriteAllText($path, $notice + $buffer.ToString())
            Write-Host "  Сохранено: $path"
            break
        } catch {
            Write-Host "  [ОШИБКА] Не удалось сохранить результат. $_"
            Write-Host '  [S / Ы] Повторить    [Enter / Esc] Пропустить'
        }
    }
    Wait-ForKey
}

function Test-ServerIdle([Text.StringBuilder]$buffer, [string]$role) {
    if ($role -ne 'server') { return $false }
    $text=$buffer.ToString()
    $accepted=[regex]::Matches($text,'(?m)^[^\r\n]*?Accepted connection from .*')
    $listening=[regex]::Matches($text,'(?m)^[^\r\n]*?Server listening on .*')
    return ($listening.Count -gt 0 -and (!$accepted.Count -or $listening[$listening.Count-1].Index -gt $accepted[$accepted.Count-1].Index))
}
function Invoke-Test([string[]]$options, $keyboard = $Host.UI.RawUI) {
    if ($supportsFlush -and $options -cnotcontains '--forceflush') {
        $options += '--forceflush'
    }
    # Keyboard can be supplied by an automated console test.
    try {
        $null = $keyboard.KeyAvailable
    } catch {
        throw "Консоль не поддерживает чтение клавиш. Откройте BAT в Windows Terminal или cmd.exe. $_"
    }
    $role = if ($options[0] -eq '-s') { 'server' } else { 'client' }
    $explicitLog = [bool]($options -cmatch '^--logfile(?:=|$)')
    $hasMeasurement = $false
    $bufferTruncated = $false
    $buffer = New-Object System.Text.StringBuilder
    Write-Host '  [Q / Й] или [Esc]  Остановить iperf3'
    if ($explicitLog) { Write-Host '  Запись в указанный вами файл через --logfile.' }
    Write-Host ''

    $process = New-Object System.Diagnostics.Process
    $started = $false
    $cancelled = $false
    try {
        $info = $process.StartInfo
        $info.FileName = $exe
        $info.WorkingDirectory = (Get-Location).ProviderPath
        $info.UseShellExecute = $false
        $info.CreateNoWindow = $true
        $info.RedirectStandardInput = $true
        $info.RedirectStandardOutput = $true
        $info.RedirectStandardError = $true
        # В аргументах Windows конечный \ перед закрывающей кавычкой удваивается.
        $quoted = foreach ($arg in $options) {
            if ($arg -match '\s|^$') { '"' + ($arg -replace '(\\+)$','$1$1') + '"' }
            else { $arg }
        }
        $info.Arguments = $quoted -join ' '
        try { $started = $process.Start() }
        catch { throw "Не удалось запустить '$exe'. Проверьте EXE и DLL. $($_.Exception.Message)" }
        if (!$started) { throw 'Не удалось запустить iperf3.' }

        $streams = @($process.StandardOutput, $process.StandardError)
        # Fixed-size reads also bound memory for a single very long JSON/output line.
        $chunks = @([char[]]::new(4096), [char[]]::new(4096))
        $pending = @('', '')
        $reads = @($streams[0].ReadAsync($chunks[0], 0, 4096), $streams[1].ReadAsync($chunks[1], 0, 4096))
        while ($reads[0] -or $reads[1] -or !$process.HasExited) {
            if (!$cancelled -and $keyboard.KeyAvailable) {
                $key = $keyboard.ReadKey('NoEcho,IncludeKeyDown,IncludeKeyUp')
                # VK_ESCAPE = 27, VK_Q = 81. Некоторые терминалы передают только символ.
                $stopKey = $key.VirtualKeyCode -eq 27 -or $key.VirtualKeyCode -eq 81 -or
                           [int]$key.Character -eq 27 -or [string]$key.Character -match '^[qQйЙ]$'
                if ($key.KeyDown -and $stopKey) {
                    Write-Host '  Остановка iperf3...'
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
                $lines = @()
                if ($count -eq 0) {
                    $reads[$i] = $null
                    if ($pending[$i].Length) { $lines = @($pending[$i]); $pending[$i] = '' }
                } else {
                    $text = $pending[$i] + [string]::new($chunks[$i], 0, $count)
                    $parts = @($text -split "`n")
                    $pending[$i] = $parts[-1]
                    for ($j = 0; $j -lt $parts.Count - 1; $j++) { $lines += $parts[$j].TrimEnd("`r") }
                    # Preserve long lines exactly in saved output; display them in bounded chunks.
                    if ($lines.Count -eq 0 -and $pending[$i].Length -ge 8192) {
                        Write-Host ('  ' + $pending[$i]) -NoNewline
                        if (!$explicitLog) {
                            $bufferTruncated = (Add-ResultLine $buffer $pending[$i] -NoNewline) -or $bufferTruncated
                            if ($pending[$i] -match '"bits_per_second"\s*:\s*\d') { $hasMeasurement = $true }
                        }
                        $pending[$i] = ''
                    }
                    $reads[$i] = $streams[$i].ReadAsync($chunks[$i], 0, 4096)
                }
                foreach ($line in $lines) {
                    Write-Host "  $line"
                    if (!$explicitLog) {
                        $bufferTruncated = (Add-ResultLine $buffer $line) -or $bufferTruncated
                        if (!$hasMeasurement -and $line -match '\d+(?:[.,]\d+)?\s*-\s*\d+(?:[.,]\d+)?\s+sec\s+\d|"bits_per_second"\s*:\s*\d') {
                            $hasMeasurement = $true
                        }
                    }
                }
            }
            if ($idle) {
                $activeReads = @($reads | Where-Object { $null -ne $_ })
                if ($activeReads.Count) { [void][Threading.Tasks.Task]::WaitAny([Threading.Tasks.Task[]]$activeReads, 25) }
                else { [Threading.Thread]::Sleep(25) }
            }
        }
        if (!$process.WaitForExit(3000)) { throw 'Процесс iperf3 не завершился за 3 секунды.' }
        if (!$cancelled) { Write-Host "  Код завершения iperf3: $($process.ExitCode)" }
        $code = $process.ExitCode
    } finally {
        try {
            if ($started -and !$process.HasExited) { $process.Kill() }
        } finally {
            $process.Dispose()
        }
    }
    $idleServer = Test-ServerIdle $buffer $role
    $interruptedMeasurement = $cancelled -and !$idleServer
    if ($hasMeasurement -and !$explicitLog) { Show-TestSummary $buffer $cancelled $code $bufferTruncated $role }
    if ($interruptedMeasurement -and ($hasMeasurement -or $explicitLog)) {
        Write-Host '  [ТЕСТ ПРЕРВАН] Итоговая статистика и JSON могут быть неполными.'
        if ($explicitLog) { Write-Host '  Файл --logfile также может содержать неполный результат.' }
    }
    if ($bufferTruncated) { Write-Host '  [ВЫВОД СОКРАЩЁН] Для сохранения доступен конец вывода (около 4 МиБ).' }
    if ($explicitLog -or !$hasMeasurement) {
        if (!$cancelled) { Wait-ForKey }
    } else {
        Request-ResultSave $buffer $role -Interrupted:$interruptedMeasurement -Truncated:$bufferTruncated -keyboard $keyboard
    }
    if ($cancelled) { return 130 }
    return $code
}

function Show-ConnectionExamples([int]$port, $network) {
    $bind = $network.Bind
    $family = if ($network.Dual) { 'InterNetwork' } else { $network.Address.AddressFamily }
    if ($bind -and $bind -notin '0.0.0.0','::') {
        Write-Host "  iperf3.exe -c $bind -p $port"
        Write-Host ''
        return
    }
    try {
        foreach ($nic in [Net.NetworkInformation.NetworkInterface]::GetAllNetworkInterfaces()) {
            if ($nic.OperationalStatus -ne 'Up') { continue }
            foreach ($entry in $nic.GetIPProperties().UnicastAddresses) {
                $ip = $entry.Address
                if ($ip.AddressFamily -ne $family -or [Net.IPAddress]::IsLoopback($ip)) { continue }
                Write-Host ('  {0,-15} ({1})' -f $ip,$nic.Name)
                Write-Host "    iperf3.exe -c $ip -p $port"
                Write-Host ''
            }
        }
    } catch { Write-Warning "Не удалось получить адреса интерфейсов. $_" }
}

function Read-ClientSettings {
    if (!(Test-Path -LiteralPath $settings -PathType Leaf)) { return }
    try {
        $saved = Get-Content -LiteralPath $settings -Raw -Encoding UTF8 | ConvertFrom-Json
        if ($saved -is [array] -or $saved.server -isnot [string] -or
            [string]::IsNullOrWhiteSpace($saved.port) -or
            ($null -ne $saved.options -and $saved.options -isnot [string])) {
            throw 'Неверный формат client.json.'
        }
        Test-Address $saved.server
        $saved.port = Get-Port $saved.port
        $null = Get-NetworkOptions @(Get-Options $saved.options)
        return $saved
    } catch {
        Write-Warning "Не удалось прочитать client.json. $_"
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
        Write-Warning "Не удалось сохранить client.json. $_"
    } finally {
        if ([IO.File]::Exists($tmp)) { [IO.File]::Delete($tmp) }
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
        $dialog.Title = 'Выберите iperf3.exe'
        $dialog.Filter = 'iperf3.exe|iperf3.exe'
        $dialog.InitialDirectory = (Get-Location).ProviderPath
        $dialog.RestoreDirectory = $true
        if ($dialog.ShowDialog() -eq 'OK') { return $dialog.FileName }
    } finally { $dialog.Dispose() }
}

function Find-Iperf {
    $localExe = Resolve-IperfPath '.\iperf3.exe'
    if ($localExe) { return $localExe }
    if ($env:IPERF_MODE -eq '--server') {
        $inherited = Resolve-IperfPath $env:IPERF_TOOL_EXE
        if ($inherited) { return $inherited }
    }
    $pathFile = Join-Path $root 'iperf3.path'
    if ([IO.File]::Exists($pathFile)) {
        try {
            $savedExe = Resolve-IperfPath ([IO.File]::ReadAllText($pathFile))
            if ($savedExe) { return $savedExe }
        } catch { Write-Warning "Не удалось прочитать путь к iperf3. $_" }
    }
    $cmd = Get-Command iperf3.exe -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($cmd) { return $cmd.Source }

    Show-Header "IPERF3 TOOLS v$env:IPERF_TOOL_VERSION"
    Write-Host '  Не удалось найти iperf3.exe.'
    Write-Host '  Укажите папку или полный путь к файлу. Скрипт запомнит выбор.'
    Write-Host '  [Enter] Выбрать файл    [Esc] Выход'
    Write-Host ''
    while ($true) {
        $path = Read-OptionLine '  ▸ Путь к iperf3'
        if ($null -eq $path) { return }
        if ([string]::IsNullOrWhiteSpace($path)) {
            try { $path = Select-IperfFile }
            catch {
                Write-Host '  Не удалось открыть окно выбора. Введите путь вручную.'
                continue
            }
            if (!$path) { continue }
        } else {
            $path = [Environment]::ExpandEnvironmentVariables($path)
        }
        $chosen = Resolve-IperfPath $path
        if (!$chosen) {
            Write-Host '  По этому пути нет файла iperf3.exe. Проверьте путь.'
            continue
        }
        try {
            [void][IO.Directory]::CreateDirectory($root)
            [IO.File]::WriteAllText($pathFile, $chosen)
        } catch {
            Write-Warning "Путь доступен только на время этого запуска. $_"
            Wait-ForKey
        }
        return $chosen
    }
}

$exe = Find-Iperf
if (!$exe) { exit 0 }
$env:IPERF_TOOL_EXE = $exe
$logs = Join-Path ([IO.Path]::GetDirectoryName($exe)) 'log'
try {
    $helpText = @(Get-IperfInfo $exe '--help')
    $version = (Get-IperfInfo $exe '--version' | Select-Object -First 1)
} catch {
    Write-Host "  [ОШИБКА] $($_.Exception.Message)"
    Wait-ForKey
    exit 1
}
$supportsFlush = [bool]($helpText -match '--forceflush')

if ($env:IPERF_MODE -eq '--server') {
    $port = Get-Port $env:IPERF_PORT
    $serverOptions = @(Get-Options $env:IPERF_TOOL_ARGS)
    $network = Get-NetworkOptions $serverOptions
    try {
        $port = Select-ServerPort $port $network
        if ($null -eq $port) { exit 0 }
    } catch {
        Write-Host "  Проверка порта недоступна. $_"
        Write-Host '  [Enter] Запустить iperf3 с исходным портом    [Esc] Отмена'
        if ($null -eq (Read-OptionLine '  ▸ Ваш выбор')) { exit 0 }
        $port = Get-Port $env:IPERF_PORT
    }
    $Host.UI.RawUI.WindowTitle = "iperf3 server :$port"
    Show-Header 'IPERF3 SERVER'
    Write-Host "  Имя хоста:  $env:COMPUTERNAME"
    Write-Host "  Порт:       $port"
    if ($env:IPERF_TOOL_ARGS) { Write-Host "  Параметры:  $env:IPERF_TOOL_ARGS" }
    Write-Host ''
    Show-ConnectionExamples $port $network
    try {
        $result = Invoke-Test (@('-s','-p',"$port") + $serverOptions)
    } catch {
        Write-Host "  [ОШИБКА] $_"
        Wait-ForKey
        exit 1
    }
    exit $result
}

$last = Read-ClientSettings
while ($true) {
    Show-Header "IPERF3 TOOLS v$env:IPERF_TOOL_VERSION"
    Write-Host "  $version"
    Write-Host ''
    Write-Host '   1. Клиент — новый тест'
    Write-Host '   2. Сервер'
    if ($last) {
        Write-Host "   3. Повторить клиент ($(Format-Endpoint $last.server $last.port))"
        Write-Host '   4. Изменить последний тест'
    } else {
        Write-Host '   3. Повторить клиент — нет сохранённого теста'
        Write-Host '   4. Изменить последний тест — нет сохранённого теста'
    }
    Write-Host ''
    Write-Host '   [Q / Й] или [Esc]  Выход'
    Write-Host ''
    $choice = Read-OptionLine '  ▸ Ваш выбор' -MainMenu
    if ($null -eq $choice) { break }
    if ($choice -notmatch '^[1-4]$' -or ($choice -in '3','4' -and !$last)) {
        Write-Host '  [ОШИБКА] Выберите доступный пункт меню.'
        Wait-ForKey
        continue
    }
    try {
        if ($choice -eq '2') {
            $port = 5201
            while ($true) {
                $value = Read-OptionLine "  ▸ Порт сервера (Enter — $port, Esc — меню)"
                if ($null -eq $value) { break }
                try { if ($value) { $port = Get-Port $value } } catch { Write-Host "  [ОШИБКА] $_"; continue }
                $serverLine = Read-Options 'server'
                if ($null -eq $serverLine) { continue }
                $env:IPERF_TOOL_ARGS = [string]$serverLine
                Start-Process $env:ComSpec -ArgumentList ('/d /v:off /s /c ""%IPERF_TOOL_FILE%" --server ' + $port + '"')
                break
            }
            continue
        }
        if ($choice -in '1','4') {
            $previous = if ($choice -eq '4') { $last } else { $null }
            $client = Read-ClientForm $previous
            if ($null -eq $client) { continue }
            $last = $client
            Save-ClientSettings $last
        }
        Write-Host ''
        Write-Host "  Подключение к $(Format-Endpoint $last.server $last.port) ..."
        if ($last.options) { Write-Host "  Параметры: $($last.options)" }
        Write-Host ''
        $null = Invoke-Test (@('-c',$last.server,'-p',"$($last.port)") + @(Get-Options $last.options))
    } catch { Write-Host "  [ОШИБКА] $_"; Wait-ForKey }
}
exit 0