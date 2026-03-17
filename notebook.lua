-- notebook.lua: Cell rendering, navigation, and editing logic
-- Renders notebook cells as text for display in a NumenText panel

local M = {}

-- Build a horizontal separator line with optional label
local function hline(width, label)
    if width < 2 then return "" end
    local line = "+"
    if label and label ~= "" then
        line = line .. "- " .. label .. " "
    end
    while #line < width - 1 do
        line = line .. "-"
    end
    line = line .. "+"
    return line
end

-- Build a cell label string
local function cell_label(cell)
    local label = cell.cell_type:sub(1, 1):upper() .. cell.cell_type:sub(2)
    if cell.cell_type == "code" then
        if cell.execution_count and cell.execution_count > 0 then
            label = string.format("Code [%d]", cell.execution_count)
        else
            label = "Code [ ]"
        end
    end
    return label
end

-- Render a single cell to lines of text
local function render_cell(cell, index, is_selected, mode, width)
    local lines = {}
    width = width or 80

    -- Cell selection marker
    local marker = is_selected and ">" or " "

    -- Top border with label
    local label = cell_label(cell)
    if is_selected and mode == "edit" then
        label = label .. " *EDIT*"
    end
    lines[#lines+1] = marker .. hline(width - 1, label)

    -- Source lines
    local source = cell.source
    if not source or #source == 0 then
        source = {""}
    end

    for i, line in ipairs(source) do
        local prefix = " "
        if cell.cell_type == "code" then
            prefix = string.format(" %3d ", i)
        else
            prefix = "     "
        end
        lines[#lines+1] = marker .. prefix .. line
    end

    -- Output section for code cells
    if cell.cell_type == "code" and cell.outputs and #cell.outputs > 0 then
        lines[#lines+1] = marker .. hline(width - 1, "Output")

        for _, out in ipairs(cell.outputs) do
            local out_lines = {}
            if out.output_type == "error" and out.traceback and #out.traceback > 0 then
                out_lines = out.traceback
            elseif out.text and out.text ~= "" then
                for ol in (out.text .. "\n"):gmatch("([^\n]*)\n") do
                    out_lines[#out_lines+1] = ol
                end
                -- Remove trailing empty
                if #out_lines > 0 and out_lines[#out_lines] == "" then
                    table.remove(out_lines)
                end
            end

            if #out_lines == 0 and (not out.image_path or out.image_path == "") then
                out_lines = {""}
            end

            for _, ol in ipairs(out_lines) do
                local tag = " "
                if out.output_type == "error" then
                    tag = "!"
                end
                lines[#lines+1] = marker .. tag .. "    " .. ol
            end

            if out.image_path and out.image_path ~= "" then
                lines[#lines+1] = marker .. "     [Image: " .. out.image_path .. "]"
            elseif out.image_data and out.image_data ~= "" then
                lines[#lines+1] = marker .. "     [Image: base64 PNG data]"
            end
        end
    end

    -- Bottom border
    lines[#lines+1] = marker .. hline(width - 1, "")

    return lines
end

-- Render the full notebook to a text string
function M.render(nb, current_cell, mode, width)
    if not nb or not nb.cells then
        return "(No notebook loaded)"
    end

    width = width or 80
    local all_lines = {}

    -- Header
    all_lines[#all_lines+1] = string.format("Notebook: %s | %d cells | Language: %s",
        nb.file_path or "(untitled)",
        #nb.cells,
        nb.language or "unknown")
    all_lines[#all_lines+1] = ""

    for i, cell in ipairs(nb.cells) do
        local is_selected = (i == current_cell)
        local cell_lines = render_cell(cell, i, is_selected, mode, width)
        for _, line in ipairs(cell_lines) do
            all_lines[#all_lines+1] = line
        end
        all_lines[#all_lines+1] = "" -- blank line between cells
    end

    -- Footer with shortcuts
    all_lines[#all_lines+1] = "---"
    local mode_str = mode == "edit" and "EDIT" or "NAV"
    all_lines[#all_lines+1] = string.format("[%s] Cell %d/%d | Shift+Enter: Run | a: Above | b: Below | dd: Delete | m: Toggle Type | Enter: Edit | Esc: Nav",
        mode_str, current_cell, #nb.cells)

    return table.concat(all_lines, "\n")
end

return M
