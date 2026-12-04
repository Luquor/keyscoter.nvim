---@class KeyscoterConfig
---@field commands boolean|string Create the sorting user command, optionally with a custom name.
---@field notify boolean Notify after sorting.
---@field keymap string|table|false|nil Install normal-mode mappings; disabled by default.
---@field case_sensitive boolean Compare keys case-sensitively.

local M = {}

local registry = require("keyscoter.registry")
local yaml = require("keyscoter.sorters.yaml")

local defaults = {
	commands = "KeyscoterSort",
	notify = true,
	keymap = nil,
	case_sensitive = false,
}

local config = vim.deepcopy(defaults)
local installed_commands = {}
local installed_keymaps = {}

registry.register({ "yaml", "yaml.docker-compose", "yaml.ansible" }, yaml.sort)

local function notify(message, level)
	if config.notify then
		vim.notify("Keyscoter: " .. message, level)
	end
end

local function clear_commands()
	for _, name in ipairs(installed_commands) do
		pcall(vim.api.nvim_del_user_command, name)
	end
	installed_commands = {}
end

local function clear_keymaps()
	for _, mapping in ipairs(installed_keymaps) do
		pcall(vim.keymap.del, mapping.mode, mapping.lhs)
	end
	installed_keymaps = {}
end

local function install_keymap(lhs, recursive)
	if not lhs then
		return
	end

	vim.keymap.set("n", lhs, function()
		M.sort({ recursive = recursive })
	end, {
		desc = recursive and "Sort YAML keys recursively" or "Sort YAML mapping keys",
	})
	installed_keymaps[#installed_keymaps + 1] = { mode = "n", lhs = lhs }
end

---@param opts table|nil
---@return table|nil
function M.sort(opts)
	opts = opts or {}
	local bufnr = opts.bufnr or vim.api.nvim_get_current_buf()
	local filetype = opts.filetype or vim.bo[bufnr].filetype
	local sorter = registry.get(filetype)
	if not sorter then
		notify("no sorter registered for filetype " .. (filetype ~= "" and filetype or "<empty>"), vim.log.levels.WARN)
		return nil
	end

	local sorter_opts = vim.tbl_extend("force", {
		case_sensitive = config.case_sensitive,
	}, opts)
	local result = sorter(bufnr, sorter_opts)
	if result and result.changed then
		notify(string.format("sorted %d mapping%s", result.groups, result.groups == 1 and "" or "s"), vim.log.levels.INFO)
	else
		notify("already sorted", vim.log.levels.INFO)
	end
	return result
end

---@param filetypes string|string[]
---@param sorter fun(bufnr: integer, opts: table): table
function M.register(filetypes, sorter)
	registry.register(filetypes, sorter)
end

local function create_command(name)
	vim.api.nvim_create_user_command(name, function(command_opts)
		local range
		if command_opts.range > 0 then
			range = {
				start_line = command_opts.line1,
				end_line = command_opts.line2,
			}
		end

		M.sort({
			range = range,
			recursive = command_opts.bang,
		})
	end, {
		bang = true,
		desc = "Sort YAML mapping keys",
		range = true,
	})
	installed_commands[#installed_commands + 1] = name
end

---@param opts KeyscoterConfig|nil
function M.setup(opts)
	config = vim.tbl_deep_extend("force", vim.deepcopy(defaults), opts or {})
	clear_commands()
	clear_keymaps()

	if opts and opts.sorters then
		for filetype, sorter in pairs(opts.sorters) do
			registry.register(filetype, sorter)
		end
	end

	if config.commands then
		local command_name = config.commands == true and defaults.commands or config.commands
		create_command(command_name)
	end

	if type(config.keymap) == "string" then
		-- Keep the original shorthand: keymap = "<leader>ks".
		install_keymap(config.keymap, false)
	elseif type(config.keymap) == "table" then
		install_keymap(config.keymap.sort, false)
		install_keymap(config.keymap.recursive, true)
	end
end

return M
