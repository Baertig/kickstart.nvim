# GitHub PRs in Neovim

Authenticate with `gh auth login` and keep Neovim's working directory inside the
repository. Keybinding descriptions live in `lua/custom/plugins/octo.lua`.

- Browsing is read-only. Before commenting, start/resume a pending review from
  the PR buffer. If already browsing, close that tab and return to the PR first.

- In a review tab, `:w` uploads comments/replies to the **pending review**;
  submitting the review publishes them. Use normal mode in the summary dialog.

- In the main PR conversation buffer, `:w` publishes comments/replies
  **immediately**, outside the pending review.

- GitHub does not allow Approve or Request changes on your own PR.
