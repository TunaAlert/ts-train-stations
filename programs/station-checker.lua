local yaml = require("/programs/api/yaml")
local json = require("/programs/api/json")

local modem = peripheral.find("modem", function (name, modem) return not modem.isWireless() end)
local wireless_modem = peripheral.find("modem", function (name, modem) return modem.isWireless() end)
local stations = {peripheral.find("Create_Station")}

local config_path = "/.data/station-checker/config.yaml"
local config = yaml.load(config_path)
if config == nil then
    config = {
        platform = 0,
        depart_timeout = 5,
        check_imminent = false,
        stations = {
            ["1"] = {
                from = "east",
                to = "west"
            },
            ["2"] = {
                from = "west",
                to = "east"
            }
        },
        observers = {
            ["1"] = {
                from = "east"
            },
            ["2"] = {
                from = "west"
            }
        }
    }
    yaml.save(config, config_path)
    shell.run("edit " .. config_path)
    return
end

local platform = config["platform"]

local function get_observer_direction(observer_name)
    local observer_config = config["observers"][observer_name]
    if observer_config then
        return observer_config["from"]
    end
end

local function get_station_direction(station)
    local name = peripheral.getName(station)
    local station_config = config["stations"][name]
    if station_config then
        return station_config["from"], station_config["to"]
    end
end

local function is_train_approaching(from_direction)
    for i, station in pairs(stations) do
        local from, to = get_station_direction(station)
        if from == from_direction and station.isTrainEnroute() then
            return true
        end
    end
    return false
end

local depart_timeout = nil
local master_id = 0

modem.open(os.getComputerID())
wireless_modem.open(1)
wireless_modem.open(os.getComputerID())

local evt
repeat
    local timer = os.startTimer(1)
    wireless_modem.transmit(1, os.getComputerID(), {name = tostring(platform)})
    evt = {os.pullEvent()}
    os.cancelTimer(timer)
until evt[1] == "modem_message" and evt[5] == "registered"

master_id = evt[4]

local function main_loop()
    evt = {os.pullEvent()}

    if evt[1] == "timer" then
        if evt[2] == depart_timeout then
            depart_timeout = nil
        end
    elseif evt[1] == "train_departure" then
        depart_timeout = os.startTimer(config["depart_timeout"])
    elseif evt[1] == "train_imminent" then
        if config["check_imminent"] then
            local station_name = evt[2]
            local station = peripheral.wrap(station_name)
            local from, to = get_station_direction(station)
            local train_name = evt[3]
            wireless_modem.transmit(master_id, os.getComputerID(), {type="info", text=(train_name .. " incoming on platform " .. tostring(platform))})
            modem.transmit(1, os.getComputerID(), {to = "speaker", announcement = {train = train_name, platform = platform, from = from}})
        end
    elseif evt[1] == "train_passing" then
        if depart_timeout == nil then
            local observer_name = evt[2]
            local train_name = evt[3]
            local observer_direction = get_observer_direction(observer_name)
            if is_train_approaching(observer_direction) then
                wireless_modem.transmit(master_id, os.getComputerID(), {type="info", text=(train_name .. " observed on platform " .. tostring(platform))})
                modem.transmit(1, os.getComputerID(), {to = "speaker", announcement = {train = train_name, platform = platform, from = observer_direction}})
            end
        end
    elseif evt[1] == "modem_message" then
        local message = evt[5]
        if evt[2] == peripheral.getName(modem) then
            wireless_modem.transmit(master_id, os.getComputerID(), message)
        elseif evt[2] == peripheral.getName(wireless_modem) then
            if message == "register" then
                wireless_modem.transmit(1, os.getComputerID(), {name = tostring(platform)})
            end
            --TODO: commands
        end
    end
end

while true do
    local status, err = pcall(main_loop)
    if err == "Terminated" then
        return
    end
    if not status then
        local err_str = type(err) == "string" and err or json.encode(err)
        wireless_modem.transmit(master_id, os.getComputerID(), {type="error", text=err_str})
    end
end