local M = {}

local function trim(value)
	return value:match("^%s*(.-)%s*$")
end

local function is_trivia(line)
	local content = line:match("^[ \t]*(.*)$") or ""
	return content == "" or content:sub(1, 1) == "#"
end

local function indentation(line)
	local prefix = line:match("^[ \t]*") or ""
	return #prefix
end

-- Find a YAML mapping colon without treating colons in quoted keys or flow
-- collections as separators. This intentionally handles block mappings only.
local function mapping_colon(content)
	local quote
	local escaped = false
	local flow_depth = 0

	for index = 1, #content do
		local character = content:sub(index, index)
		local next_character = content:sub(index + 1, index + 1)

		if quote == '"' then
			if escaped then
				escaped = false
			elseif character == "\\" then
				escaped = true
			elseif character == '"' then
				quote = nil
			end
		elseif quote == "'" then
			if character == "'" and next_character == "'" then
				-- YAML escapes a single quote by doubling it.
				index = index + 1
			elseif character == "'" then
				quote = nil
			end
		elseif character == '"' or character == "'" then
			quote = character
		elseif character == "[" or character == "{" then
			flow_depth = flow_depth + 1
		elseif character == "]" or character == "}" then
			flow_depth = math.max(0, flow_depth - 1)
		elseif character == ":" and flow_depth == 0 then
			if next_character == "" or next_character:match("[%s#]") then
				return index
			end
		end
	end
end

---@param line string
---@return table|nil
local function parse_key(line)
	local indent = indentation(line)
	local content = line:sub(indent + 1)

	-- Sequence entries are deliberately left alone in this first YAML sorter.
	if content == "" or content:sub(1, 1) == "-" or content:sub(1, 1) == "?" then
		return nil
	end

	local colon = mapping_colon(content)
	if not colon then
		return nil
	end

	local key = trim(content:sub(1, colon - 1))
	if key == "" then
		return nil
	end

	return {
		line = nil,
		indent = indent,
		raw = key,
	}
end

