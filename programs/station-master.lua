local json = require("/programs/api/json")

local modem = peripheral.find("modem")

local term_width, term_height = term.getSize()
local tab_panel = window.create(term.native(), 1, 1, term_width, 1)
local log_panel = window.create(term.native(), 1, 2, term_width, term_height - 2)
local cmd_panel = window.create(term.native(), 1, term_height, term_width, 1)

local master_entry = {
    name = "Master",
    channel = os.getComputerID(),
    scroll = 0,
    lines = {}
}
local logs = {
    master_entry
}
local active_tab = 1
local command = ""

local function print_tab()
    tab_panel.setBackgroundColor(colors.black)
    tab_panel.clear()
    tab_panel.setCursorPos(2, 1)
    tab_panel.setTextColor(colors.black)
    for i, entry in pairs(logs) do
        if i == active_tab then
            tab_panel.setBackgroundColor(colors.white)
        else
            tab_panel.setBackgroundColor(colors.lightGray)
        end
        tab_panel.write(entry["name"])
        tab_panel.setBackgroundColor(colors.black)
        tab_panel.write(" ")
    end
end

local function print_lines()
    local s_w, s_h = log_panel.getSize()
    local entry = logs[active_tab]
    local sub_lines = {table.unpack(entry["lines"], math.max(#entry["lines"] - entry["scroll"] - s_h + 1, 1), math.max(#entry["lines"] - entry["scroll"], 1))}
    log_panel.clear()
    for i, line in pairs(sub_lines) do
        log_panel.setCursorPos(1, i)
        log_panel.write("[" .. line.type .. "](" .. os.date("%H:%M:%S", line.time) .. ") " .. line.text)
    end
end

local function print_command()
    cmd_panel.clear()
    cmd_panel.setCursorPos(1, 1)
    cmd_panel.write(command)
    cmd_panel.setCursorBlink(true)
end

local function get_entry_by_channel(channel)
    for i, entry in pairs(logs) do
        if entry["channel"] == channel then
            return entry, i
        end
    end
end

local function get_entry_by_name(name)
    for i, entry in pairs(logs) do
        if entry["name"] == name then
            return entry, i
        end
    end
end

local function entry_comparator(a, b)
    local number_a = tonumber(a["name"])
    local number_b = tonumber(b["name"])
    if number_a ~= nil and number_b ~= nil then
        return number_a < number_b
    else
        return a["name"]:lower() < b["name"]:lower()
    end
end

local function create_entry(channel, message)
    local active_name = logs[active_tab] and logs[active_tab]["name"] or tostring(message["name"])
    local entry = {
        name = tostring(message["name"]),
        channel = channel,
        scroll = 0,
        lines = {}
    }
    logs[#logs+1] = entry
    table.sort(logs, entry_comparator)
    local new_index = 0
    for i, e in pairs(logs) do
        if e["name"] == active_name then
            active_tab = i
        end
        if e["name"] == entry["name"] then
            new_index = i
        end
    end
    return entry, new_index
end

local function add_to_entry(entry, message)
    local lines = entry["lines"]
    lines[#lines+1] = {
        type = message["type"] or "info",
        time = os.epoch("local") / 1000,
        text = message["text"]
    }
    local index = 0
    for i, e in pairs(logs) do
        if e == entry then
            index = i
        end
    end
    if active_tab == index then
        if entry.scroll ~= 0 then
            entry.scroll = entry.scroll + 1
        end
    else
        entry.scroll = 0
    end
end

local function execute_command()
    local cmd = {}
    for str in string.gmatch(command, "([^ ]+)") do
        cmd[#cmd+1] = str
    end
    if cmd[1] == "clear" then
        logs[active_tab].lines = {}
        logs[active_tab].scroll = 0
        print_lines()
    elseif cmd[1] == "remote" then
        if #cmd >= 3 then
            local entry = get_entry_by_name(cmd[2])
            if entry then
                modem.transmit(entry["channel"], os.getComputerID(), table.concat({table.unpack(cmd, 3)}, " "))
            else
                add_to_entry(master_entry, {type="error", text="No entry named " .. cmd[2]})
            end
        else
            add_to_entry(master_entry, {type="error", text="usage: remote <name> <command>"})
        end
    end
end

local function modem_message(event)
    local channel, reply_channel, message = table.unpack(event, 3, 5)
    if channel == 1 then
        if type(message) == "table" then
            local entry, index = get_entry_by_channel(reply_channel)
            if not entry then
                entry, index = create_entry(reply_channel, message)
            end
            add_to_entry(entry, {type="info", text="connected to master"})
            print_tab()
            if index == active_tab then
               print_lines() 
            end
            modem.transmit(reply_channel, os.getComputerID(), "registered")
        end
    elseif channel == os.getComputerID() then
        if type(message) == "table" then
            local entry, index = get_entry_by_channel(reply_channel)
            add_to_entry(entry, message)
            if index == active_tab then
                print_lines()
            end
        end
    end
end

local function key(event)
    local key = event[2]
    if key == keys.backspace then
        command = string.sub(command, 1, #command - 1)
        print_command()
    elseif key == keys.enter then
        execute_command()
        command = ""
        print_command()
    elseif key == keys.left then
        active_tab = ((active_tab + #logs - 2) % #logs) + 1
        print_tab()
        print_lines()
    elseif key == keys.right then
        active_tab = (active_tab % #logs) + 1
        print_tab()
        print_lines()
    elseif key == keys.up then
        local entry = logs[active_tab]
        entry["scroll"] = math.max(math.min(entry["scroll"] + 1, #entry["lines"] - 1), 0)
        print_lines()
    elseif key == keys.down then
        local entry = logs[active_tab]
        entry["scroll"] = math.max(entry["scroll"] - 1, 0)
        print_lines()
    end
end

local function char(event)
    command = command .. event[2]
    print_command()
end

term.clear()
modem.open(1)
modem.open(os.getComputerID())

sleep(0.05)

modem.transmit(1, os.getComputerID(), "register")

local function main_loop()
    local event = {os.pullEvent()}
    
    if event[1] == "modem_message" then
        modem_message(event)
    elseif event[1] == "key" then
        key(event)
    elseif event[1] == "char" then
        char(event)
    end
end

while true do
    local status, err = pcall(main_loop)
    if err == "Terminate" then
        return
    end
    if not status then
        local err_str = type(err) == "string" and err or json.encode(err)
        add_to_entry(master_entry, {type="error", text=err_str})
    end
end