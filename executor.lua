-- executor.lua: Python/R/Julia subprocess execution for code cells

local M = {}

-- Execute code via subprocess and return an output table
function M.execute(code, language)
    language = (language or "python"):lower()

    local cmd
    if language == "python" or language == "python3" or language == "" then
        cmd = "python3"
    elseif language == "r" then
        cmd = "Rscript"
    elseif language == "julia" then
        cmd = "julia"
    else
        cmd = "python3"
    end

    -- Write code to a temp file for execution
    local tmp_path = os.tmpname()
    local f = io.open(tmp_path, "w")
    if not f then
        return {
            output_type = "error",
            text = "Error: could not create temp file",
            traceback = {"could not create temp file"},
            stream_name = "",
            image_data = "",
            image_path = "",
        }
    end
    f:write(code)
    f:close()

    -- Build the execution command
    local exec_cmd
    if language == "r" then
        exec_cmd = cmd .. " " .. tmp_path .. " 2>&1"
    elseif language == "julia" then
        exec_cmd = cmd .. " " .. tmp_path .. " 2>&1"
    else
        exec_cmd = cmd .. " " .. tmp_path .. " 2>&1"
    end

    -- Execute
    local handle = io.popen(exec_cmd, "r")
    local output_text = ""
    if handle then
        output_text = handle:read("*a") or ""
        handle:close()
    end

    -- Clean up temp file
    os.remove(tmp_path)

    -- Check if output looks like an error (heuristic)
    local is_error = false
    if output_text:match("Traceback") or output_text:match("Error:") or output_text:match("SyntaxError") then
        is_error = true
    end

    if is_error then
        local traceback_lines = {}
        for line in (output_text .. "\n"):gmatch("([^\n]*)\n") do
            traceback_lines[#traceback_lines+1] = line
        end
        return {
            output_type = "error",
            text = "Error: " .. output_text,
            traceback = traceback_lines,
            stream_name = "",
            image_data = "",
            image_path = "",
        }
    end

    return {
        output_type = "stream",
        text = output_text,
        stream_name = "stdout",
        traceback = {},
        image_data = "",
        image_path = "",
    }
end

-- Save base64 image data to a temp file, return the path
function M.save_image(image_data, index)
    if not image_data or image_data == "" then
        return nil, "no image data"
    end

    -- Use numen.exec if available to decode base64, otherwise write raw
    local path = os.tmpname() .. ".png"

    -- Try using base64 command-line tool
    local tmp_b64 = os.tmpname()
    local f = io.open(tmp_b64, "w")
    if f then
        f:write(image_data)
        f:close()
        os.execute("base64 -d < " .. tmp_b64 .. " > " .. path .. " 2>/dev/null || base64 -D < " .. tmp_b64 .. " > " .. path .. " 2>/dev/null")
        os.remove(tmp_b64)
        return path
    end

    return nil, "could not save image"
end

return M
