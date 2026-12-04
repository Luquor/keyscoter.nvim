vim.opt.runtimepath:prepend(vim.fn.getcwd())

local keyscoter = require("keyscoter")

local function buffer_with(lines)
	local bufnr = vim.api.nvim_create_buf(false, true)
	vim.api.nvim_set_current_buf(bufnr)
	vim.bo[bufnr].filetype = "yaml"
	vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, lines)
	return bufnr
end

local function assert_buffer(bufnr, expected)
	local actual = vim.api.nvim_buf_get_lines(bufnr, 0, -1, false)
	assert(vim.deep_equal(actual, expected), vim.inspect(actual))
end

keyscoter.setup({ notify = false })

local bufnr = buffer_with({
	"lguemat:",
	"  ensure: present",
	"  comment: Lylia GUEMAT",
	"  home: /home/lguemat",
	"  groups: [ 'biusers' ]",
	"aelbir:",
	"  ensure: present",
	"  comment: Ahmed EL BIR",
	"ylenevez:",
	"  ensure: present",
	"  comment: Yoan LE NEVEZ",
})
local result = keyscoter.sort()
assert(result.changed and result.groups == 1)
assert_buffer(bufnr, {
	"aelbir:",
	"  ensure: present",
	"  comment: Ahmed EL BIR",
	"lguemat:",
	"  ensure: present",
	"  comment: Lylia GUEMAT",
	"  home: /home/lguemat",
	"  groups: [ 'biusers' ]",
	"ylenevez:",
	"  ensure: present",
	"  comment: Yoan LE NEVEZ",
})

bufnr = buffer_with({
	"b:",
	"  z: 1",
	"  a: 2",
	"a:",
	"  nested:",
	"    y: 1",
	"    x: 2",
})
keyscoter.sort({ recursive = true })
assert_buffer(bufnr, {
	"a:",
	"  nested:",
	"    x: 2",
	"    y: 1",
	"b:",
	"  a: 2",
	"  z: 1",
})

bufnr = buffer_with({
	"z: 1",
	"a: 2",
	"m: 3",
})
vim.cmd("KeyscoterSort")
assert_buffer(bufnr, {
	"a: 2",
	"m: 3",
	"z: 1",
})

bufnr = buffer_with({
	"z: 1",
	"a: 2",
	"m: 3",
})
keyscoter.sort({ range = { start_line = 1, end_line = 2 } })
assert_buffer(bufnr, {
	"a: 2",
	"z: 1",
	"m: 3",
})

bufnr = buffer_with({
	"# document header",
	"'z key':",
	"  value: z",
	"# belongs to a key",
	"a: 1",
})
keyscoter.sort()
assert_buffer(bufnr, {
	"# document header",
	"# belongs to a key",
	"a: 1",
	"'z key':",
	"  value: z",
})

vim.cmd("qa!")
