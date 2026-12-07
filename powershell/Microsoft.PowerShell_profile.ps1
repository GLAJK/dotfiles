# PowerShell profile

# System summary when an interactive console starts.
if ($Host.Name -in 'ConsoleHost', 'Visual Studio Code Host' -and
    (Get-Command fastfetch -ErrorAction SilentlyContinue)) {
    fastfetch
}

# Use eza for directory listings when it is installed.
if (Get-Command eza -ErrorAction SilentlyContinue) {
    # Built-in aliases take precedence over functions, so remove them first.
    Remove-Item -Path Alias:ls  -ErrorAction SilentlyContinue
    Remove-Item -Path Alias:dir -ErrorAction SilentlyContinue

    function ls   { eza --icons @args }
    function ll   { eza -lah --icons @args }
    function dir  { eza --icons @args }
    function tree { eza --tree --icons @args }
}

# Prompt
function prompt {
    $path = Get-Location
    "╭─[$path]`n╰─❯ "
}
