-- numentext-jupyter: Jupyter notebook plugin for NumenText
-- Entry point: registers file type handler and commands

local parser = dofile(numen._plugin_dir .. "/parser.lua")
local notebook = dofile(numen._plugin_dir .. "/notebook.lua")
local executor = dofile(numen._plugin_dir .. "/executor.lua")

-- State
local state = {
    nb = nil,           -- parsed notebook
    file_path = nil,    -- current .ipynb path
    current_cell = 1,   -- selected cell index (1-based)
    mode = "navigate",  -- "navigate" or "edit"
    exec_counter = 0,   -- execution counter
    modified = false,
    pending_d = false,  -- for "dd" delete shortcut
}

-- Render the notebook to the panel
local function render()
    if not state.nb then return end
    local text = notebook.render(state.nb, state.current_cell, state.mode)
    numen.panel_set_content("jupyter.notebook", text)
end

-- Mark notebook as modified
local function mark_modified()
    state.modified = true
    render()
end

-- Save notebook
local function save()
    if not state.nb or not state.file_path then return end
    local json_str = parser.serialize(state.nb)
    local f = io.open(state.file_path, "w")
    if f then
        f:write(json_str)
        f:close()
        state.modified = false
        numen.status_message("Notebook saved")
    else
        numen.output_append("Error: could not write to " .. state.file_path .. "\n")
    end
end

-- Execute current cell
local function run_cell()
    if not state.nb then return end
    local cell = state.nb.cells[state.current_cell]
    if not cell or cell.cell_type ~= "code" then return end

    local code = table.concat(cell.source, "\n")
    if code:match("^%s*$") then return end

    numen.status_message("Executing cell...")
    local result = executor.execute(code, state.nb.language)

    state.exec_counter = state.exec_counter + 1
    cell.execution_count = state.exec_counter
    cell.outputs = {result}

    -- Advance to next cell
    if state.current_cell < #state.nb.cells then
        state.current_cell = state.current_cell + 1
    end

    mark_modified()
    numen.status_message("Cell executed")
end

-- Execute all cells
local function run_all()
    if not state.nb then return end
    for i, cell in ipairs(state.nb.cells) do
        if cell.cell_type == "code" then
            state.current_cell = i
            local code = table.concat(cell.source, "\n")
            if not code:match("^%s*$") then
                local result = executor.execute(code, state.nb.language)
                state.exec_counter = state.exec_counter + 1
                cell.execution_count = state.exec_counter
                cell.outputs = {result}
            end
        end
    end
    mark_modified()
    numen.status_message("All cells executed")
end

-- Insert cell above
local function insert_above()
    if not state.nb then return end
    local new_cell = {cell_type = "code", source = {""}, outputs = {}, metadata = {}}
    table.insert(state.nb.cells, state.current_cell, new_cell)
    mark_modified()
end

-- Insert cell below
local function insert_below()
    if not state.nb then return end
    local new_cell = {cell_type = "code", source = {""}, outputs = {}, metadata = {}}
    table.insert(state.nb.cells, state.current_cell + 1, new_cell)
    state.current_cell = state.current_cell + 1
    mark_modified()
end

-- Delete current cell
local function delete_cell()
    if not state.nb then return end
    if #state.nb.cells <= 1 then
        -- Clear the last cell instead of deleting
        state.nb.cells[1].source = {""}
        state.nb.cells[1].outputs = {}
    else
        table.remove(state.nb.cells, state.current_cell)
        if state.current_cell > #state.nb.cells then
            state.current_cell = #state.nb.cells
        end
    end
    mark_modified()
end

-- Toggle cell type between code and markdown
local function toggle_type()
    if not state.nb then return end
    local cell = state.nb.cells[state.current_cell]
    if not cell then return end
    if cell.cell_type == "code" then
        cell.cell_type = "markdown"
        cell.outputs = {}
    else
        cell.cell_type = "code"
    end
    mark_modified()
end

-- Register file handler for .ipynb files
numen.register_file_handler(".ipynb", function(path, content)
    local nb, err = parser.parse(content)
    if not nb then
        numen.output_append("Error parsing notebook: " .. (err or "unknown error") .. "\n")
        return
    end

    state.nb = nb
    state.file_path = path
    state.current_cell = 1
    state.mode = "navigate"
    state.modified = false
    state.exec_counter = 0

    -- Count existing execution counters
    for _, cell in ipairs(nb.cells) do
        if cell.execution_count and cell.execution_count > state.exec_counter then
            state.exec_counter = cell.execution_count
        end
    end

    -- Register panel and show it
    numen.register_panel("jupyter.notebook", "bottom")
    numen.panel_show("jupyter.notebook")
    render()
    numen.status_message("Notebook: " .. path)
end)

-- Register commands
numen.register_command("jupyter.run_cell", "Run Cell", run_cell)
numen.register_command("jupyter.run_all", "Run All Cells", run_all)
numen.register_command("jupyter.insert_above", "Insert Cell Above", insert_above)
numen.register_command("jupyter.insert_below", "Insert Cell Below", insert_below)
numen.register_command("jupyter.delete_cell", "Delete Cell", delete_cell)
numen.register_command("jupyter.toggle_type", "Toggle Cell Type", toggle_type)

-- Register menu items
numen.register_menu_item("Notebook", "Run Cell (Shift+Enter)", run_cell)
numen.register_menu_item("Notebook", "Run All Cells", run_all)
numen.register_menu_item("Notebook", "Insert Cell Above", insert_above)
numen.register_menu_item("Notebook", "Insert Cell Below", insert_below)
numen.register_menu_item("Notebook", "Delete Cell", delete_cell)
numen.register_menu_item("Notebook", "Toggle Cell Type", toggle_type)
numen.register_menu_item("Notebook", "Save Notebook", save)

-- Register keyboard shortcut for Shift+Enter
numen.register_shortcut("Shift+Enter", run_cell)
