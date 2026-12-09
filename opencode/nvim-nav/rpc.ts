/**
 * Shared RPC contract for the nvim-nav plugin.
 *
 * `opencode.nvim` (Neovim) calls the `open` method over HTTP; the server plugin
 * (`index.ts`) turns that call into an `open` event, and the TUI plugin
 * (`tui.ts`) reacts to the event by navigating the running TUI to the session.
 *
 * The method/event split is required because the RPC method runs in the server
 * process (which has no TUI handle), while navigation can only happen in the
 * CLI/TUI process. The event is the bridge between the two.
 */
import { Rpc } from "@opencode/plugin/rpc"

const sessionPayload = {
  type: "object",
  properties: { sessionID: { type: "string" } },
  required: ["sessionID"],
  additionalProperties: false,
} as const

// OpenCode (2.0.x) always encodes a method's output, so an omitted `output`
// schema makes the call crash. Declare an explicit empty-object output.
const emptyPayload = {
  type: "object",
  properties: {},
  additionalProperties: false,
} as const

export const NvimNav = Rpc.define({
  id: "nvim-nav",
  methods: {
    open: {
      input: sessionPayload,
      output: emptyPayload,
    },
  },
  events: {
    open: {
      schema: sessionPayload,
    },
  },
})
