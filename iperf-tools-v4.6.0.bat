@echo off
setlocal DisableDelayedExpansion
color 8E
set "IPERF_TOOL_VERSION=4.6.0"
title iperf3 tools v%IPERF_TOOL_VERSION%
set "IPERF_TOOL_FILE=%~f0"
set "IPERF_MODE=%~1"
set "IPERF_PORT=%~2"
powershell.exe -STA -NoLogo -NoProfile -Command "$source = [IO.File]::ReadAllText($env:IPERF_TOOL_FILE); $body = $source -split '(?m)^#!powershell\r?$', 2; if ($body.Count -ne 2) { exit 1 }; & ([scriptblock]::Create($body[1])); exit $LASTEXITCODE"
exit /b %errorlevel%
#!powershell
function Initialize-Messages {
    if ($script:Messages) { return }
    $script:Messages = @{
        Text001 = @{ ru = '  Для продолжения нажмите любую клавишу . . .'; en = '  Press any key to continue . . .' }
        Text002 = @{ ru = 'Введите порт от 1 до 65535.'; en = 'Enter a port from 1 to 65535.' }
        Text003 = @{ ru = 'Введите имя сервера или IP-адрес. IPv6 указывайте без скобок.'; en = 'Enter a server name or IP address. Enter IPv6 without brackets.' }
        Text004 = @{ ru = 'Закройте двойные кавычки.'; en = 'Close the double quotes.' }
        Text005 = @{ ru = 'Режим и порт задаются через меню. Уберите {0}.'; en = 'Choose the mode and port in the menu. Remove {0}.' }
        Text006 = @{ ru = 'Фоновый режим -D/--daemon недоступен: сервер должен оставаться под управлением этого окна.'; en = 'Background mode -D/--daemon is unavailable: keep the server under control of this window.' }
        Text007 = @{ ru = 'Указывайте короткие флаги отдельно, например -V -4 вместо -V4. Уберите {0}.'; en = 'Enter short flags separately, for example -V -4 instead of -V4. Remove {0}.' }
        Text009 = @{ ru = '  TCP-порт {0} занят или зарезервирован.'; en = '  TCP port {0} is in use or reserved.' }
        Text010 = @{ ru = 'Имя недоступно'; en = 'Name unavailable' }
        Text011 = @{ ru = '  Не удалось определить процесс для этого порта.'; en = '  Could not identify the process using this port.' }
        Text012 = @{ ru = 'Выберите один режим IP, -4 или -6.'; en = 'Choose one IP version: -4 or -6.' }
        Text013 = @{ ru = 'Укажите адрес после -B или --bind.'; en = 'Enter an address after -B or --bind.' }
        Text014 = @{ ru = 'Адрес {0} несовместим с выбранной версией IP.'; en = 'Address {0} is incompatible with the selected IP version.' }
        Text015 = @{ ru = 'Для проверки порта нужен IP-адрес. Указано {0}.'; en = 'An IP address is required to check the port. Received {0}.' }
        Text016 = @{ ru = '  Среди следующих 100 портов свободный не найден. Введите порт вручную.'; en = '  No free port found among the next 100 ports. Enter a port manually.' }
        Text017 = @{ ru = '  ▸ Другой порт (Enter — {0}, Esc — отмена)'; en = '  > Alternative port (Enter: {0}, Esc: cancel)' }
        Text018 = @{ ru = '  ▸ Другой порт (1–65535, Esc — отмена)'; en = '  > Alternative port (1-65535, Esc: cancel)' }
        Text019 = @{ ru = 'Введите номер порта или нажмите Esc.'; en = 'Enter a port number or press Esc.' }
        Text020 = @{ ru = '  [ОШИБКА] {0}'; en = '  [ERROR] {0}' }
        Text021 = @{ ru = 'Длительность теста, секунд'; en = 'Test duration, seconds' }
        Text022 = @{ ru = 'Число параллельных потоков'; en = 'Number of parallel streams' }
        Text023 = @{ ru = 'Обратное направление, от сервера к клиенту'; en = 'Reverse direction, from server to client' }
        Text024 = @{ ru = 'Передача в обе стороны одновременно'; en = 'Send in both directions simultaneously' }
        Text025 = @{ ru = 'Передавать данные по UDP'; en = 'Use UDP' }
        Text026 = @{ ru = 'Скорость на поток, бит/с (100M, 1G, 0 без лимита)'; en = 'Bit rate per stream (100M, 1G, 0 for unlimited)' }
        Text027 = @{ ru = 'Размер буфера сокета (256K, 1M)'; en = 'Socket buffer size (256K, 1M)' }
        Text028 = @{ ru = 'Пропустить первые секунды в статистике'; en = 'Omit initial seconds from statistics' }
        Text029 = @{ ru = 'TCP без задержки Нейгла'; en = 'Disable the TCP Nagle algorithm' }
        Text030 = @{ ru = 'Получить также результаты сервера'; en = 'Include server output' }
        Text031 = @{ ru = 'Завершить сервер после одного клиента'; en = 'Exit the server after one client' }
        Text032 = @{ ru = 'Простой до перезапуска, с -1 до выхода (сек.)'; en = 'Idle timeout; with -1, exit after timeout (seconds)' }
        Text033 = @{ ru = 'Максимальная длительность теста, секунд'; en = 'Maximum test duration, seconds' }
        Text034 = @{ ru = 'Интервал отчётов, секунд (0 только итог)'; en = 'Report interval, seconds (0 for final result only)' }
        Text035 = @{ ru = 'Привязка к локальному IP-адресу'; en = 'Bind to a local IP address' }
        Text036 = @{ ru = 'Только IPv4'; en = 'IPv4 only' }
        Text037 = @{ ru = 'Только IPv6'; en = 'IPv6 only' }
        Text038 = @{ ru = 'Результаты в формате JSON'; en = 'JSON output' }
        Text039 = @{ ru = 'Добавлять время к строкам отчёта'; en = 'Add timestamps to report lines' }
        Text040 = @{ ru = 'ПАРАМЕТРЫ КЛИЕНТА'; en = 'CLIENT OPTIONS' }
        Text041 = @{ ru = 'ПАРАМЕТРЫ СЕРВЕРА'; en = 'SERVER OPTIONS' }
        Text042 = @{ ru = '  Выбрано: {0}'; en = '  Selected: {0}' }
        Text043 = @{ ru = '  Параметры по умолчанию'; en = '  Default options' }
        Text044 = @{ ru = '  Номер — добавить или убрать. Enter — применить. 0 — очистить.'; en = '  Number: toggle an option. Enter: apply. 0: clear.' }
        Text045 = @{ ru = '  ? — полная справка iperf3. [Esc] — вернуться к ручному вводу.'; en = '  ?: full iperf3 help. Esc: return to manual input.' }
        Text046 = @{ ru = '  ▸ Ваш выбор'; en = '  > Your choice' }
        Text047 = @{ ru = 'Введите номер из списка.'; en = 'Enter a number from the list.' }
        Text048 = @{ ru = '  ▸ {0} (Enter = {1}, Esc — отмена)'; en = '  > {0} (Enter: {1}, Esc: cancel)' }
        Text049 = @{ ru = 'Проверьте значение {0}. Пример ввода — {1}.'; en = 'Check the value for {0}. Example: {1}.' }
        Text050 = @{ ru = '  Текущие параметры: {0}'; en = '  Current options: {0}' }
        Text051 = @{ ru = 'по умолчанию'; en = 'default' }
        Text052 = @{ ru = '  ▸ Параметры: Enter — оставить, - — очистить, ? — список, Esc — назад'; en = '  > Options: Enter: keep, -: clear, ?: list, Esc: back' }
        Text053 = @{ ru = '  ▸ Параметры вручную: ? — список, Enter — пропустить, Esc — назад'; en = '  > Manual options: ?: list, Enter: skip, Esc: back' }
        Text054 = @{ ru = '  [ОШИБКА] {0}'; en = '  [ERROR] {0}' }
        Text055 = @{ ru = '  Esc — предыдущее поле; из адреса — главное меню.'; en = '  Esc: previous field; from the address field: main menu.' }
        Text056 = @{ ru = '  ▸ Адрес сервера{0}'; en = '  > Server address{0}' }
        Text057 = @{ ru = '  ▸ Порт сервера (Enter — {0})'; en = '  > Server port (Enter: {0})' }
        Text058 = @{ ru = '  [ОШИБКА] {0}'; en = '  [ERROR] {0}' }
        Text059 = @{ ru = 'бит/с'; en = 'bit/s' }
        Text060 = @{ ru = 'Кбит/с'; en = 'Kbit/s' }
        Text061 = @{ ru = 'Мбит/с'; en = 'Mbit/s' }
        Text062 = @{ ru = 'Гбит/с'; en = 'Gbit/s' }
        Text063 = @{ ru = 'Тбит/с'; en = 'Tbit/s' }
        Text064 = @{ ru = 'Пбит/с'; en = 'Pbit/s' }
        Text065 = @{ ru = 'байт'; en = 'bytes' }
        Text066 = @{ ru = 'КиБ'; en = 'KiB' }
        Text067 = @{ ru = 'МиБ'; en = 'MiB' }
        Text068 = @{ ru = 'ГиБ'; en = 'GiB' }
        Text069 = @{ ru = 'ТиБ'; en = 'TiB' }
        Text070 = @{ ru = 'ПиБ'; en = 'PiB' }
        Text071 = @{ ru = '  {0}: {1} | {2} | {3:0.##} с'; en = '  {0}: {1} | {2} | {3:0.##} s' }
        Text072 = @{ ru = 'jitter {0:0.###} мс'; en = 'jitter {0:0.###} ms' }
        Text073 = @{ ru = 'потери {0:0.##} %'; en = 'loss {0:0.##} %' }
        Text074 = @{ ru = '  Сервер остановлен в ожидании подключения; активного измерения нет.'; en = '  Server stopped while waiting for a connection; no active measurement.' }
        Text075 = @{ ru = 'Прерван'; en = 'Interrupted' }
        Text076 = @{ ru = 'Завершён'; en = 'Completed' }
        Text077 = @{ ru = 'Ошибка, код {0}'; en = 'Error, exit code {0}' }
        Text078 = @{ ru = '  ИТОГ ТЕСТА: {0}'; en = '  TEST SUMMARY: {0}' }
        Text079 = @{ ru = '  Данные неполные; приведены доступные измерения.'; en = '  Incomplete data; showing the available measurements.' }
        Text080 = @{ ru = '  Текущее измерение JSON не подтверждено. Завершённые тесты доступны в журнале.'; en = '  Current JSON measurement is unconfirmed. Completed tests remain in the output log.' }
        Text081 = @{ ru = 'Скорость'; en = 'Speed' }
        Text082 = @{ ru = 'Клиент -> сервер'; en = 'Client -> server' }
        Text083 = @{ ru = 'Сервер -> клиент'; en = 'Server -> client' }
        Text084 = @{ ru = '  {0}: нет итоговых данных'; en = '  {0}: no final data' }
        Text085 = @{ ru = '  Итоговая статистика iperf ещё не сформирована.'; en = '  Final iperf statistics are not available yet.' }
        Text086 = @{ ru = '  JSON неполный или содержит диагностику; подробности в выводе выше.'; en = '  JSON is incomplete or includes diagnostics; see the full output above.' }
        Text087 = @{ ru = 'Клиент -> сервер'; en = 'Client -> server' }
        Text088 = @{ ru = 'Клиент -> сервер'; en = 'Client -> server' }
        Text089 = @{ ru = 'Сервер -> клиент'; en = 'Server -> client' }
        Text090 = @{ ru = 'Сервер -> клиент'; en = 'Server -> client' }
        Text091 = @{ ru = 'Скорость'; en = 'Speed' }
        Text092 = @{ ru = '  В текущем тесте ещё нет измерений.'; en = '  No measurements in the current test yet.' }
        Text093 = @{ ru = 'Процесс не запустился.'; en = 'The process did not start.' }
        Text094 = @{ ru = 'Нет ответа за 10 секунд.'; en = 'No response within 10 seconds.' }
        Text095 = @{ ru = 'Код {0}. {1} {2}'; en = 'Exit code {0}. {1} {2}' }
        Text096 = @{ ru = 'Пустой ответ. {0}'; en = 'Empty response. {0}' }
        Text097 = @{ ru = 'Не удалось выполнить {0} для ''{1}''. Проверьте EXE и DLL рядом с ним. {2}'; en = 'Could not run {0} for ''{1}''. Check the EXE and adjacent DLLs. {2}' }
        Text098 = @{ ru = 'Слишком маленький лимит буфера.'; en = 'The buffer limit is too small.' }
        Text099 = @{ ru = '  [S / Ы] Сохранить результат    [Enter / Esc] Пропустить'; en = '  [S] Save result    [Enter / Esc] Skip' }
        Text101 = @{ ru = '[ТЕСТ ПРЕРВАН] Итоговая статистика и JSON могут быть неполными.
'; en = '[TEST INTERRUPTED] Final statistics and JSON may be incomplete.
' }
        Text102 = @{ ru = '[ВЫВОД СОКРАЩЁН] Сохранён конец вывода; JSON может быть неполным.
'; en = '[OUTPUT TRUNCATED] Only the end of the output is retained; JSON may be incomplete.
' }
        Text103 = @{ ru = '  Сохранено: {0}'; en = '  Saved: {0}' }
        Text104 = @{ ru = '  [ОШИБКА] Не удалось сохранить результат. {0}'; en = '  [ERROR] Could not save the result. {0}' }
        Text105 = @{ ru = '  [S / Ы] Повторить    [Enter / Esc] Пропустить'; en = '  [S] Retry    [Enter / Esc] Skip' }
        Text106 = @{ ru = 'Консоль не поддерживает чтение клавиш. Откройте BAT в Windows Terminal или cmd.exe. {0}'; en = 'This console does not support keyboard input. Open the BAT in Windows Terminal or cmd.exe. {0}' }
        Text107 = @{ ru = '  [Q / Й] или [Esc]  Остановить iperf3'; en = '  [Q] or [Esc] Stop iperf3' }
        Text108 = @{ ru = '  Запись в указанный вами файл через --logfile.'; en = '  Writing to the file specified with --logfile.' }
        Text109 = @{ ru = 'Не удалось запустить ''{0}''. Проверьте EXE и DLL. {1}'; en = 'Could not start ''{0}''. Check the EXE and DLLs. {1}' }
        Text110 = @{ ru = 'Не удалось запустить iperf3.'; en = 'Could not start iperf3.' }
        Text112 = @{ ru = '  Остановка iperf3...'; en = '  Stopping iperf3...' }
        Text113 = @{ ru = 'Процесс iperf3 не завершился за 3 секунды.'; en = 'The iperf3 process did not exit within 3 seconds.' }
        Text114 = @{ ru = '  Код завершения iperf3: {0}'; en = '  iperf3 exit code: {0}' }
        Text115 = @{ ru = '  [ТЕСТ ПРЕРВАН] Итоговая статистика и JSON могут быть неполными.'; en = '  [TEST INTERRUPTED] Final statistics and JSON may be incomplete.' }
        Text116 = @{ ru = '  Файл --logfile также может содержать неполный результат.'; en = '  The --logfile file may also contain an incomplete result.' }
        Text117 = @{ ru = '  [ВЫВОД СОКРАЩЁН] Для сохранения доступен конец вывода (около 4 МиБ).'; en = '  [OUTPUT TRUNCATED] Only the end is available for saving (about 4 MiB).' }
        Text118 = @{ ru = 'Не удалось получить адреса интерфейсов. {0}'; en = 'Could not retrieve interface addresses. {0}' }
        Text119 = @{ ru = 'Неверный формат client.json.'; en = 'Invalid client.json format.' }
        Text120 = @{ ru = 'Не удалось прочитать client.json. {0}'; en = 'Could not read client.json. {0}' }
        Text121 = @{ ru = 'Не удалось сохранить client.json. {0}'; en = 'Could not save client.json. {0}' }
        Text122 = @{ ru = 'Выберите iperf3.exe'; en = 'Select iperf3.exe' }
        Text123 = @{ ru = 'Не удалось прочитать путь к iperf3. {0}'; en = 'Could not read the iperf3 path. {0}' }
        Text124 = @{ ru = '  Не удалось найти iperf3.exe.'; en = '  Could not find iperf3.exe.' }
        Text125 = @{ ru = '  Укажите папку или полный путь к файлу. Скрипт запомнит выбор.'; en = '  Enter a folder or full file path. Your selection will be remembered.' }
        Text126 = @{ ru = '  [Enter] Выбрать файл    [Esc] Выход'; en = '  [Enter] Browse for file    [Esc] Exit' }
        Text127 = @{ ru = '  ▸ Путь к iperf3'; en = '  > Path to iperf3' }
        Text128 = @{ ru = '  Не удалось открыть окно выбора. Введите путь вручную.'; en = '  Could not open the file dialog. Enter the path manually.' }
        Text129 = @{ ru = '  По этому пути нет файла iperf3.exe. Проверьте путь.'; en = '  No iperf3.exe at this path. Check the path.' }
        Text130 = @{ ru = 'Путь доступен только на время этого запуска. {0}'; en = 'The path is available only for this session. {0}' }
        Text131 = @{ ru = '  [ОШИБКА] {0}'; en = '  [ERROR] {0}' }
        Text132 = @{ ru = '  Проверка порта недоступна. {0}'; en = '  Port check unavailable. {0}' }
        Text133 = @{ ru = '  [Enter] Запустить iperf3 с исходным портом    [Esc] Отмена'; en = '  [Enter] Start iperf3 on the original port    [Esc] Cancel' }
        Text134 = @{ ru = '  ▸ Ваш выбор'; en = '  > Your choice' }
        Text135 = @{ ru = '  Имя хоста:  {0}'; en = '  Host name:  {0}' }
        Text136 = @{ ru = '  Порт:       {0}'; en = '  Port:       {0}' }
        Text137 = @{ ru = '  Параметры:  {0}'; en = '  Options:    {0}' }
        Text138 = @{ ru = '  [ОШИБКА] {0}'; en = '  [ERROR] {0}' }
        Text139 = @{ ru = '   1. Клиент — новый тест'; en = '   1. Client - new test' }
        Text140 = @{ ru = '   2. Сервер'; en = '   2. Server' }
        Text141 = @{ ru = '   3. Повторить клиент ({0})'; en = '   3. Repeat client ({0})' }
        Text142 = @{ ru = '   4. Изменить последний тест'; en = '   4. Edit last test' }
        Text143 = @{ ru = '   3. Повторить клиент — нет сохранённого теста'; en = '   3. Repeat client - no saved test' }
        Text144 = @{ ru = '   4. Изменить последний тест — нет сохранённого теста'; en = '   4. Edit last test - no saved test' }
        Text145 = @{ ru = '   [Q / Й] или [Esc]  Выход'; en = '   [Q] or [Esc] Exit' }
        Text146 = @{ ru = '  ▸ Ваш выбор'; en = '  > Your choice' }
        Text147 = @{ ru = '  [ОШИБКА] Выберите доступный пункт меню.'; en = '  [ERROR] Choose an available menu item.' }
        Text148 = @{ ru = '  ▸ Порт сервера (Enter — {0}, Esc — меню)'; en = '  > Server port (Enter: {0}, Esc: menu)' }
        Text149 = @{ ru = '  [ОШИБКА] {0}'; en = '  [ERROR] {0}' }
        Text150 = @{ ru = '  Подключение к {0} ...'; en = '  Connecting to {0} ...' }
        Text151 = @{ ru = '  Параметры: {0}'; en = '  Options: {0}' }
        Text152 = @{ ru = '  [ОШИБКА] {0}'; en = '  [ERROR] {0}' }
        KeepAddress = @{ru=' (Enter — {0})'; en=' (Enter: {0})'}
        OptionsMenu = @{ru='   5. Опции'; en='   5. Options'}
        OptionsTitle = @{ru='ОПЦИИ'; en='OPTIONS'}
        LanguageItem = @{ru='   1. Язык: {0}'; en='   1. Language: {0}'}
        ThemeItem = @{ru='   2. Оформление: {0}'; en='   2. Appearance: {0}'}
        BackHint = @{ru='   [Esc] Назад'; en='   [Esc] Back'}
        ThemeTitle = @{ru='ОФОРМЛЕНИЕ'; en='APPEARANCE'}
        ThemeClassic = @{ru='Стандартное'; en='Classic'}
        ThemeDark = @{ru='Тёмное'; en='Dark'}
        ThemeLight = @{ru='Светлое'; en='Light'}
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
    $colors = switch ($theme) {
        'classic' { @('DarkGray','Yellow') }
        'dark' { @('Black','Gray') }
        'light' { @('White','Black') }
    }
    $Host.UI.RawUI.BackgroundColor = $colors[0]
    $Host.UI.RawUI.ForegroundColor = $colors[1]
    $script:UiTheme = $theme
    $env:IPERF_TOOL_THEME = $theme
}

function Read-UiPreferences {
    $path = Join-Path $root 'preferences.json'
    $result = [pscustomobject]@{language=$null; theme='classic'}
    if (![IO.File]::Exists($path)) { return $result }
    if ((Get-Item -LiteralPath $path).Length -gt 4096) { throw (Get-Text 'PrefsFormatError') }
    $json = [IO.File]::ReadAllText($path).Trim()
    if (!$json.StartsWith('{')) { throw (Get-Text 'PrefsFormatError') }
    $saved = $json | ConvertFrom-Json
    if ((!([object]::ReferenceEquals($null,$saved.language)) -and
         ($saved.language -isnot [string] -or $saved.language -cnotin 'ru','en')) -or
        (!([object]::ReferenceEquals($null,$saved.theme)) -and
         ($saved.theme -isnot [string] -or $saved.theme -cnotin 'classic','dark','light'))) {
        throw (Get-Text 'PrefsFormatError')
    }
    if ($null -ne $saved.language) { $result.language = [string]$saved.language }
    if ($null -ne $saved.theme) { $result.theme = [string]$saved.theme }
    return $result
}

function Save-UiPreference([ValidateSet('language','theme')][string]$name, [string]$value) {
    if (($name -eq 'language' -and $value -cnotin 'ru','en') -or
        ($name -eq 'theme' -and $value -cnotin 'classic','dark','light')) { throw (Get-Text 'PrefsFormatError') }
    $mutex = [Threading.Mutex]::new($false, 'Local\iperf-tools-preferences')
    $owned = $false
    $tmp = $null
    try {
        try { $owned = $mutex.WaitOne(5000) } catch [Threading.AbandonedMutexException] { $owned = $true }
        if (!$owned) { throw (Get-Text 'PrefsLockError') }
        $saved = Read-UiPreferences
        $saved.$name = $value
        [void][IO.Directory]::CreateDirectory($root)
        $path = Join-Path $root 'preferences.json'
        $tmp = Join-Path $root ([guid]::NewGuid().ToString('N') + '.tmp')
        [IO.File]::WriteAllText($tmp, ($saved | ConvertTo-Json))
        if ([IO.File]::Exists($path)) { [IO.File]::Replace($tmp, $path, [Management.Automation.Language.NullString]::Value) }
        else { [IO.File]::Move($tmp, $path) }
    } finally {
        try { if ($tmp -and [IO.File]::Exists($tmp)) { [IO.File]::Delete($tmp) } }
        finally { if ($owned) { $mutex.ReleaseMutex() }; $mutex.Dispose() }
    }
}

function Select-UiLanguage {
    while ($true) {
        Show-Header 'LANGUAGE / ЯЗЫК'
        Write-Host '   1. Русский'
        Write-Host '   2. English'
        $current = if ($script:UiLanguage -eq 'en') { 'English' } else { 'Русский' }
        $choice = Read-OptionLine "  > 1 / 2 (Enter: $current, Esc)"
        if ($null -eq $choice) { return $false }
        if (!$choice) { $language = if ($script:UiLanguage -eq 'en') { 'en' } else { 'ru' } }
        elseif ($choice -eq '1') { $language = 'ru' }
        elseif ($choice -eq '2') { $language = 'en' }
        else { Write-Host (Get-Text 'InvalidChoice'); Wait-ForKey; continue }
        Set-UiLanguage $language
        try { Save-UiPreference 'language' $language }
        catch { Write-Warning (Get-Text 'PrefsSaveError' @($_.Exception.Message)); Wait-ForKey }
        return $true
    }
}

function Select-UiTheme {
    while ($true) {
        Show-Header (Get-Text 'ThemeTitle')
        $themes = @('classic','dark','light')
        $labels = @('ThemeClassic','ThemeDark','ThemeLight')
        for ($i=0; $i -lt $themes.Count; $i++) {
            $mark = if ($script:UiTheme -eq $themes[$i]) { '*' } else { ' ' }
            Write-Host ('   {0}. [{1}] {2}' -f ($i+1),$mark,(Get-Text $labels[$i]))
        }
        Write-Host (Get-Text 'BackHint')
        $choice = Read-OptionLine (Get-Text 'Text046')
        if ($null -eq $choice) { return }
        if ($choice -notmatch '^[1-3]$') { Write-Host (Get-Text 'InvalidChoice'); Wait-ForKey; continue }
        $theme = $themes[[int]$choice-1]
        Set-UiTheme $theme
        try { Save-UiPreference 'theme' $theme }
        catch { Write-Warning (Get-Text 'PrefsSaveError' @($_.Exception.Message)); Wait-ForKey }
        return
    }
}

function Show-UiOptions {
    while ($true) {
        Show-Header (Get-Text 'OptionsTitle')
        $language = if ($script:UiLanguage -eq 'en') { 'English' } else { 'Русский' }
        $themeKey = switch ($script:UiTheme) { 'dark' {'ThemeDark'}; 'light' {'ThemeLight'}; default {'ThemeClassic'} }
        Write-Host (Get-Text 'LanguageItem' @($language))
        Write-Host (Get-Text 'ThemeItem' @((Get-Text $themeKey)))
        Write-Host (Get-Text 'BackHint')
        $choice = Read-OptionLine (Get-Text 'Text046')
        if ($null -eq $choice) { return }
        if ($choice -eq '1') { $null = Select-UiLanguage }
        elseif ($choice -eq '2') { Select-UiTheme }
        else { Write-Host (Get-Text 'InvalidChoice'); Wait-ForKey }
    }
}

function Initialize-Interface {
    Initialize-Messages
    Set-UiLanguage 'ru'
    try { $saved = Read-UiPreferences }
    catch { Write-Warning (Get-Text 'PrefsReadError' @($_.Exception.Message)); $saved = [pscustomobject]@{language=$null;theme='classic'} }
    if ($env:IPERF_MODE -eq '--server') {
        # A server window inherits its parent's active selection, including session-only changes.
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
    Write-Host (Get-Text 'Text001') -NoNewline
    [void][Console]::ReadKey($true)
    Write-Host ''
}

function Get-Port([string]$value) {
    if (!$value) { return 5201 }
    [uint16]$number = 0
    if ($value -notmatch '^[0-9]+$' -or ![uint16]::TryParse($value, [ref]$number) -or $number -eq 0) {
        throw (Get-Text 'Text002')
    }
    return [int]$number
}

function Test-Address([string]$value) {
    if ([Uri]::CheckHostName($value) -eq 'Unknown' -or $value -notmatch '^[a-zA-Z0-9:][a-zA-Z0-9:._%\-]*$') {
        throw (Get-Text 'Text003')
    }
}

function Get-Options([string]$line) {
    if ([string]::IsNullOrWhiteSpace($line)) { return }
    if ([regex]::Matches($line, '"').Count % 2) { throw (Get-Text 'Text004') }
    foreach ($match in [regex]::Matches($line,'(?:[^\s"]+|"[^"]*")+')) {
        $word = $match.Value.Replace('"','')
        if ($word -cmatch '^--(?:port|client|server)(?:=|$)|^-(?:[46uRVJd1DZNhv]*[psc])' -or $word -eq '--') {
            throw (Get-Text 'Text005' @(($word)))
        }
        if ($word -cmatch '^--da(?:e(?:m(?:o(?:n)?)?)?)?(?:=|$)|^-D') {
            throw (Get-Text 'Text006')
        }
        if ($word -cmatch '^-[46uRVJd1DZNhv].+') {
            throw (Get-Text 'Text007' @(($word)))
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
    Write-Host (Get-Text 'Text009' @(($number)))
    $found = $false
    # В netstat у слушающего сокета удалённый порт равен 0 при любом языке Windows.
    $pattern = '^\s*TCP\s+(\S+:' + $number + ')\s+\S+:0\s+\S+\s+(\d+)\s*$'
    foreach ($row in (& "$env:SystemRoot\System32\netstat.exe" -ano)) {
        if ($row -notmatch $pattern) { continue }
        $endpoint = $Matches[1]
        $ownerId = [int]$Matches[2]
        $owner = Get-Process -Id $ownerId -ErrorAction SilentlyContinue
        $name = if ($owner) { $owner.ProcessName } else { (Get-Text 'Text010') }
        Write-Host "    $endpoint    $name    PID $ownerId"
        $found = $true
    }
    if (!$found) { Write-Host (Get-Text 'Text011') }
}

function Get-NetworkOptions([string[]]$options) {
    $ipv4 = $options -ccontains '-4' -or $options -ccontains '--version4'
    $ipv6 = $options -ccontains '-6' -or $options -ccontains '--version6'
    if ($ipv4 -and $ipv6) { throw (Get-Text 'Text012') }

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
            throw (Get-Text 'Text013')
        }
        # Повторный bind: последнее значение.
    }

    $ip = $null
    if ($bind -and [Net.IPAddress]::TryParse($bind, [ref]$ip)) {
        if (($ipv4 -and $ip.AddressFamily -eq 'InterNetworkV6') -or
            ($ipv6 -and $ip.AddressFamily -eq 'InterNetwork')) {
            throw (Get-Text 'Text014' @(($bind)))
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
    if (!$address) { throw (Get-Text 'Text015' @(($($network.Bind)))) }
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
            Write-Host (Get-Text 'Text016')
            $candidate = $null
        }
        while ($true) {
            $prompt = if ($null -ne $candidate) { (Get-Text 'Text017' @(($candidate))) }
                      else { (Get-Text 'Text018') }
            $answer = Read-OptionLine $prompt
            if ($null -eq $answer) { return $null }
            try {
                if (!$answer -and $null -eq $candidate) { throw (Get-Text 'Text019') }
                $number = if ($answer) { Get-Port $answer } else { $candidate }
                break
            } catch { Write-Host (Get-Text 'Text020' @(($_))) }
        }
    }
    return $number
}

function Select-TestOptions([string]$role) {
    $items = @(
        if ($role -eq 'client') {
            New-OptionItem '-t' (Get-Text 'Text021') '30'
            New-OptionItem '-P' (Get-Text 'Text022') '4'
            New-OptionItem '-R' (Get-Text 'Text023')
            if ($helpText -cmatch '--bidir\b') {
                New-OptionItem '--bidir' (Get-Text 'Text024')
            }
            New-OptionItem '-u' (Get-Text 'Text025')
            New-OptionItem '-b' (Get-Text 'Text026') '100M' '^(0|[1-9][0-9]*[KMG]?)$'
            New-OptionItem '-w' (Get-Text 'Text027') '1M' '^[1-9][0-9]*[KMG]?$'
            New-OptionItem '-O' (Get-Text 'Text028') '3'
            New-OptionItem '-N' (Get-Text 'Text029')
            if ($helpText -cmatch '--get-server-output\b') {
                New-OptionItem '--get-server-output' (Get-Text 'Text030')
            }
        } else {
            New-OptionItem '-1' (Get-Text 'Text031')
            if ($helpText -cmatch '--idle-timeout\b') {
                New-OptionItem '--idle-timeout' (Get-Text 'Text032') '60'
            }
            if ($helpText -cmatch '--server-max-duration\b') {
                New-OptionItem '--server-max-duration' (Get-Text 'Text033') '60'
            }
        }
        New-OptionItem '-i' (Get-Text 'Text034') '1' '^(0|[1-9][0-9]*)(\.[0-9]+)?$'
        New-OptionItem '-B' (Get-Text 'Text035') '127.0.0.1' '^[a-f0-9:.%]+$'
        New-OptionItem '-4' (Get-Text 'Text036')
        New-OptionItem '-6' (Get-Text 'Text037')
        New-OptionItem '-J' (Get-Text 'Text038')
        if ($helpText -cmatch '--timestamps\b') {
            New-OptionItem '--timestamps' (Get-Text 'Text039')
        }
    )
    $title = if ($role -eq 'client') { (Get-Text 'Text040') } else { (Get-Text 'Text041') }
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
        if ($line) { Write-Host (Get-Text 'Text042' @(($line))) } else { Write-Host (Get-Text 'Text043') }
        Write-Host (Get-Text 'Text044')
        Write-Host (Get-Text 'Text045')
        if ($message) {
            Write-Host "  $message"
            $message = ''
        }
        $pick = Read-OptionLine (Get-Text 'Text046')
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
            $message = (Get-Text 'Text047')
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
            $value = Read-OptionLine (Get-Text 'Text048' @(($($item.Label)),($($item.Example))))
            if ($null -eq $value -or $value -eq '-') { continue }
            if ([string]::IsNullOrWhiteSpace($value)) { $value = $item.Example }
            $value = $value.Trim()
            $ip = $null
            if ($value -notmatch $item.Pattern -or ($flag -ceq '-B' -and ![Net.IPAddress]::TryParse($value,[ref]$ip))) {
                $message = (Get-Text 'Text049' @(($flag),($($item.Example))))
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
        if ($Editing) { Write-Host (Get-Text 'Text050' @(($(if ($defaultLine) { $defaultLine } else { (Get-Text 'Text051') })))) }
        $prompt = if ($Editing) { (Get-Text 'Text052') }
                  else { (Get-Text 'Text053') }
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
        } catch { Write-Host (Get-Text 'Text054' @(($_))) }
    }
}

function Read-ClientForm($previous) {
    $editing = $null -ne $previous
    $server = if ($editing) { [string]$previous.server } else { '' }
    $port = if ($editing) { [int]$previous.port } else { 5201 }
    $line = if ($editing) { [string]$previous.options } else { '' }
    $step = 0
    Write-Host (Get-Text 'Text055')
    while ($true) {
        try {
            switch ($step) {
                0 {
                    $hint = if ($server) { (Get-Text 'KeepAddress' @($server)) } else { '' }
                    $value = Read-OptionLine (Get-Text 'Text056' @(($hint)))
                    if ($null -eq $value) { return $null }
                    $candidate = if ($value) { $value.Trim() } else { $server }
                    Test-Address $candidate
                    $server = $candidate
                    $step = 1
                }
                1 {
                    $value = Read-OptionLine (Get-Text 'Text057' @(($port)))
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
        } catch { Write-Host (Get-Text 'Text058' @(($_))) }
    }
}

function Format-Measure([double]$value, [string[]]$units, [double]$radix) {
    $i = 0
    while ($value -ge $radix -and $i -lt $units.Count - 1) { $value /= $radix; $i++ }
    return ('{0:0.##} {1}' -f $value,$units[$i])
}

function Write-Measurement([string]$label, [double]$rate, [double]$bytes, [double]$seconds, $jitter, $loss) {
    $speed = Format-Measure $rate @((Get-Text 'Text059'),(Get-Text 'Text060'),(Get-Text 'Text061'),(Get-Text 'Text062'),(Get-Text 'Text063'),(Get-Text 'Text064')) 1000
    $volume = Format-Measure $bytes @((Get-Text 'Text065'),(Get-Text 'Text066'),(Get-Text 'Text067'),(Get-Text 'Text068'),(Get-Text 'Text069'),(Get-Text 'Text070')) 1024
    Write-Host ((Get-Text 'Text071') -f $label,$speed,$volume,$seconds)
    $details = @()
    if ($null -ne $jitter) { $details += ((Get-Text 'Text072') -f [double]$jitter) }
    if ($null -ne $loss) { $details += ((Get-Text 'Text073') -f [double]$loss) }
    if ($details.Count) { Write-Host ('  UDP: ' + ($details -join '; ')) }
}

function Show-TestSummary([Text.StringBuilder]$buffer, [bool]$cancelled, [int]$code, [bool]$truncated, [string]$role = 'client') {
    $text = $buffer.ToString()
    # Native server output contains multiple tests: only the current connection is relevant.
    $serverState = Get-ServerState $text
    if ($role -eq 'server' -and $serverState.Idle) {
        Write-Host (Get-Text 'Text074')
        return
    }
    if ($role -eq 'server' -and $serverState.ConnectionStart -ge 0) { $text = $text.Substring($serverState.ConnectionStart) }
    Write-Host ''
    $status = if ($cancelled) { (Get-Text 'Text075') } elseif ($code -eq 0) { (Get-Text 'Text076') } else { (Get-Text 'Text077' @(($code))) }
    Write-Host (Get-Text 'Text078' @(($status)))
    if ($cancelled -or $truncated) { Write-Host (Get-Text 'Text079') }
    if ($text.TrimStart().StartsWith('{') -and !$truncated) {
        # A persistent JSON server emits nothing while the next test is in progress.
        # Do not present an older completed JSON object as the interrupted test.
        if ($role -eq 'server' -and $cancelled) {
            Write-Host (Get-Text 'Text080')
            return
        }
        try {
            $json = $text | ConvertFrom-Json
            $groups = ,@('sum_received','sum_sent',(Get-Text 'Text081'))
            if ($json.start.test_start.bidir) {
                $groups = @(@('sum_received','sum_sent',(Get-Text 'Text082')),
                            @('sum_received_bidir_reverse','sum_sent_bidir_reverse',(Get-Text 'Text083')))
            }
            $shown = $false
            foreach ($group in $groups) {
                $sum = $json.end.($group[0])
                if ($null -eq $sum -or $null -eq $sum.bits_per_second) { $sum = $json.end.($group[1]) }
                if (($null -eq $sum -or $null -eq $sum.bits_per_second) -and !$json.start.test_start.bidir) { $sum = $json.end.sum }
                if ($null -eq $sum -or $null -eq $sum.bits_per_second) { Write-Host ((Get-Text 'Text084') -f $group[2]); continue }
                $loss = $sum.lost_percent
                if ($null -eq $loss -and $null -ne $sum.lost_packets -and $sum.packets -gt 0) {
                    $loss = 100.0 * $sum.lost_packets / $sum.packets
                }
                Write-Measurement $group[2] $sum.bits_per_second $sum.bytes $sum.seconds $sum.jitter_ms $loss
                $shown = $true
            }
            if (!$shown) { Write-Host (Get-Text 'Text085') }
            return
        } catch { Write-Host (Get-Text 'Text086'); return }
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
            'TX-C' { (Get-Text 'Text087') }; 'RX-S' { (Get-Text 'Text088') }
            'RX-C' { (Get-Text 'Text089') }; 'TX-S' { (Get-Text 'Text090') }; default { (Get-Text 'Text091') }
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
    if (!$rows.Count) { Write-Host (Get-Text 'Text092'); return }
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
        if (!$started) { throw (Get-Text 'Text093') }
        $stdout = $process.StandardOutput.ReadToEndAsync()
        $stderr = $process.StandardError.ReadToEndAsync()
        if (!$process.WaitForExit(10000)) { throw (Get-Text 'Text094') }
        $outText = $stdout.GetAwaiter().GetResult()
        $errText = $stderr.GetAwaiter().GetResult()
        if ($process.ExitCode -ne 0) {
            throw (Get-Text 'Text095' @(($($process.ExitCode)),($errText),($outText)))
        }
        if ([string]::IsNullOrWhiteSpace($outText)) { throw (Get-Text 'Text096' @(($errText))) }
        return $outText -split '\r?\n'
    } catch {
        throw (Get-Text 'Text097' @(($argument),($path),($($_.Exception.Message))))
    } finally {
        try { if ($started -and !$process.HasExited) { $process.Kill() } }
        finally { $process.Dispose() }
    }
}

# Не более 2 млн символов UTF-16 (около 4 МиБ) в сохраняемом буфере.
# Оставляем конец вывода, где находятся последние измерения и итог.
function Add-ResultLine([Text.StringBuilder]$buffer, [string]$line, [int]$limit = 2097152, [switch]$NoNewline) {
    if ($limit -lt [Environment]::NewLine.Length) { throw (Get-Text 'Text098') }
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
    Write-Host (Get-Text 'Text099')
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
            if ($Interrupted) { $notice += (Get-Text 'Text101') }
            if ($Truncated) { $notice += (Get-Text 'Text102') }
            [IO.File]::WriteAllText($path, $notice + $buffer.ToString())
            Write-Host (Get-Text 'Text103' @(($path)))
            break
        } catch {
            Write-Host (Get-Text 'Text104' @(($_)))
            Write-Host (Get-Text 'Text105')
        }
    }
    Wait-ForKey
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
function Invoke-Test([string[]]$options, $keyboard = $Host.UI.RawUI) {
    if ($supportsFlush -and $options -cnotcontains '--forceflush') {
        $options += '--forceflush'
    }
    # Keyboard can be supplied by an automated console test.
    try {
        $null = $keyboard.KeyAvailable
    } catch {
        throw (Get-Text 'Text106' @(($_)))
    }
    $role = if ($options[0] -eq '-s') { 'server' } else { 'client' }
    $explicitLog = [bool]($options -cmatch '^--logfile(?:=|$)')
    $hasMeasurement = $false
    $bufferTruncated = $false
    $buffer = New-Object System.Text.StringBuilder
    Write-Host (Get-Text 'Text107')
    if ($explicitLog) { Write-Host (Get-Text 'Text108') }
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
        catch { throw (Get-Text 'Text109' @(($exe),($($_.Exception.Message)))) }
        if (!$started) { throw (Get-Text 'Text110') }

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
                    Write-Host (Get-Text 'Text112')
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
        if (!$process.WaitForExit(3000)) { throw (Get-Text 'Text113') }
        if (!$cancelled) { Write-Host (Get-Text 'Text114' @(($($process.ExitCode)))) }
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
        Write-Host (Get-Text 'Text115')
        if ($explicitLog) { Write-Host (Get-Text 'Text116') }
    }
    if ($bufferTruncated) { Write-Host (Get-Text 'Text117') }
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
    } catch { Write-Warning (Get-Text 'Text118' @(($_))) }
}

function Read-ClientSettings {
    if (!(Test-Path -LiteralPath $settings -PathType Leaf)) { return }
    try {
        $saved = Get-Content -LiteralPath $settings -Raw -Encoding UTF8 | ConvertFrom-Json
        if ($saved -is [array] -or $saved.server -isnot [string] -or
            [string]::IsNullOrWhiteSpace($saved.port) -or
            ($null -ne $saved.options -and $saved.options -isnot [string])) {
            throw (Get-Text 'Text119')
        }
        Test-Address $saved.server
        $saved.port = Get-Port $saved.port
        $null = Get-NetworkOptions @(Get-Options $saved.options)
        return $saved
    } catch {
        Write-Warning (Get-Text 'Text120' @(($_)))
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
        Write-Warning (Get-Text 'Text121' @(($_)))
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
        $dialog.Title = (Get-Text 'Text122')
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
        } catch { Write-Warning (Get-Text 'Text123' @(($_))) }
    }
    $cmd = Get-Command iperf3.exe -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($cmd) { return $cmd.Source }

    Show-Header "IPERF3 TOOLS v$env:IPERF_TOOL_VERSION"
    Write-Host (Get-Text 'Text124')
    Write-Host (Get-Text 'Text125')
    Write-Host (Get-Text 'Text126')
    Write-Host ''
    while ($true) {
        $path = Read-OptionLine (Get-Text 'Text127')
        if ($null -eq $path) { return }
        if ([string]::IsNullOrWhiteSpace($path)) {
            try { $path = Select-IperfFile }
            catch {
                Write-Host (Get-Text 'Text128')
                continue
            }
            if (!$path) { continue }
        } else {
            $path = [Environment]::ExpandEnvironmentVariables($path)
        }
        $chosen = Resolve-IperfPath $path
        if (!$chosen) {
            Write-Host (Get-Text 'Text129')
            continue
        }
        try {
            [void][IO.Directory]::CreateDirectory($root)
            [IO.File]::WriteAllText($pathFile, $chosen)
        } catch {
            Write-Warning (Get-Text 'Text130' @(($_)))
            Wait-ForKey
        }
        return $chosen
    }
}

$script:InheritedLanguage = $env:IPERF_TOOL_LANG
$script:InheritedTheme = $env:IPERF_TOOL_THEME
if (!(Initialize-Interface)) { exit 0 }
$exe = Find-Iperf
if (!$exe) { exit 0 }
$env:IPERF_TOOL_EXE = $exe
$logs = Join-Path ([IO.Path]::GetDirectoryName($exe)) 'log'
try {
    $helpText = @(Get-IperfInfo $exe '--help')
    $version = (Get-IperfInfo $exe '--version' | Select-Object -First 1)
} catch {
    Write-Host (Get-Text 'Text131' @(($($_.Exception.Message))))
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
        Write-Host (Get-Text 'Text132' @(($_)))
        Write-Host (Get-Text 'Text133')
        if ($null -eq (Read-OptionLine (Get-Text 'Text134'))) { exit 0 }
        $port = Get-Port $env:IPERF_PORT
    }
    $Host.UI.RawUI.WindowTitle = "iperf3 server :$port"
    Show-Header 'IPERF3 SERVER'
    Write-Host (Get-Text 'Text135' @(($env:COMPUTERNAME)))
    Write-Host (Get-Text 'Text136' @(($port)))
    if ($env:IPERF_TOOL_ARGS) { Write-Host (Get-Text 'Text137' @(($env:IPERF_TOOL_ARGS))) }
    Write-Host ''
    Show-ConnectionExamples $port $network
    try {
        $result = Invoke-Test (@('-s','-p',"$port") + $serverOptions)
    } catch {
        Write-Host (Get-Text 'Text138' @(($_)))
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
    Write-Host (Get-Text 'Text139')
    Write-Host (Get-Text 'Text140')
    if ($last) {
        Write-Host (Get-Text 'Text141' @(($(Format-Endpoint $last.server $last.port))))
        Write-Host (Get-Text 'Text142')
    } else {
        Write-Host (Get-Text 'Text143')
        Write-Host (Get-Text 'Text144')
    }
    Write-Host (Get-Text 'OptionsMenu')
    Write-Host ''
    Write-Host (Get-Text 'Text145')
    Write-Host ''
    $choice = Read-OptionLine (Get-Text 'Text146') -MainMenu
    if ($null -eq $choice) { break }
    if ($choice -notmatch '^[1-5]$' -or ($choice -in '3','4' -and !$last)) {
        Write-Host (Get-Text 'Text147')
        Wait-ForKey
        continue
    }
    try {
        if ($choice -eq '5') { Show-UiOptions; continue }
        if ($choice -eq '2') {
            $port = 5201
            while ($true) {
                $value = Read-OptionLine (Get-Text 'Text148' @(($port)))
                if ($null -eq $value) { break }
                try { if ($value) { $port = Get-Port $value } } catch { Write-Host (Get-Text 'Text149' @(($_))); continue }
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
        Write-Host (Get-Text 'Text150' @(($(Format-Endpoint $last.server $last.port))))
        if ($last.options) { Write-Host (Get-Text 'Text151' @(($($last.options)))) }
        Write-Host ''
        $null = Invoke-Test (@('-c',$last.server,'-p',"$($last.port)") + @(Get-Options $last.options))
    } catch { Write-Host (Get-Text 'Text152' @(($_))); Wait-ForKey }
}
exit 0
