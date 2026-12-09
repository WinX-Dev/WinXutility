function Set-WinXDNS {
    <#

    .SYNOPSIS
        Sets the DNS of active network interfaces. Looks up provider settings from dns.json.

    .PARAMETER DNSProvider
        The DNS provider to set the DNS server to (Default, DHCP, Fastest, or a key in dns.json)

    .EXAMPLE
        Set-WinXDNS -DNSProvider "Google"

    #>
    param(
        $DNSProvider,
        [switch]$WhatIf
    )

    if ($DNSProvider -eq "Default") {
        Write-WinXLog -Component "DNS" -Message "DNS provider is Default; no DNS changes applied."
        return $true
    }

    if ($WhatIf -or ($sync -and $sync.DryRun)) {
        Write-Host "[DRY-RUN] Would configure DNS provider '$DNSProvider' on active network adapters" -ForegroundColor Yellow
        Write-WinXLog -Component "DNS" -Message "[DRY-RUN] Would configure DNS provider $DNSProvider on active network adapters"
        return $true
    }

    if ($DNSProvider -eq "Fastest") {
        Write-WinXLog -Component "DNS" -Message "Auto-detecting fastest DNS provider via latency benchmark..."
        $benchmark = Get-WinXDNSBenchmark
        $validFastest = $benchmark | Where-Object { $_.LatencyMs -lt 9999 } | Select-Object -First 1
        if ($validFastest) {
            $DNSProvider = $validFastest.Provider
            Write-Host "Auto-selected fastest DNS provider: $DNSProvider ($($validFastest.LatencyMs) ms)"
            Write-WinXLog -Component "DNS" -Message "Auto-selected fastest DNS provider: $DNSProvider ($($validFastest.LatencyMs) ms)"
        } else {
            Write-Warning "Could not measure DNS latency to any provider; keeping current network adapter DNS settings."
            Write-WinXLog -Level "WARN" -Component "DNS" -Message "Benchmark timeout or all probes failed; aborting DNS change to preserve existing settings."
            return $false
        }
    }

    try {
        # Exclude loopback interfaces (InterfaceType 24 = SoftwareLoopback) so they never fail adapter loops.
        $Adapters = @(Get-NetAdapter | Where-Object {
            $_.Status -eq "Up" -and $_.InterfaceType -ne 24 -and $_.Name -notmatch 'Loopback'
        })

        if ($Adapters.Count -eq 0) {
            Write-Warning "No active network adapters were found; keeping current DNS settings."
            Write-WinXLog -Level "WARN" -Component "DNS" -Message "No active network adapters found for DNS configuration."
            return $false
        }

        Write-Host "Ensuring DNS is set to $DNSProvider on the following interfaces:"
        Write-Host ($Adapters | Out-String)
        Write-WinXLog -Component "DNS" -Message "Setting DNS provider to $DNSProvider for $($Adapters.Count) active adapter(s)."

        if ($DNSProvider -ne "DHCP") {
            $dns = $sync.configs.dns.$DNSProvider
            if ($null -eq $dns) {
                Write-Warning "DNS provider $DNSProvider was not found in configuration."
                Write-WinXLog -Level "ERROR" -Component "DNS" -Message "DNS provider $DNSProvider was not found in configuration."
                return $false
            }
        }

        $dohSupported = [bool](Get-Command Add-DnsClientDohServerAddress -ErrorAction SilentlyContinue)
        if ($DNSProvider -ne "DHCP" -and $dns.DohOnly -and -not $dohSupported) {
            Write-Warning "DNS provider $DNSProvider requires DNS over HTTPS, which is not supported on this system."
            Write-WinXLog -Level "ERROR" -Component "DNS" -Message "DNS provider $DNSProvider requires DNS over HTTPS, which is not supported on this system."
            return $false
        }

        $dnscacheBase = "HKLM:\System\CurrentControlSet\Services\Dnscache\InterfaceSpecificParameters"
        $succeededCount = 0
        $lastAdapterError = $null

        foreach ($Adapter in $Adapters) {
            $interfaceParams = "$dnscacheBase\$($Adapter.InterfaceGuid)"

            try {
                if ($DNSProvider -eq "DHCP") {
                    Write-WinXLog -Component "DNS" -Message "Resetting DNS to DHCP on adapter $($Adapter.Name) (ifIndex: $($Adapter.ifIndex))."
                    try {
                        Set-DnsClientServerAddress -InterfaceIndex $Adapter.ifIndex -ResetServerAddresses -ErrorAction Stop
                    } catch {
                        $primaryNetshErr = $_.Exception.Message
                        # Fallback to netsh if CIM/NetTCPIP rejects reset (e.g. when IPv6 binding is disabled)
                        $ipResetOut = netsh interface ip set dnsservers name="$($Adapter.Name)" source=dhcp 2>&1
                        $ipExit = $LASTEXITCODE
                        $null = netsh interface ipv6 set dnsservers name="$($Adapter.Name)" source=dhcp 2>&1
                        if ($ipExit -ne 0) {
                            throw "ResetServerAddresses failed ($primaryNetshErr) and netsh exited with $ipExit`: $(($ipResetOut | Out-String).Trim())"
                        }
                    }

                    $dohInterfaceSettings = "$interfaceParams\DohInterfaceSettings"
                    if (Test-Path -LiteralPath $dohInterfaceSettings) {
                        if ($dohSupported) {
                            $dohServerAddresses = @(
                                Get-ChildItem -LiteralPath "$dohInterfaceSettings\Doh" -ErrorAction SilentlyContinue
                                Get-ChildItem -LiteralPath "$dohInterfaceSettings\Doh6" -ErrorAction SilentlyContinue
                            ) | Select-Object -ExpandProperty PSChildName -Unique

                            foreach ($ip in $dohServerAddresses) {
                                if (Get-DnsClientDohServerAddress -ServerAddress $ip -ErrorAction SilentlyContinue) {
                                    Write-WinXLog -Component "DNS" -Message "Removing custom DoH registration for $ip (if removable)."
                                    # Windows 11 protects built-in well-known DoH servers (1.1.1.1, 8.8.8.8, 9.9.9.9)
                                    # from removal; ignore refusal on built-in entries and clear interface DoH below.
                                    try {
                                        Remove-DnsClientDohServerAddress -ServerAddress $ip -Confirm:$false -ErrorAction SilentlyContinue
                                    } catch {
                                        Write-WinXLog -Level "DEBUG" -Component "DNS" -Message "Skipped removing protected/built-in DoH entry for $ip."
                                    }
                                }
                            }
                        }

                        Remove-Item -LiteralPath $dohInterfaceSettings -Recurse -Force -ErrorAction SilentlyContinue
                    }

                    $succeededCount++
                } else {
                    $ipv4Addresses = @(@($dns.Primary, $dns.Secondary) | Where-Object { $_ })
                    $ipv6Addresses = @(@($dns.Primary6, $dns.Secondary6) | Where-Object { $_ })
                    $adapterUpdated = $false

                    # Apply adapter DNS addresses BEFORE writing interface DoH registry flags so
                    # Dnscache does not reset interface-specific parameters during static transition.
                    $ipv4Binding = Get-NetAdapterBinding -Name $Adapter.Name -ComponentID ms_tcpip -ErrorAction SilentlyContinue
                    if ($ipv4Addresses.Count -gt 0 -and ($null -eq $ipv4Binding -or $ipv4Binding.Enabled)) {
                        Write-WinXLog -Component "DNS" -Message "Setting IPv4 DNS on adapter $($Adapter.Name) (ifIndex: $($Adapter.ifIndex)) to $($ipv4Addresses -join ', ')."
                        Set-DnsClientServerAddress -InterfaceIndex $Adapter.ifIndex -ServerAddresses $ipv4Addresses -ErrorAction Stop
                        $adapterUpdated = $true
                    } else {
                        Write-WinXLog -Component "DNS" -Message "Skipping IPv4 DNS on adapter $($Adapter.Name); IPv4 binding is disabled or no IPv4 addresses configured."
                    }

                    $ipv6Binding = Get-NetAdapterBinding -Name $Adapter.Name -ComponentID ms_tcpip6 -ErrorAction SilentlyContinue
                    if ($ipv6Addresses.Count -gt 0 -and ($null -eq $ipv6Binding -or $ipv6Binding.Enabled)) {
                        try {
                            Write-WinXLog -Component "DNS" -Message "Setting IPv6 DNS on adapter $($Adapter.Name) (ifIndex: $($Adapter.ifIndex)) to $($ipv6Addresses -join ', ')."
                            Set-DnsClientServerAddress -InterfaceIndex $Adapter.ifIndex -ServerAddresses $ipv6Addresses -ErrorAction Stop
                            $adapterUpdated = $true
                        } catch {
                            Write-WinXLog -Level "WARN" -Component "DNS" -Message "Skipped IPv6 DNS on adapter $($Adapter.Name): $($_.Exception.Message)"
                        }
                    } else {
                        Write-WinXLog -Component "DNS" -Message "Skipping IPv6 DNS on adapter $($Adapter.Name); IPv6 binding is disabled or no IPv6 addresses configured."
                    }

                    if ($adapterUpdated -and $dohSupported -and $dns.DohTemplate) {
                        $allowFallback = -not [bool]$dns.DohOnly
                        $ips = @($dns.Primary, $dns.Secondary, $dns.Primary6, $dns.Secondary6) | Where-Object { $_ }
                        foreach ($ip in $ips) {
                            try {
                                $dohTemplate = if ($dns.SecondaryDohTemplate -and @($dns.Secondary, $dns.Secondary6) -contains $ip) {
                                    $dns.SecondaryDohTemplate
                                } else {
                                    $dns.DohTemplate
                                }

                                $existing = Get-DnsClientDohServerAddress -ServerAddress $ip -ErrorAction SilentlyContinue
                                if ($existing) {
                                    try {
                                        Set-DnsClientDohServerAddress -ServerAddress $ip -DohTemplate $dohTemplate -AllowFallbackToUdp $allowFallback -AutoUpgrade $true -ErrorAction Stop
                                    } catch {
                                        # Built-in Windows 11 DoH templates may reject modification; keep existing mapping.
                                        Write-WinXLog -Level "DEBUG" -Component "DNS" -Message "Using existing DoH mapping for ${ip}: $($_.Exception.Message)"
                                    }
                                } else {
                                    Write-WinXLog -Component "DNS" -Message "Registering DoH template for $ip."
                                    Add-DnsClientDohServerAddress -ServerAddress $ip -DohTemplate $dohTemplate -AllowFallbackToUdp $allowFallback -AutoUpgrade $true -ErrorAction Stop
                                }

                                if (Get-DnsClientDohServerAddress -ServerAddress $ip -ErrorAction SilentlyContinue) {
                                    $leaf = if ($ip.Contains(':')) { 'Doh6' } else { 'Doh' }
                                    $regPath = "$interfaceParams\DohInterfaceSettings\$leaf\$ip"
                                    if (-not (Test-Path -LiteralPath $regPath)) {
                                        New-Item -Path $regPath -Force -ErrorAction Stop | Out-Null
                                    }
                                    New-ItemProperty -Path $regPath -Name "DohFlags" -Value 1 -PropertyType QWord -Force -ErrorAction Stop | Out-Null
                                }
                            } catch {
                                if ($dns.DohOnly) {
                                    throw
                                }
                                Write-WinXLog -Level "WARN" -Component "DNS" -Message "DoH setup for $ip on $($Adapter.Name) failed; continuing with plain DNS: $($_.Exception.Message)"
                            }
                        }
                    }

                    if ($adapterUpdated) {
                        $succeededCount++
                    }
                }
            } catch {
                $lastAdapterError = $_
                Write-WinXLog -Level "WARN" -Component "DNS" -Message "Skipped adapter $($Adapter.Name) (ifIndex: $($Adapter.ifIndex)) during DNS update: $($_.Exception.Message)"
            }
        }

        if ($succeededCount -eq 0) {
            $errMsg = if ($lastAdapterError) { $lastAdapterError.Exception.Message } else { "No network adapter accepted DNS settings." }
            Write-Warning "DNS provider $DNSProvider could not be applied to any active adapter: $errMsg"
            Write-WinXLog -Level "ERROR" -Component "DNS" -Message "DNS provider $DNSProvider failed on all active adapters: $errMsg"
            return $false
        }

        if (Get-Command Clear-DnsClientCache -ErrorAction SilentlyContinue) {
            Clear-DnsClientCache -ErrorAction SilentlyContinue
        }

        Write-WinXLog -Component "DNS" -Message "DNS provider change completed ($DNSProvider) on $succeededCount/$($Adapters.Count) active adapter(s)."
        return $true
    } catch {
        Write-Warning "DNS provider $DNSProvider was not completed because an error occurred."
        Write-Warning $psitem.Exception.Message
        Write-WinXLog -Level "ERROR" -Component "DNS" -Message "DNS provider $DNSProvider was not completed: $($psitem.Exception.Message)"
        return $false
    }
}
