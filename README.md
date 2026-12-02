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
Git Clone this repo, cd in the folder and run the following commands to install the plugin:

As said above, it is an xbar plugin, so you'll need it installed to use GitBar :
```
brew install --cask xbar
```

GitBar uses `gh` to fetch the latest release of the repo. You will need to install [GitHub CLI](https://github.com/cli/cli) to use GitBar and also login to your github account.
```
brew install gh
gh auth login
```

Inside gitbar_app/config, you'll find a [settings.json.example](https://github.com/paultursuru/gitbar/blob/main/gitbar_app/config/settings.json.example), update the username and repositories list before next step and rename it to `settings.json`.


Finally, there is [a script](https://github.com/paultursuru/gitbar/blob/main/copy_to_plugins.sh) to install the app in xbar plugins. Make this script executable and run it to copy the GitBar plugin inside the xbar plugins folder.
You don't _have_ to use this script, it is just here to make it easier to copy the plugin files to the correct location.
```
chmod +x copy_to_plugins.sh
./copy_to_plugins.sh
```

You can change the refresh rate by changing the "1m" in the name of this file to any other time value 10s, 2h, etc (if you want to do it manually, just rename the file to the new time value and re-run `./copy_to_plugins.sh`).
```
gitbar.10s.rb
gitbar.2h.rb
```
Whenever you need to make changes to the config file, update the `settings.json` file and re-run `./copy_to_plugins.sh`

To update GitBar, `git pull` the `main` branch and re-run `./copy_to_plugins.sh` from the root of the repository. Your `settings.json` is never overwritten.

## What about Linux ?
Here is a version made by [vrehm](https://github.com/vrehm) using Argos : [https://github.com/vrehm/argos-gitbar](https://github.com/vrehm/argos-gitbar)

## Offline mode
Whenever the GitBar runs, it will check if you are connected to the internet. If you are, it will fetch all the data needed and persist it in the `view.json` file.
If you are not, it will display a message in the header and the footer and use the last persisted data in the `view.json` file.
```
Last updated: 2025-10-19 12:00:00
Offline mode
```

## Performance
Great news if you track several repositories: GitBar fetches all of them **in parallel**. Every repository's data is gathered concurrently rather than one after another, so the total refresh time is roughly that of the single slowest repo instead of the sum of all of them.

Inside each repository, the pull requests, the status checks of the default branch and your branches are also fetched concurrently.

Your branches without a PR rarely change but cost extra API calls, so they are cached for 5 minutes in `gitbar_app/config/branches_cache.json` (pull requests and statuses are always fresh). Delete this file to force a refresh of the branches.

In practice, a setup with 5 repositories (one of them very busy) went from **~45s down to ~7s** per refresh with parallel fetching. With the per-repository parallelism and the branches cache, a setup with 6 repositories went from **~12s down to ~2-3s**. Adding a repo to your `settings.json` now adds very little to the overall refresh time.

## Troubleshooting
If you are having issues with the plugin, please check the following:
- Make sure you are connected to the internet
- Make sure you are logged in to your GitHub account with `gh auth login`
- Make sure you have the `gh` CLI installed and configured
- If your branches look out of date, delete `gitbar_app/config/branches_cache.json` (it is cached for 5 minutes)

If you are still having issues, please open an issue on the [GitHub repository](https://github.com/paultursuru/gitbar/issues).

## Contributing
If you want to contribute to the project, please feel free to fork the repository and open a pull request.

## Credits
- [GitHub CLI](https://github.com/cli/cli)
- [xbar](https://github.com/matryer/xbar-plugins)
- Thanks to [Alexis Bernard](https://github.com/alexisbernard) from [BaseSecrete](https://github.com/BaseSecrete) for suggesting the parallel fetching approach
