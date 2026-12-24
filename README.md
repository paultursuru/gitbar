# GitBar
GitBar is an [xbar plugin](https://github.com/matryer/xbar-plugins) that will keep you updated on the branches and open pull requests on one or many repository. It refreshes every minute by default, and fetches every repository in parallel so adding more repos barely costs you any extra time (see [Performance](#performance)).

<img width="879" alt="image" src="https://github.com/user-attachments/assets/5e54abc0-25e2-478c-89a0-103104ae512a">

## Information displayed
### Header
- Name and status icon for the first repo of the list with :
  - PR ready to merge counter (✅)
  - PR with changes requested counter (❌)
  - PR with review requested counter (👀)

### Per-repository display
- Repository name (link with a status icon for the default branch)
- Status checks (each check’s description, direct link, and relative time)
  - On my setup, I get the CI and Deployment status checks (TODO : Should become configurable)
- Pull requests grouped (the 30 most recently updated open PRs of the repository, most recent first):
  - Review requested (👀)
  - Already reviewed (👍) (or no reviews needed)
  - Your open PRs (🤓)
- Branches without an open PR (the branches you pushed most recently, up to 30, most recent first):
  - Number of branches (🌳)
  - List of branches (🔗) with a link to "compare and open PR" page
  - Not displayed if there are no branches without an open PR
  - The list is cached for 5 minutes (see [Performance](#performance)), so a branch you just pushed can take a few minutes to show up
- Open in terminal (💻) 
  - Link to the local path of the repository (if configured)
- For each PR:
  - Title (link)
  - Branch name (link)
  - Latest review state per reviewer
  - Combined status check state (CI status, Deployment status if any)
  - Mergeability (No conflict, Conflicts, etc)
  - Time since last update (for items awaiting your review)
### Footer: 
  - “Last updated” timestamp
  - “Offline mode” message if connection is lost


# Installation
GitBar is an xbar plugin installed with [Homebrew](https://brew.sh). It needs [xbar](https://github.com/matryer/xbar-plugins) and the [GitHub CLI](https://github.com/cli/cli) (`gh`), which GitBar uses to fetch your repositories.

```
brew install --cask xbar
brew install paultursuru/gitbar/gitbar     # also installs gh and ruby
gh auth login           # if you are not logged in to GitHub yet
```

Use the full name `paultursuru/gitbar/gitbar`: Homebrew ignores formulae from third-party taps until you trust them, and installing by full name trusts this one.

Then let GitBar set itself up and tell it which repositories to follow:
```
gitbar install
gitbar repo add owner/name
gitbar repo add owner/another-name --path ~/code/another-name
gitbar doctor           # checks that everything is in place
```

`gitbar install` creates your config in `~/.config/gitbar/` and adds the plugin to xbar. `gitbar repo add` checks the repository with `gh`, detects its default branch and, when you run it from a checkout of that repository, its local path (used for the "Open in terminal" link).

## Updating
```
brew update && brew upgrade gitbar
```
That's it: the plugin xbar runs only calls the installed `gitbar`, so there is nothing to copy. Your config is never touched.

## Commands
| Command | What it does |
|---|---|
| `gitbar install [--plugins-dir DIR] [--refresh 1m]` | Creates the config and adds the plugin to xbar (safe to run again) |
| `gitbar uninstall [--purge]` | Removes the plugin from xbar; `--purge` also deletes your settings and caches |
| `gitbar doctor` | Checks `gh`, your login, xbar, the plugin and your settings, and tells you how to fix what is wrong |
| `gitbar repo list` | Lists the followed repositories (the first one is shown in the menu bar) |
| `gitbar repo add owner/name [--branch B] [--path P]` | Follows a repository |
| `gitbar repo set owner/name [--branch B] [--path P]` | Changes the branch or local path of a repository |
| `gitbar repo remove owner/name` | Stops following a repository |
| `gitbar config show [--json]` | Shows your settings |
| `gitbar config path` | Prints the config folder (`cd $(gitbar config path)`) |
| `gitbar config edit` | Opens `settings.json` in `$EDITOR` |
| `gitbar config validate` | Checks `settings.json` |
| `gitbar config set refresh 30s` | Changes the refresh rate (and renames the plugin accordingly) |
| `gitbar version` | Prints the version |

The settings live in `~/.config/gitbar/settings.json` (set `GITBAR_HOME` to use another folder):
```json
{
  "refresh": "1m",
  "repositories": [
    { "name": "paultursuru/gitbar", "default_branch": "main", "local_path": "~/code/gitbar" }
  ]
}
```
You can edit it by hand or with the commands above. The refresh rate accepts a number followed by `s`, `m`, `h` or `d` (`10s`, `1m`, `2h`).

## Coming from the old install (`copy_to_plugins.sh`)
GitBar used to be installed by cloning the repository and running `copy_to_plugins.sh`. That script is gone. Switch to Homebrew:
```
brew install paultursuru/gitbar/gitbar
gitbar install     # imports your old settings and removes the old plugin
gitbar doctor
```
`gitbar install` finds the old plugin in the xbar plugins folder, imports its `settings.json` if you have no new config yet, and offers to remove it (otherwise GitBar would show up twice in your menu bar).

## What about Linux ?
Here is a version made by [vrehm](https://github.com/vrehm) using Argos : [https://github.com/vrehm/argos-gitbar](https://github.com/vrehm/argos-gitbar)

## Offline mode
Whenever the GitBar runs, it will check if you are connected to the internet. If you are, it will fetch all the data needed and persist it in `~/.config/gitbar/view.json`.
If you are not, it will display a message in the header and the footer and use the last persisted data in that file.
```
Last updated: 2025-10-19 12:00:00
Offline mode
```

## Performance
Great news if you track several repositories: GitBar fetches all of them **in parallel**. Every repository's data is gathered concurrently rather than one after another, so the total refresh time is roughly that of the single slowest repo instead of the sum of all of them.

Inside each repository, the pull requests, the status checks of the default branch and your branches are also fetched concurrently.

Your branches without a PR rarely change but cost extra API calls, so they are cached for 5 minutes in `~/.config/gitbar/branches_cache.json` (pull requests and statuses are always fresh). Delete this file to force a refresh of the branches.

In practice, a setup with 5 repositories (one of them very busy) went from **~45s down to ~7s** per refresh with parallel fetching. With the per-repository parallelism and the branches cache, a setup with 6 repositories went from **~12s down to ~2-3s**. Adding a repo to your `settings.json` now adds very little to the overall refresh time.

## Troubleshooting
Start with `gitbar doctor`: it checks everything below and tells you how to fix it. By hand:
- Make sure you are connected to the internet
- Make sure you are logged in to your GitHub account with `gh auth login`
- Make sure you have the `gh` CLI installed and configured
- If your branches look out of date, delete `~/.config/gitbar/branches_cache.json` (it is cached for 5 minutes)

If you are still having issues, please open an issue on the [GitHub repository](https://github.com/paultursuru/gitbar/issues).

## Contributing
If you want to contribute to the project, please feel free to fork the repository and open a pull request.

### Development
```
bundle install
bundle exec rspec                                  # the specs never touch your real config
GITBAR_HOME=./tmp/gitbar ruby bin/gitbar doctor    # try the CLI with a throwaway config
GITBAR_HOME=./tmp/gitbar ruby bin/gitbar run       # print the menu xbar would show
```
The code is in `lib/gitbar` (the CLI is in `lib/gitbar/commands`), the executable in `bin/gitbar`. Ruby 3.1 or newer is supported.

## License
[MIT](LICENSE)

## Credits
- [GitHub CLI](https://github.com/cli/cli)
- [xbar](https://github.com/matryer/xbar-plugins)
- Thanks to [Alexis Bernard](https://github.com/alexisbernard) from [BaseSecrete](https://github.com/BaseSecrete) for suggesting the parallel fetching approach
