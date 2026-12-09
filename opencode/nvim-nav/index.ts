/**
 * Server-side half of the nvim-nav plugin.
 *
 * Registers the `nvim-nav` RPC and forwards each `open` call to an `open`
 * event. The emit automatically carries the location the RPC call was scoped
 * to, which lets the TUI plugin react only in the matching workspace.
 */
import { Plugin } from "@opencode/plugin"
import { NvimNav } from "./rpc"

export default Plugin.define({
  id: "nvim-nav.server",
  async setup(ctx) {
    const registration = await ctx.rpc.register(NvimNav, {
      open: async (input) => {
        const { sessionID } = input as { sessionID: string }
        await registration.events.emit("open", { sessionID })
        return {}
      },
    })
  },
})
