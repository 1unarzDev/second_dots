# Bindings
set -g fish_key_bindings fish_vi_key_bindings

# Developer tools use Fish autoload functions; initialization stays lazy.

# Optional local credentials are deliberately unmanaged.  Load the Access
# file first so the shared provider secret wins if an older machine stored a
# duplicate token there.
if test -f ~/.config/claude/access.fish
    source ~/.config/claude/access.fish
end
if test -f ~/.config/caelestia/.env.secrets
    source ~/.config/caelestia/.env.secrets
end
# Where Claude Code fetches the gateway key from its own file, no shell needs it.
if test -f ~/.config/claude/gateway.json
    set -eg ANTHROPIC_AUTH_TOKEN
    set -eg ANTHROPIC_CUSTOM_HEADERS
end

# Restart Codex's persistent app server once when the provider secret changes.
# Compare metadata only; the secret value stays inside the shell environment.
function codex
    set -l secrets_file "$HOME/.config/caelestia/.env.secrets"
    set -l marker "$HOME/.codex/.codex-lb-secret-mtime"

    # Let explicit app-server management commands run without another restart.
    if test "$argv[1]" != app-server; and test -f "$secrets_file"
        set -l current_mtime (stat -c "%Y:%s:%i" -- "$secrets_file" 2>/dev/null)
        set -l previous_mtime
        if test -f "$marker"
            read previous_mtime < "$marker"
        end

        if test -n "$current_mtime"; and test "$current_mtime" != "$previous_mtime"
            if source "$secrets_file"
                if command codex app-server daemon restart
                    mkdir -p "$HOME/.codex"
                    printf "%s\n" "$current_mtime" > "$marker"
                    chmod 600 "$marker"
                end
            end
        end
    end

    command codex $argv
end

# Refresh settings on every interactive invocation.  This handles rotated
# gateway keys and long-lived tmux servers without patching Claude Code.
function claude
    if test -x ~/.local/bin/claude-auth-sync
        ~/.local/bin/claude-auth-sync >/dev/null; or return 1
    end
    command claude $argv
end
