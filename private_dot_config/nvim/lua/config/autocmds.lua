-- neomd compose/view buffers: mail, not docs — its "# [neomd: to: …]" header lines trip markdownlint
vim.api.nvim_create_autocmd({ "BufReadPost", "BufNewFile" }, {
  group = vim.api.nvim_create_augroup("neomd_mail", { clear = true }),
  pattern = "*/neomd/neomd-*.md",
  callback = function(ev)
    vim.diagnostic.enable(false, { bufnr = ev.buf })
    -- first use asks to download fr.utf-8.spl into stdpath("data")/site/spell
    vim.opt_local.spelllang = { "en", "fr" }
  end,
})
