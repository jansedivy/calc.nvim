if vim.g.loaded_calc == 1 then
    return
end
vim.g.loaded_calc = 1

vim.filetype.add({
    extension = {
        calc = "calc",
    },
})

require("calc").setup()
