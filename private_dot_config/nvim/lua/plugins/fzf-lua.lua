return {
  "ibhagwan/fzf-lua",
  keys = {
    { "<leader>gd", false }, -- taken by gitsigns: split diff vs review base
  },
  opts = {
    winopts = {
      preview = {
        -- sizing it calls nvim_win_text_height over the whole buffer, which forces a
        -- synchronous full treesitter pass: ~25s of frozen UI on VictoriaMetrics' CHANGELOG.md
        scrollbar = false,
      },
    },
  },
}