local function close_state(states, groups, indent, finish)
	local state = states[indent]
	if not state then
		return
	end

	states[indent] = nil
	if #state.entries > 1 then
		state.finish = finish
		groups[#groups + 1] = state
	end
end

-- Finds mapping groups at every indentation level in one pass. A group stays
-- open while its children are being scanned, and closes at the next scalar or
-- mapping boundary at the same or a lower indentation.
local function find_groups(lines, first, last)
	local states = {}
	local groups = {}

	for line_number = first, last do
		local line = lines[line_number]
		local entry = parse_key(line)

		if not is_trivia(line) then
			local line_indent = indentation(line)
			local indents_to_close = {}

			for active_indent in pairs(states) do
				local same_level_entry = entry and active_indent == line_indent
				if active_indent > line_indent or (active_indent == line_indent and not same_level_entry) then
					indents_to_close[#indents_to_close + 1] = active_indent
				end
			end

			table.sort(indents_to_close, function(left, right)
				return left > right
			end)
			for _, active_indent in ipairs(indents_to_close) do
				close_state(states, groups, active_indent, line_number - 1)
			end

			if entry then
				entry.line = line_number
				local state = states[entry.indent]
				if not state then
					state = {
						start = line_number,
						indent = entry.indent,
						entries = {},
					}
					states[entry.indent] = state
				end
				state.entries[#state.entries + 1] = entry
			end
		end
	end

	for active_indent in pairs(states) do
		close_state(states, groups, active_indent, last)
	end

	table.sort(groups, function(left, right)
		return left.start < right.start
	end)
	return groups
end

local function normalized_key(raw, case_sensitive)
	local key = raw
	local first = key:sub(1, 1)
	local last = key:sub(-1)
	if (first == '"' and last == '"') or (first == "'" and last == "'") then
		key = key:sub(2, -2)
	end

	if not case_sensitive then
		key = key:lower()
	end
	return key
end

local function lines_between(lines, first, last)
	local result = {}
	for line_number = first, last do
		result[#result + 1] = lines[line_number]
	end
	return result
end

local function blocks_for(group, lines)
	local blocks = {}
	local starts = {}
	local trailing_start = group.finish + 1

	-- Trivia after the last value belongs to the mapping boundary, not to the
	-- last key. Keeping it outside the movable blocks preserves blank separators
	-- when a nested mapping is reordered.
	while trailing_start > group.start and is_trivia(lines[trailing_start - 1]) do
		trailing_start = trailing_start - 1
	end

	for index, entry in ipairs(group.entries) do
		local block_start = entry.line
		if index > 1 then
			local candidate = entry.line - 1
			while candidate >= group.start and is_trivia(lines[candidate]) do
				block_start = candidate
				candidate = candidate - 1
			end
		end
		starts[index] = block_start
	end

	for index, entry in ipairs(group.entries) do
		local block_end = (starts[index + 1] or trailing_start) - 1
		blocks[index] = {
			key = entry.raw,
			original_index = index,
			lines = lines_between(lines, starts[index], block_end),
		}
	end

	return blocks, lines_between(lines, trailing_start, group.finish)
end

local function sort_group(lines, group, case_sensitive)
	local blocks, suffix = blocks_for(group, lines)
	table.sort(blocks, function(left, right)
		local left_key = normalized_key(left.key, case_sensitive)
		local right_key = normalized_key(right.key, case_sensitive)
		if left_key == right_key then
			return left.original_index < right.original_index
		end
		return left_key < right_key
	end)

	local sorted = {}
	for _, block in ipairs(blocks) do
		for _, line in ipairs(block.lines) do
			sorted[#sorted + 1] = line
		end
	end
	for _, line in ipairs(suffix) do
		sorted[#sorted + 1] = line
	end

	local original = lines_between(lines, group.start, group.finish)
	local changed = false
	if #original ~= #sorted then
		changed = true
	else
		for index = 1, #original do
			if original[index] ~= sorted[index] then
				changed = true
				break
			end
		end
	end

	return sorted, changed
end

local function range_for(opts, line_count)
	if not opts.range then
		return 1, line_count
	end

	local first = math.max(1, opts.range.start_line or opts.range[1] or 1)
	local last = math.min(line_count, opts.range.end_line or opts.range[2] or line_count)
	return first, math.max(first, last)
end

---@param bufnr integer
---@param opts table
---@return table
function M.sort(bufnr, opts)
	opts = opts or {}
	local lines = vim.api.nvim_buf_get_lines(bufnr, 0, -1, false)
	if #lines == 0 then
		return { changed = false, groups = 0 }
	end

	local first, last = range_for(opts, #lines)
	local groups = find_groups(lines, first, last)
	local eligible = {}
	for _, group in ipairs(groups) do
		if group.start >= first and group.finish <= last then
			eligible[#eligible + 1] = group
		end
	end

	if not opts.recursive then
		local shallowest
		for _, group in ipairs(eligible) do
			shallowest = math.min(shallowest or group.indent, group.indent)
		end
		local shallow_groups = {}
		for _, group in ipairs(eligible) do
			if group.indent == shallowest then
				shallow_groups[#shallow_groups + 1] = group
			end
		end
		eligible = shallow_groups
	end

	-- Nested groups must be rewritten first. Sorting does not change line
	-- counts, so all recorded ranges remain valid when their parent is moved.
	table.sort(eligible, function(left, right)
		if left.indent == right.indent then
			return left.start > right.start
		end
		return left.indent > right.indent
	end)

	local changed_groups = 0
	for _, group in ipairs(eligible) do
		local replacement, changed = sort_group(lines, group, opts.case_sensitive == true)
		if changed then
			vim.api.nvim_buf_set_lines(bufnr, group.start - 1, group.finish, false, replacement)
			for line_number = group.start, group.finish do
				lines[line_number] = replacement[line_number - group.start + 1]
			end
			changed_groups = changed_groups + 1
		end
	end

	return {
		changed = changed_groups > 0,
		groups = changed_groups,
	}
end

return M
