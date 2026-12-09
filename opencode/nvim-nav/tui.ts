/**
 * TUI-side half of the nvim-nav plugin.
 *
 * Subscribes to the `nvim-nav` RPC `open` event and navigates the running TUI
 * to the requested session. The event stream is multi-location, so only the
 * TUI whose own location matches the event's location navigates — other
 * workspaces' TUIs ignore it.
 *
 * This file is intentionally self-contained and imports only
 * `@opencode/plugin/tui`. The CLI plugin runtime only resolves
 * `@opencode/plugin/...` specifiers, not a plugin's local `node_modules`, so it
 * cannot follow a shared module that imports `@opencode/plugin/rpc` (that works
 * only in the server process). The RPC definition is therefore inlined here as
 * a minimal literal: the client's RPC runtime only reads `id` and `events` to
 * filter the event stream for `rpc.nvim-nav.open`.
 */
import { Plugin } from "@opencode/plugin/tui"

const NvimNav = {
  id: "nvim-nav",
  methods: {},
  events: { open: {} },
} as const

export default Plugin.define({
  id: "nvim-nav.tui",
  async setup(context) {
    const myDir = context.location?.directory ?? context.data.location.default()?.directory

    const nav = context.client.rpc(NvimNav as never)
    const stop = nav.events.on("open", (event) => {
      const payload = event as { data?: { sessionID?: string }; location?: { directory?: string } }
      if (!myDir || payload.location?.directory !== myDir) return

      const sessionID = payload.data?.sessionID
      if (!sessionID) return

      if (context.ui.tabs.enabled()) context.ui.tabs.focus(sessionID)
      else context.ui.router.navigate({ type: "session", sessionID })
    })

    return () => stop()
  },
})
