if vim.g.loaded_keyscoter then
	return
end

vim.g.loaded_keyscoter = true

require("keyscoter").setup()
