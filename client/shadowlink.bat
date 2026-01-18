@echo off
chcp 65001 >nul
echo [0m
echo [31m                                                  				[0m
echo [31m    ▄▄▄▄▄    ▄  █ ██   ██▄   ████▄   ▄ ▄   █    ▄█    ▄   █  █▀ [0m
echo [31m   █     ▀▄ █   █ █ █  █  █  █   █  █   █  █    ██     █  █▄█   [0m
echo [31m ▄  ▀▀▀▀▄   ██▀▀█ █▄▄█ █   █ █   █ █ ▄   █ █    ██ ██   █ █▀▄   [0m
echo [31m  ▀▄▄▄▄▀    █   █ █  █ █  █  ▀████ █  █  █ ███▄ ▐█ █ █  █ █  █  [0m
echo [31m               █     █ ███▀         █ █ █      ▀ ▐ █  █ █   █   [0m
echo [31m              ▀     █                ▀ ▀           █   ██  ▀    [0m
echo [31m                   ▀           [96mV2                                   
echo [0m
setlocal enabledelayedexpansion
set "SCRIPT_DIR=%~dp0"
pushd "%SCRIPT_DIR%" || (
    echo [31mError: Unable to access script directory.[0m
    exit /b
)
set "XRAY_BIN=%SCRIPT_DIR%xray.exe"
set "WGCF_BIN=%SCRIPT_DIR%wgcf.exe"
if not exist "%XRAY_BIN%" (
    echo [31mError: xray.exe not found in "%SCRIPT_DIR%".[0m
    popd
    exit /b
)
echo;
echo Fetching system network information
:: Function to get system network adapters and their IPs
call :get_system_adapters

:: Check if "env" file exists and compare entries
if exist env (
    call :check_env_file
)

:: Ask user to select adapters if entries do not match
:select_adapters
set count=0

:: Run PowerShell command to get sorted network adapters by name
for /f "tokens=*" %%A in ('powershell -Command "Get-NetAdapter | Sort-Object Name | Select-Object -ExpandProperty Name"') do (
    set /a count+=1
    set "nic[!count!]=%%A"
)

if %count%==0 (
    echo No network adapters found.
    exit /b
)

:: Ask user to select "Starlink" adapter
echo.
echo Select the network adapter for "[33mStarlink[0m":
echo;
for /l %%i in (1,1,%count%) do (
    echo %%i. !nic[%%i]!
)
echo;
set /p choice="Choose an option: "

:validate_starlink
if not defined nic[%choice%] (
    echo Invalid selection. Please enter a valid number from the list above.
    set /p choice="Choose an option: "
    goto validate_starlink
)
set "starlink_adapter=!nic[%choice%]!"
echo Starlink adapter selected: [96m!starlink_adapter![0m

:: Retrieve IPv4 address for Starlink adapter
for /f "tokens=*" %%B in ('powershell -Command "Get-NetIPAddress -InterfaceAlias '!starlink_adapter!' -AddressFamily IPv4 | Select-Object -ExpandProperty IPAddress"') do (
    set "starlink_ipv4=%%B"
)

if not defined starlink_ipv4 (
    echo Error: No IPv4 address found for [96m!starlink_adapter![0m..
    exit /b
)

echo Starlink IPv4 address: [96m!starlink_ipv4![0m

:: Ask user to select "Iran Internet" adapter
echo.
echo Select the network adapter for "[33mIran Internet[0m":
echo;
set /p choice="Choose an option: "

:validate_iran
if not defined nic[%choice%] (
    echo Invalid selection. Please enter a valid number from the list above.
    set /p choice="Choose an option: "
    goto validate_iran
)
set "iran_adapter=!nic[%choice%]!"
echo Iran Internet adapter selected: [96m!iran_adapter![0m

:: Retrieve IPv4 address for Iran Internet adapter
for /f "tokens=*" %%C in ('powershell -Command "Get-NetIPAddress -InterfaceAlias '!iran_adapter!' -AddressFamily IPv4 | Select-Object -ExpandProperty IPAddress"') do (
    set "iran_ipv4=%%C"
)

if not defined iran_ipv4 (
    echo Error: No IPv4 address found for !iran_adapter!..
    exit /b
)

echo Iran Internet IPv4 address: [96m!iran_ipv4![0m

:: Ask user to enter "Bridge Server" domain or IP address
:enter_bridge_server
echo.
set /p bridge_server="Enter "[33mBridge Server[0m" domain or IP address: "

:: Trim spaces and validate input
for /f "tokens=* delims= " %%X in ("!bridge_server!") do set "bridge_server=%%X"

if "!bridge_server!"=="" (
    echo Error: Bridge Server cannot be empty. Please enter a valid value.
    goto enter_bridge_server
)

:: Ask user to enter UUID
:enter_uuid
echo.
set /p uuid="Please enter the "[33mUUID[0m": "

:: Ask if user wants to hide Starlink IP (Warp)
:ask_hide_starlink
echo(
echo Would you like to hide [33mStarlink’s IP address[0m? (This may reduce your speed)
echo  1. Yes
echo  2. No
set /p hide_choice="Choose an option (1 or 2): "

if "%hide_choice%"=="1" (
    set "use_warp=true"

    if not exist "%WGCF_BIN%" (
        echo [31mError: wgcf.exe not found in "%SCRIPT_DIR%". Disabling Warp.[0m
        set "use_warp=false"
    ) else (
        if not exist "wgcf-account.toml" (
            echo Generating wgcf account
            "%WGCF_BIN%" register --accept-tos >nul 2>&1
            "%WGCF_BIN%" generate >nul 2>&1
        ) else (
            echo wgcf account found. Continuing
        )
    )

) else if "%hide_choice%"=="2" (
    set "use_warp=false"
) else (
    echo Invalid selection. Please enter 1 or 2.
    goto ask_hide_starlink
)

:: If Warp is enabled, ensure wgcf-profile.conf exists (generate if needed) and extract keys
if "%use_warp%"=="true" (
    if not exist "%WGCF_BIN%" (
        echo [31mError: wgcf.exe not found in "%SCRIPT_DIR%". Disabling Warp.[0m
        set "use_warp=false"
    ) else (
        if not exist wgcf-profile.conf (
            echo wgcf-profile.conf not found, generating wgcf-profile.conf
            "%WGCF_BIN%" generate >nul 2>&1
        )
    )

    if "!use_warp!"=="true" (
        if exist wgcf-profile.conf (
            for /f "usebackq tokens=1,* delims==" %%A in (`findstr /B "PrivateKey" wgcf-profile.conf`) do (
                set "warp_secretKey=%%B"
                for /f "tokens=* delims= " %%X in ("!warp_secretKey!") do set "warp_secretKey=%%X"
            )
            for /f "usebackq tokens=1,* delims==" %%A in (`findstr /B "PublicKey" wgcf-profile.conf`) do (
                set "warp_publicKey=%%B"
                for /f "tokens=* delims= " %%X in ("!warp_publicKey!") do set "warp_publicKey=%%X"
            )
        ) else (
            echo [31mError: wgcf-profile.conf not found and could not be generated; disabling Warp.[0m
            set "use_warp=false"
        )
    )
)


:: Validate UUID (simple check for non-empty)
if "!uuid!"=="" (
    echo Please enter a valid UUID.
    goto enter_uuid
)

:: Save selections to "env" file
(
    echo starlink_nic=!starlink_adapter!
    echo starlink_ipv4=!starlink_ipv4!
    echo iran_internet_nic=!iran_adapter!
    echo iran_internet_ipv4=!iran_ipv4!
    echo bridge_server=!bridge_server!
    echo uuid=!uuid!
    if "%use_warp%"=="true" (
        echo warp=yes
        echo warp_private=!warp_secretKey!
        echo warp_public=!warp_publicKey!
    )
) > env

echo;
echo [96mSelections and IP addresses saved to "env" file.[0m
echo;
:: Ensure the env file is fully created before proceeding
timeout /t 2 >nul

:: Read values from the env file into variables, excluding NIC values
for /f "tokens=1* delims==" %%a in ('type env') do (
    set %%a=%%b
)

:: Restore Warp keys from env (needed for tunnel.json template)
if /i "%use_warp%"=="true" (
    set "warp_secretKey=%warp_private%"
    set "warp_publicKey=%warp_public%"
)

if "%use_warp%"=="true" (
    powershell -NoProfile -Command ^
      "$m = @{ 'starlink_ipv4'='%starlink_ipv4%'; 'iran_internet_ipv4'='%iran_internet_ipv4%'; 'bridge_server'='%bridge_server%'; 'uuid'='%uuid%'; 'warp_secretKey'='%warp_secretKey%'; 'warp_publicKey'='%warp_publicKey%' }; " ^
      "$txt = Get-Content -Raw 'sample_config_warp.json'; " ^
      "foreach($k in $m.Keys){ $pat = [regex]::Escape($k); $txt = [regex]::Replace($txt, $pat, $m[$k]) } ; " ^
      "[System.IO.File]::WriteAllText('tunnel.json', $txt, (New-Object System.Text.UTF8Encoding -ArgumentList $false))"

) else (
    powershell -NoProfile -Command ^
      "$m = @{ 'starlink_ipv4'='%starlink_ipv4%'; 'iran_internet_ipv4'='%iran_internet_ipv4%'; 'bridge_server'='%bridge_server%'; 'uuid'='%uuid%' }; " ^
      "$txt = Get-Content -Raw 'sample_config.json'; " ^
      "foreach($k in $m.Keys){ $pat = [regex]::Escape($k); $txt = [regex]::Replace($txt, $pat, $m[$k]) } ; " ^
      "[System.IO.File]::WriteAllText('tunnel.json', $txt, (New-Object System.Text.UTF8Encoding -ArgumentList $false))"

)

:: Check if tunnel.json exists, then run Xray
if exist "tunnel.json" (
	echo Launching [31mShadowlink[0m Tunnel:
	echo;
    "%XRAY_BIN%" run -c "tunnel.json"
) else (
    echo tunnel.json not found.
)

popd
goto :eof

:: Function to get system network adapters and their IPs
:get_system_adapters
set "system_adapters="

for /f "tokens=*" %%A in ('powershell -Command "Get-NetAdapter | Sort-Object Name | Select-Object -ExpandProperty Name"') do (
    set "system_nic=%%A"
    
    for /f "tokens=*" %%B in ('powershell -Command "Get-NetIPAddress -InterfaceAlias '%%A' -AddressFamily IPv4 | Select-Object -ExpandProperty IPAddress"') do (
        set "system_ipv4=%%B"
        set "system_adapters=!system_adapters!!system_nic!-!system_ipv4! "
    )
)
echo [32m DONE! [0m
echo;
goto :eof

:: Function to check if the env entries match the system's adapters and IPs
:check_env_file
setlocal enabledelayedexpansion

:: Read the "env" file
for /f "tokens=1,* delims==" %%i in (env) do (
    if "%%i"=="starlink_nic" set "env_starlink_nic=%%j"
    if "%%i"=="starlink_ipv4" set "env_starlink_ipv4=%%j"
    if "%%i"=="iran_internet_nic" set "env_iran_nic=%%j"
    if "%%i"=="iran_internet_ipv4" set "env_iran_ipv4=%%j"
    if "%%i"=="bridge_server" set "env_bridge_server=%%j"
    if "%%i"=="uuid" set "env_uuid=%%j"
    if "%%i"=="warp" set "env_warp=%%j"
    if "%%i"=="warp_private" set "env_warp_private=%%j"
    if "%%i"=="warp_public" set "env_warp_public=%%j"
)

:: Trim spaces from all variables
for %%X in (
    env_starlink_nic env_starlink_ipv4
    env_iran_nic env_iran_ipv4
    env_bridge_server env_uuid
    env_warp env_warp_private env_warp_public
) do (
    for /f "tokens=* delims= " %%Y in ("!%%X!") do set "%%X=%%Y"
)

:: Handle Warp logic
if /i "!env_warp!"=="yes" (
    if "!env_warp_private!"=="" (
        echo [31mWarp is enabled in env, but warp_private is missing.[0m
        endlocal
        goto select_adapters
    )
    if "!env_warp_public!"=="" (
        echo [31mWarp is enabled in env, but warp_public is missing.[0m
        endlocal
        goto select_adapters
    )
    set "use_warp=true"
    :: Verify WARP keys match wgcf-profile.conf 
    if not exist "!WGCF_BIN!" (
        echo [31mError: wgcf.exe not found in "%SCRIPT_DIR%".[0m
        endlocal
        goto select_adapters
    )
    if not exist wgcf-profile.conf (
        echo wgcf-profile.conf not found, generating...
        "!WGCF_BIN!" generate >nul 2>&1
    )

    if exist wgcf-profile.conf (
        :: Extract current PrivateKey
        for /f "usebackq tokens=1,* delims==" %%A in (`findstr /B "PrivateKey" wgcf-profile.conf`) do (
            set "current_private=%%B"
            for /f "tokens=* delims= " %%X in ("!current_private!") do set "current_private=%%X"
        )
        :: Extract current PublicKey
        for /f "usebackq tokens=1,* delims==" %%A in (`findstr /B "PublicKey" wgcf-profile.conf`) do (
            set "current_public=%%B"
            for /f "tokens=* delims= " %%X in ("!current_public!") do set "current_public=%%X"
        )

        :: Compare with env values
        if not "!env_warp_private!"=="!current_private!" (
            echo [31mWARP private key mismatch between env and wgcf-profile.conf.[0m
            endlocal
            goto select_adapters
        )
        if not "!env_warp_public!"=="!current_public!" (
            echo [31mWARP public key mismatch between env and wgcf-profile.conf.[0m
            endlocal
            goto select_adapters
        )
    ) else (
        echo [31mError: Could not create wgcf-profile.conf.[0m
        endlocal
        goto select_adapters
    )

) else (
    set "use_warp=false"
)

set "starlink_found=false"
set "iran_found=false"

:: Check if Starlink NIC and IP exist in the system
for /f "tokens=*" %%A in ('powershell -NoProfile -Command "$ips = Get-NetIPAddress -InterfaceAlias \"!env_starlink_nic!\" -AddressFamily IPv4 | Select-Object -ExpandProperty IPAddress; if ($ips -contains \"!env_starlink_ipv4!\") { ''true'' } else { ''false'' }"') do (
    set "starlink_found=%%A"
)

:: Check if Iran Internet NIC and IP exist in the system
for /f "tokens=*" %%A in ('powershell -NoProfile -Command "$ips = Get-NetIPAddress -InterfaceAlias \"!env_iran_nic!\" -AddressFamily IPv4 | Select-Object -ExpandProperty IPAddress; if ($ips -contains \"!env_iran_ipv4!\") { ''true'' } else { ''false'' }"') do (
    set "iran_found=%%A"
)

:: Ensure Bridge Server is not empty
if not defined env_bridge_server (
    echo [31mBridge Server entry is missing in the env file. Please enter it again.[0m
    endlocal
    goto select_adapters
)

if "!env_bridge_server!"=="" (
    echo [31mBridge Server entry is empty. Please enter it again.[0m
    endlocal
    goto select_adapters
)

:: Ensure UUID is not empty
if not defined env_uuid (
    echo [31mUUID entry is missing in the env file. Please enter it again.[0m
    endlocal
    goto select_adapters
)

:: If adapters mismatch, ask for re-selection
if not "!starlink_found!"=="true" (
    echo [31mStarlink NIC and IPv4 do not match. Please select again.[0m
    endlocal
    goto select_adapters
)

if not "!iran_found!"=="true" (
    echo [31mIran Internet NIC and IPv4 do not match. Please select again.[0m
    endlocal
    goto select_adapters
)

:: Everything matches, exit script
echo [32m Env file entries match the system's network adapters and IPs. [0m
echo;
:: Read values from the env file into variables, excluding NIC values
for /f "tokens=1* delims==" %%a in ('type env') do (
    set %%a=%%b
)

:: Restore Warp keys from env (needed for tunnel.json template)
if /i "%use_warp%"=="true" (
    set "warp_secretKey=%warp_private%"
    set "warp_publicKey=%warp_public%"
)

:: Use PowerShell to replace values
if "%use_warp%"=="true" (
    powershell -NoProfile -Command ^
      "$m = @{ 'starlink_ipv4'='%starlink_ipv4%'; 'iran_internet_ipv4'='%iran_internet_ipv4%'; 'bridge_server'='%bridge_server%'; 'uuid'='%uuid%'; 'warp_secretKey'='%warp_secretKey%'; 'warp_publicKey'='%warp_publicKey%' }; " ^
      "$txt = Get-Content -Raw 'sample_config_warp.json'; " ^
      "foreach($k in $m.Keys){ $pat = [regex]::Escape($k); $txt = [regex]::Replace($txt, $pat, $m[$k]) } ; " ^
      "[System.IO.File]::WriteAllText('tunnel.json', $txt, (New-Object System.Text.UTF8Encoding -ArgumentList $false))"
) else (
    powershell -NoProfile -Command ^
      "$m = @{ 'starlink_ipv4'='%starlink_ipv4%'; 'iran_internet_ipv4'='%iran_internet_ipv4%'; 'bridge_server'='%bridge_server%'; 'uuid'='%uuid%' }; " ^
      "$txt = Get-Content -Raw 'sample_config.json'; " ^
      "foreach($k in $m.Keys){ $pat = [regex]::Escape($k); $txt = [regex]::Replace($txt, $pat, $m[$k]) } ; " ^
      "[System.IO.File]::WriteAllText('tunnel.json', $txt, (New-Object System.Text.UTF8Encoding -ArgumentList $false))"

)

if exist "tunnel.json" (
	echo Launching [31mShadowlink[0m Tunnel:
	echo;
    "%XRAY_BIN%" run -c "tunnel.json"
) else (
    echo tunnel.json not found.
)
echo Press any key to exit
pause >nul
popd
endlocal
exit
