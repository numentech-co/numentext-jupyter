-- parser.lua: .ipynb v4 JSON parsing and serialization
-- Uses numen.json_decode/json_encode if available, otherwise a minimal JSON parser

local M = {}

-- Try to use numen's JSON functions, fall back to basic implementation
local json_decode, json_encode

-- Minimal JSON decoder for Lua
-- Handles: strings, numbers, booleans, null, arrays, objects
local function skip_ws(s, i)
    return s:match("^%s*()", i)
end

local function decode_value(s, i)
    i = skip_ws(s, i)
    local c = s:sub(i, i)

    if c == '"' then
        -- String
        local j = i + 1
        local parts = {}
        while j <= #s do
            local ch = s:sub(j, j)
            if ch == '\\' then
                local esc = s:sub(j + 1, j + 1)
                if esc == '"' then parts[#parts+1] = '"'
                elseif esc == '\\' then parts[#parts+1] = '\\'
                elseif esc == '/' then parts[#parts+1] = '/'
                elseif esc == 'n' then parts[#parts+1] = '\n'
                elseif esc == 'r' then parts[#parts+1] = '\r'
                elseif esc == 't' then parts[#parts+1] = '\t'
                elseif esc == 'b' then parts[#parts+1] = '\b'
                elseif esc == 'f' then parts[#parts+1] = '\f'
                elseif esc == 'u' then
                    local hex = s:sub(j + 2, j + 5)
                    local code = tonumber(hex, 16)
                    if code then
                        if code < 128 then
                            parts[#parts+1] = string.char(code)
                        else
                            parts[#parts+1] = "\\u" .. hex
                        end
                    end
                    j = j + 4
                end
                j = j + 2
            elseif ch == '"' then
                return table.concat(parts), j + 1
            else
                parts[#parts+1] = ch
                j = j + 1
            end
        end
        return nil, i

    elseif c == '{' then
        -- Object
        local obj = {}
        i = skip_ws(s, i + 1)
        if s:sub(i, i) == '}' then return obj, i + 1 end
        while true do
            local key, val
            key, i = decode_value(s, i)
            if type(key) ~= "string" then return nil, i end
            i = skip_ws(s, i)
            if s:sub(i, i) ~= ':' then return nil, i end
            i = i + 1
            val, i = decode_value(s, i)
            obj[key] = val
            i = skip_ws(s, i)
            if s:sub(i, i) == '}' then return obj, i + 1 end
            if s:sub(i, i) ~= ',' then return nil, i end
            i = skip_ws(s, i + 1)
        end

    elseif c == '[' then
        -- Array
        local arr = {}
        i = skip_ws(s, i + 1)
        if s:sub(i, i) == ']' then return arr, i + 1 end
        while true do
            local val
            val, i = decode_value(s, i)
            arr[#arr+1] = val
            i = skip_ws(s, i)
            if s:sub(i, i) == ']' then return arr, i + 1 end
            if s:sub(i, i) ~= ',' then return nil, i end
            i = skip_ws(s, i + 1)
        end

    elseif s:sub(i, i + 3) == "true" then
        return true, i + 4
    elseif s:sub(i, i + 4) == "false" then
        return false, i + 5
    elseif s:sub(i, i + 3) == "null" then
        return nil, i + 4
    else
        -- Number
        local num_str = s:match("^-?%d+%.?%d*[eE]?[+-]?%d*", i)
        if num_str then
            return tonumber(num_str), i + #num_str
        end
        return nil, i
    end
end

local function json_decode_impl(s)
    if type(s) ~= "string" or #s == 0 then
        return nil, "empty input"
    end
    local val, pos = decode_value(s, 1)
    return val
end

-- Minimal JSON encoder
local function json_encode_impl(val, indent, level)
    indent = indent or "  "
    level = level or 0
    local pad = string.rep(indent, level)
    local pad1 = string.rep(indent, level + 1)

    if val == nil then
        return "null"
    elseif type(val) == "boolean" then
        return val and "true" or "false"
    elseif type(val) == "number" then
        if val == math.floor(val) and val < 1e15 and val > -1e15 then
            return string.format("%d", val)
        end
        return tostring(val)
    elseif type(val) == "string" then
        local escaped = val:gsub('\\', '\\\\')
            :gsub('"', '\\"')
            :gsub('\n', '\\n')
            :gsub('\r', '\\r')
            :gsub('\t', '\\t')
            :gsub('\b', '\\b')
            :gsub('\f', '\\f')
        return '"' .. escaped .. '"'
    elseif type(val) == "table" then
        -- Check if it's an array (sequential integer keys starting at 1)
        local is_array = true
        local max_idx = 0
        for k, _ in pairs(val) do
            if type(k) == "number" and k == math.floor(k) and k > 0 then
                if k > max_idx then max_idx = k end
            else
                is_array = false
                break
            end
        end
        -- Empty table: check if it should be array or object
        if next(val) == nil then
            -- Convention: tables with no keys default to empty object
            return "{}"
        end

        if is_array and max_idx == #val then
            local parts = {}
            for i = 1, #val do
                parts[i] = pad1 .. json_encode_impl(val[i], indent, level + 1)
            end
            return "[\n" .. table.concat(parts, ",\n") .. "\n" .. pad .. "]"
        else
            local parts = {}
            -- Sort keys for deterministic output
            local keys = {}
            for k in pairs(val) do keys[#keys+1] = k end
            table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
            for _, k in ipairs(keys) do
                parts[#parts+1] = pad1 .. json_encode_impl(tostring(k), indent, level + 1) .. ": " .. json_encode_impl(val[k], indent, level + 1)
            end
            return "{\n" .. table.concat(parts, ",\n") .. "\n" .. pad .. "}"
        end
    end
    return "null"
end

-- Use numen's JSON if available, otherwise use our own
if numen and numen.json_decode then
    json_decode = numen.json_decode
else
    json_decode = json_decode_impl
end

if numen and numen.json_encode then
    json_encode = numen.json_encode
else
    json_encode = function(val) return json_encode_impl(val) end
end

-- Parse multiline source: can be a string or array of strings
local function parse_source(raw)
    if type(raw) == "string" then
        local lines = {}
        for line in (raw .. "\n"):gmatch("([^\n]*)\n") do
            lines[#lines+1] = line
        end
        -- Remove trailing empty line from final newline
        if #lines > 0 and lines[#lines] == "" then
            table.remove(lines)
        end
        return lines
    elseif type(raw) == "table" then
        local result = {}
        for _, line in ipairs(raw) do
            -- Lines in the array typically end with \n
            line = line:gsub("\n$", "")
            result[#result+1] = line
        end
        return result
    end
    return {}
end

-- Parse text from output (string or array of strings) into a single string
local function parse_text(raw)
    if type(raw) == "string" then
        return raw
    elseif type(raw) == "table" then
        return table.concat(raw, "")
    end
    return ""
end

-- Parse a .ipynb JSON string into our notebook structure
function M.parse(content)
    local raw = json_decode(content)
    if not raw then
        return nil, "invalid JSON"
    end

    if (raw.nbformat or 0) < 4 then
        if raw.nbformat == 0 and (not raw.cells or #raw.cells == 0) then
            return nil, "not a valid Jupyter notebook"
        end
    end

    local nb = {
        nbformat = raw.nbformat or 4,
        nbformat_minor = raw.nbformat_minor or 5,
        metadata = raw.metadata or {},
        language = "",
        cells = {},
    }

    -- Extract language from metadata
    if raw.metadata then
        if raw.metadata.kernelspec and raw.metadata.kernelspec.language then
            nb.language = raw.metadata.kernelspec.language
        elseif raw.metadata.language_info and raw.metadata.language_info.name then
            nb.language = raw.metadata.language_info.name
        end
    end

    -- Parse cells
    if raw.cells then
        for _, rc in ipairs(raw.cells) do
            local cell = {
                cell_type = rc.cell_type or "code",
                source = parse_source(rc.source),
                outputs = {},
                execution_count = rc.execution_count or 0,
                metadata = rc.metadata or {},
            }

            -- Parse outputs
            if rc.outputs then
                for _, ro in ipairs(rc.outputs) do
                    local out = {
                        output_type = ro.output_type or "stream",
                        text = "",
                        stream_name = ro.name or "stdout",
                        traceback = ro.traceback or {},
                        image_data = "",
                        image_path = "",
                    }

                    if ro.output_type == "stream" then
                        out.text = parse_text(ro.text)
                    elseif ro.output_type == "execute_result" or ro.output_type == "display_data" then
                        if ro.data and ro.data["text/plain"] then
                            out.text = parse_text(ro.data["text/plain"])
                        end
                        if ro.data and ro.data["image/png"] then
                            out.image_data = ro.data["image/png"]
                        end
                    elseif ro.output_type == "error" then
                        out.text = (ro.ename or "Error") .. ": " .. (ro.evalue or "")
                    end

                    cell.outputs[#cell.outputs+1] = out
                end
            end

            nb.cells[#nb.cells+1] = cell
        end
    end

    return nb
end

-- Convert source lines to Jupyter array format (each line except last gets trailing \n)
local function source_to_array(lines)
    if not lines or #lines == 0 then
        return {}
    end
    local arr = {}
    for i, line in ipairs(lines) do
        if i < #lines then
            arr[i] = line .. "\n"
        else
            arr[i] = line
        end
    end
    return arr
end

-- Convert text to Jupyter array format
local function text_to_array(text)
    if not text or text == "" then return {} end
    local lines = {}
    for line in (text .. "\n"):gmatch("([^\n]*)\n") do
        lines[#lines+1] = line
    end
    local arr = {}
    for i, line in ipairs(lines) do
        if i < #lines then
            arr[i] = line .. "\n"
        else
            arr[i] = line
        end
    end
    return arr
end

-- Serialize notebook back to .ipynb JSON string
function M.serialize(nb)
    local raw = {
        nbformat = nb.nbformat or 4,
        nbformat_minor = nb.nbformat_minor or 5,
        metadata = nb.metadata or {},
        cells = {},
    }

    for _, cell in ipairs(nb.cells) do
        local rc = {
            cell_type = cell.cell_type,
            source = source_to_array(cell.source),
            metadata = cell.metadata or {},
        }

        if cell.execution_count and cell.execution_count > 0 then
            rc.execution_count = cell.execution_count
        else
            rc.execution_count = nil
        end

        if cell.cell_type == "code" then
            rc.outputs = {}
            if cell.outputs then
                for _, out in ipairs(cell.outputs) do
                    local ro = {output_type = out.output_type}
                    if out.output_type == "stream" then
                        ro.name = out.stream_name or "stdout"
                        ro.text = text_to_array(out.text)
                    elseif out.output_type == "execute_result" or out.output_type == "display_data" then
                        ro.data = {}
                        if out.text and out.text ~= "" then
                            ro.data["text/plain"] = text_to_array(out.text)
                        end
                        if out.image_data and out.image_data ~= "" then
                            ro.data["image/png"] = out.image_data
                        end
                        if out.output_type == "execute_result" then
                            ro.execution_count = cell.execution_count
                        end
                        ro.metadata = {}
                    elseif out.output_type == "error" then
                        ro.traceback = out.traceback or {}
                        local parts = out.text:match("^(.-):%s(.+)$")
                        if parts then
                            ro.ename = out.text:match("^(.-):")
                            ro.evalue = out.text:match(":%s(.+)$")
                        else
                            ro.ename = "Error"
                            ro.evalue = out.text or ""
                        end
                    end
                    rc.outputs[#rc.outputs+1] = ro
                end
            end
        end

        raw.cells[#raw.cells+1] = rc
    end

    return json_encode(raw)
end

return M
