# DNS reset cleanup manifest.
#
# Commands run in every level and keep the network configuration intact.
# RiskyCommands (-AllowRisky) reset the IP stack: that drops the connection, removes
# static IP addresses and can break VPN and Hyper-V/WSL adapters until they are set up again.
@{
    Project = 'WindowsCleanupSuite'
    Cleanup = 'DNSReset'
    Description = 'Flushes the DNS cache and restores the Windows default TCP tuning (RSS and autotuning on). A full network stack reset only runs with -AllowRisky.'
    ProtectedPatterns = @('*DSA*', '*Driver*Support*')

    Commands = @(
        @{ Command = 'ipconfig /flushdns';                                 RequiresAdmin = $false },
        @{ Command = 'netsh int tcp set global rss=enabled';               RequiresAdmin = $true },
        @{ Command = 'netsh int tcp set global autotuninglevel=normal';    RequiresAdmin = $true }
    )
    RiskyCommands = @(
        @{ Command = 'netsh winsock reset'; RequiresAdmin = $true },
        @{ Command = 'netsh int ip reset';  RequiresAdmin = $true }
    )
}
