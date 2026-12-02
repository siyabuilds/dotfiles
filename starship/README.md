# Starship themes

## Switch themes

Run `./starship/switch-theme.sh` from the repository root, or run the script by its path from another directory. It provides an interactive menu for the themes in this directory and works with Bash and Zsh (including `bash` or `zsh` explicitly).

New themes are discovered automatically from `*.toml` entries directly in this directory; the menu uses each filename, without its `.toml` extension, as the displayed name.

Before replacing an existing configuration, the switcher saves a timestamped copy beside it (`starship.toml.bak.YYYYMMDDHHMMSS`). It creates the destination directory when needed and follows configuration symlinks so their targets are updated without replacing the links.

By default, the shared Starship configuration is `~/.config/starship.toml`. Set `STARSHIP_CONFIG` to use a custom path, for example:

```sh
STARSHIP_CONFIG="$HOME/.config/starship-work.toml" ./starship/switch-theme.sh
```
