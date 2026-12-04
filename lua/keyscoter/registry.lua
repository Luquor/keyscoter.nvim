local M = {}

local sorters = {}

---@param filetypes string|string[]
---@param sorter fun(bufnr: integer, opts: table): table
function M.register(filetypes, sorter)
	assert(type(sorter) == "function", "keyscoter sorter must be a function")

	if type(filetypes) == "string" then
		filetypes = { filetypes }
	end

	assert(type(filetypes) == "table", "keyscoter filetypes must be a string or table")
	for _, filetype in ipairs(filetypes) do
		assert(type(filetype) == "string", "keyscoter filetype must be a string")
		sorters[filetype] = sorter
	end
end

function M.get(filetype)
	return sorters[filetype]
end

return M
