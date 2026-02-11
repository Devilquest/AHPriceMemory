-- Local references to constants
local addonName = AHPriceMemory.ADDON_NAME
local addonPrefix = AHPriceMemory.ADDON_PREFIX
local addonVersion = AHPriceMemory.ADDON_VERSION
local colors = AHPriceMemory.COLORS
local uiConstants = AHPriceMemory.UI_CONSTANTS
local strings = AHPriceMemory.STRINGS
local slashCommands = AHPriceMemory.SLASH_COMMANDS
local defaultSettings = AHPriceMemory.DEFAULT_SETTINGS

-- Initialize saved variables (account-wide and per-character)
AHPriceMemory_Data = AHPriceMemory_Data or {}
AHPriceMemory_CharData = AHPriceMemory_CharData or {}

-- Current item being auctioned
local currentItemID = nil
local currentStackSize = nil

-- Flag to prevent auto-fill right after creating auction
local justCreatedAuction = false


-- Helper function to get show info messages state
local function GetShowInfoMessages()
    -- If user has set a value, use it (even if it's false)
    if AHPriceMemory_CharData.showInfoMessages ~= nil then
        -- Convert old numeric values to boolean if needed
        if type(AHPriceMemory_CharData.showInfoMessages) == "number" then
            AHPriceMemory_CharData.showInfoMessages = (AHPriceMemory_CharData.showInfoMessages ~= 0)
        end
        return AHPriceMemory_CharData.showInfoMessages
    end
    
    -- No user data, use default
    return defaultSettings.SHOW_INFO_MESSAGES
end

-- Helper function to set show info messages state
local function SetShowInfoMessages(enabled)
    -- Ensure we're storing a boolean, not a number
    if type(enabled) == "number" then
        AHPriceMemory_CharData.showInfoMessages = (enabled ~= 0)
    else
        AHPriceMemory_CharData.showInfoMessages = (enabled == true)
    end
end

-- Helper function to get auto-fill enabled state
local function GetAutoFillEnabled()
    -- If user has set a value, use it (even if it's false)
    if AHPriceMemory_CharData.autoFillEnabled ~= nil then
        -- Convert old numeric values to boolean if needed
        if type(AHPriceMemory_CharData.autoFillEnabled) == "number" then
            AHPriceMemory_CharData.autoFillEnabled = (AHPriceMemory_CharData.autoFillEnabled ~= 0)
        end
        return AHPriceMemory_CharData.autoFillEnabled
    end
    
    -- No user data, use default
    return defaultSettings.AUTO_FILL_ENABLED
end

-- Helper function to set auto-fill enabled state
local function SetAutoFillEnabled(enabled)
    -- Ensure we're storing a boolean, not a number
    if type(enabled) == "number" then
        AHPriceMemory_CharData.autoFillEnabled = (enabled ~= 0)
    else
        AHPriceMemory_CharData.autoFillEnabled = (enabled == true)
    end
end

-- Helper function to count database statistics
local function GetDatabaseStats()
    local itemCount = 0
    local stackCount = 0
    
    if AHPriceMemory_Data then
        for itemID, itemData in pairs(AHPriceMemory_Data) do
            itemCount = itemCount + 1
            if itemData.quantities then
                for stackSize, _ in pairs(itemData.quantities) do
                    stackCount = stackCount + 1
                end
            end
        end
    end
    
    return itemCount, stackCount
end


-- Helper function to get stack size from auction slot
local function GetStackSize()
    local itemName, texture, count = GetAuctionSellItemInfo()
    if count and count > 0 then
        return count
    end
    return 1
end

-- Helper function to find item in bags by name
local function FindItemInBags(itemName)
    for bag = 0, 4 do
        local numSlots = GetContainerNumSlots(bag) or 0
        for slot = 1, numSlots do
            local link = GetContainerItemLink(bag, slot)
            if link then
                -- Extract item name directly from the link using string.find
                local _, _, linkItemName = string.find(link, "%[(.+)%]")
                if linkItemName and linkItemName == itemName then
                    return AHPriceMemory_UI.ExtractItemID(link)
                end
            end
        end
    end
    return nil
end

-- Function to capture itemID and stack size when item is placed in auction slot
local function CaptureItemID()
    -- Try to get item name from auction slot
    local itemName = GetAuctionSellItemInfo()
    
    -- Get stack size
    local stackSize = GetStackSize()
    
    -- Search for the item in bags by name
    local foundItemID = nil
    if itemName then
        foundItemID = FindItemInBags(itemName)
    end
    
    -- Store the found itemID and stack size
    if foundItemID then
        currentItemID = foundItemID
        currentStackSize = stackSize
    end
end

-- Function to fill auction prices
local function FillAuctionPrices()
    if not GetAutoFillEnabled() then
        return
    end
    
    -- Don't auto-fill if we just created an auction
    if justCreatedAuction then
        justCreatedAuction = false
        return
    end
   
    if not StartPrice or not BuyoutPrice then
        return
    end
    
    -- First, try to capture the itemID and stack size
    CaptureItemID()
    
    -- If we have saved prices for this specific item and stack size, use them
    if currentItemID and currentStackSize and AHPriceMemory_Data[currentItemID] then
        local itemData = AHPriceMemory_Data[currentItemID]
        
        if itemData.quantities and itemData.quantities[currentStackSize] then
            local savedBid = itemData.quantities[currentStackSize].bid
            local savedBuyout = itemData.quantities[currentStackSize].buyout
            
            if savedBid and savedBuyout then
                MoneyInputFrame_SetCopper(StartPrice, savedBid)
                MoneyInputFrame_SetCopper(BuyoutPrice, savedBuyout)
                if GetShowInfoMessages() then
                    local itemName = GetAuctionSellItemInfo()
                    DEFAULT_CHAT_FRAME:AddMessage("|c" .. colors.MAGE_BLUE .. "[" .. addonPrefix .. "]|r " .. strings.AUTO_FILLED_FOR .. " " .. (itemName or "item") .. " (x" .. currentStackSize .. "):\n  - " .. strings.BID_LABEL .. " " .. AHPriceMemory_UI.FormatMoney(savedBid) .. " | " .. strings.BUYOUT_LABEL .. " " .. AHPriceMemory_UI.FormatMoney(savedBuyout))
                end
                return
            end
        end
    end
    
    -- Item or stack size not in database, clear only the Buyout field (leave Bid untouched)
    MoneyInputFrame_ResetMoney(BuyoutPrice)
end

-- Helper function to normalize price values (nil or 0 are treated the same)
local function NormalizePrice(price)
    return price or 0
end

-- Function to capture current values before creating the auction
local function CaptureCurrentPrices()
    if not StartPrice or not BuyoutPrice then
        return
    end
    
    -- Get current values from the input fields
    local currentBid = MoneyInputFrame_GetCopper(StartPrice)
    local currentBuyout = MoneyInputFrame_GetCopper(BuyoutPrice)
    
    -- Save prices per item and stack size if we have valid data
    if currentItemID and currentStackSize and ((currentBid and currentBid > 0) or (currentBuyout and currentBuyout > 0)) then
        -- Initialize item data if it doesn't exist
        if not AHPriceMemory_Data[currentItemID] then
            AHPriceMemory_Data[currentItemID] = {
                itemName = nil,
                quantities = {}
            }
        end
        
        -- Initialize quantities table if it doesn't exist (for old data format migration)
        if not AHPriceMemory_Data[currentItemID].quantities then
            AHPriceMemory_Data[currentItemID].quantities = {}
        end
        
        -- Check if prices have changed for this stack size
        local existingData = AHPriceMemory_Data[currentItemID].quantities[currentStackSize]
        local oldBid = existingData and existingData.bid or nil
        local oldBuyout = existingData and existingData.buyout or nil
        
        -- Normalize values
        local newBid = NormalizePrice(currentBid)
        local newBuyout = NormalizePrice(currentBuyout)
        oldBid = NormalizePrice(oldBid)
        oldBuyout = NormalizePrice(oldBuyout)
        
        -- Only save if prices have changed
        if newBid ~= oldBid or newBuyout ~= oldBuyout then
            -- Get item name from cache
            local itemNameFromCache = GetItemInfo(currentItemID)
            if itemNameFromCache then
                AHPriceMemory_Data[currentItemID].itemName = itemNameFromCache
            end
            
            -- Initialize stack size data if it doesn't exist
            if not AHPriceMemory_Data[currentItemID].quantities[currentStackSize] then
                AHPriceMemory_Data[currentItemID].quantities[currentStackSize] = {}
            end
            
            -- Save bid and buyout for this stack size
            AHPriceMemory_Data[currentItemID].quantities[currentStackSize].bid = newBid
            AHPriceMemory_Data[currentItemID].quantities[currentStackSize].buyout = newBuyout
            
            if GetShowInfoMessages() then
                local itemNameDisplay = itemNameFromCache or (strings.ITEM_PREFIX .. currentItemID)
                local bidString = newBid > 0 and AHPriceMemory_UI.FormatMoney(newBid) or strings.NONE
                local buyoutString = newBuyout > 0 and AHPriceMemory_UI.FormatMoney(newBuyout) or strings.NONE
                DEFAULT_CHAT_FRAME:AddMessage("|c" .. colors.MAGE_BLUE .. "[" .. addonPrefix .. "]|r " .. strings.SAVED_PRICES_FOR .. " " .. itemNameDisplay .. " (x" .. currentStackSize .. "):\n  - " .. strings.BID_LABEL .. " " .. bidString .. " | " .. strings.BUYOUT_LABEL .. " " .. buyoutString)
            end
        end
    end
end

-- Frame to handle Auction House events
local auctionEventFrame = CreateFrame("Frame")
auctionEventFrame:RegisterEvent("NEW_AUCTION_UPDATE")
auctionEventFrame:RegisterEvent("AUCTION_HOUSE_CLOSED")
auctionEventFrame:RegisterEvent("ADDON_LOADED")

auctionEventFrame:SetScript("OnEvent", function()
    if event == "ADDON_LOADED" and arg1 == "AHPriceMemory" then
        -- Initialize saved variables if nil
        if not AHPriceMemory_Data then
            AHPriceMemory_Data = {}
        end
        if not AHPriceMemory_CharData then
            AHPriceMemory_CharData = {}
        end
        
        -- Get database statistics
        local itemCount, stackCount = GetDatabaseStats()
        
        -- Single line load message
        DEFAULT_CHAT_FRAME:AddMessage("|c" .. colors.MAGE_BLUE .. addonName .. "|r: |c" .. colors.GOLD .. "v" .. addonVersion .. "|r " .. strings.LOADED_WITH .. " |c" .. colors.COPPER .. itemCount .. "|r " .. strings.ITEMS .. " " .. strings.TYPE_FOR_INFO .. " |c" .. colors.GOLD .. slashCommands.PRIMARY .. "|r " .. strings.FOR_INFO)
        
    elseif event == "NEW_AUCTION_UPDATE" then
        -- Auto-fill prices when an item is placed for auction
        if GetAutoFillEnabled() then
            -- Small delay to allow the UI to update
            this.timer = 0
            this:SetScript("OnUpdate", function()
                this.timer = this.timer + arg1
                if this.timer >= uiConstants.AUTOFILL_DELAY then
                    FillAuctionPrices()
                    this:SetScript("OnUpdate", nil)
                end
            end)
        end
        
    elseif event == "AUCTION_HOUSE_CLOSED" then
        currentItemID = nil
        currentStackSize = nil
    end
end)

-- Hook to capture values when creating an auction
local originalStartAuction = StartAuction
StartAuction = function(...)
    -- Capture values before creating the auction
    CaptureCurrentPrices()
    
    -- Set flag to prevent auto-fill on the next NEW_AUCTION_UPDATE
    justCreatedAuction = true
    
    -- Call the original function
    local result = originalStartAuction(unpack(arg))
    
    -- Clear the price fields after creating the auction (leave them blank, not 0)
    if StartPrice and BuyoutPrice then
        -- Clear by resetting the edit boxes to empty
        MoneyInputFrame_ResetMoney(StartPrice)
        MoneyInputFrame_ResetMoney(BuyoutPrice)
    end
    
    return result
end

-- Slash commands
SLASH_AHPRICEMEMORY1 = slashCommands.PRIMARY
SLASH_AHPRICEMEMORY2 = slashCommands.SECONDARY
SlashCmdList["AHPRICEMEMORY"] = function(msg)
    if msg == slashCommands.SUBCOMMANDS.SHOW then
        AHPriceMemory_ShowWindow()
        return
    end
    
    -- Get database statistics
    local itemCount, stackCount = GetDatabaseStats()
    
    DEFAULT_CHAT_FRAME:AddMessage("|c" .. colors.MAGE_BLUE .. "[" .. addonPrefix .. "]|r " .. strings.INFO_LOADED .. " " .. "|c" .. colors.COPPER .. itemCount .. "|r " .. strings.INFO_ITEMS_WITH .. " ".. "|c" .. colors.COPPER .. stackCount .. "|r " .. strings.INFO_STACK_CONFIGS)
    DEFAULT_CHAT_FRAME:AddMessage("|c" .. colors.MAGE_BLUE .. "[" .. addonPrefix .. "]|r " .. strings.USE_COMMAND .. " |c" .. colors.GOLD .. slashCommands.PRIMARY .. " show|r " .. strings.TO_OPEN_WINDOW)
end

-- Helper function to create sort comparison function
local function CreateSortCompareFunction(primaryField, secondaryField)
    return function(a, b)
        -- Primary comparison
        if a[primaryField] == b[primaryField] then
            -- Secondary comparison if primary is equal
            return a[secondaryField] < b[secondaryField]
        end
        return a[primaryField] < b[primaryField]
    end
end

-- Function to get the auto-fill checkbox reference from the UI
function AHPriceMemory_GetAutoFillCheckbox()
    local window = _G["AHPM_DatabaseWindow"]
    if window then
        return window.autoFillCheckbox
    end
    return nil
end

-- Function to update checkbox state from external sources
function AHPriceMemory_UpdateAutoFillCheckbox()
    local checkbox = AHPriceMemory_GetAutoFillCheckbox()
    if checkbox then
        checkbox:SetChecked(GetAutoFillEnabled())
    end
end

-- Function to get auto-fill state (used by UI)
function AHPriceMemory_GetAutoFillState()
    return GetAutoFillEnabled()
end

-- Function to set auto-fill state (used by UI)
function AHPriceMemory_SetAutoFillState(enabled)
    SetAutoFillEnabled(enabled)
end

-- Function to get show messages state (used by UI)
function AHPriceMemory_GetShowMessagesState()
    return GetShowInfoMessages()
end

-- Function to set show messages state (used by UI)
function AHPriceMemory_SetShowMessagesState(enabled)
    SetShowInfoMessages(enabled)
end

-- Show window using shared library
function AHPriceMemory_ShowWindow()
    -- Flatten the data structure for the window
    local function GetFlattenedData()
        local flattenedData = {}
        
        for itemID, itemData in pairs(AHPriceMemory_Data) do
            if itemData.quantities then
                for stackSize, priceData in pairs(itemData.quantities) do
                    -- Create a unique key combining itemID and stackSize
                    local key = itemID .. "_" .. stackSize
                    local numericItemID = tonumber(itemID)
                    
                    flattenedData[key] = {
                        itemID = numericItemID,  -- Ensure itemID is a number
                        stackSize = stackSize,
                        bid = priceData.bid or 0,
                        buyout = priceData.buyout or 0,
                        itemName = itemData.itemName
                    }
                end
            end
        end
        
        return flattenedData
    end
    
    AHPriceMemory_UI.ShowWindow({
        windowName = "AHPM_DatabaseWindow",
        title = addonName .. strings.DATABASE_TITLE,
        data = GetFlattenedData(),
        showAutoFillCheckbox = true,
        autoFillEnabled = GetAutoFillEnabled(),
        showMessagesCheckbox = true,
        showMessagesEnabled = GetShowInfoMessages(),
        onAutoFillChanged = function(enabled)
            SetAutoFillEnabled(enabled)
            if GetShowInfoMessages() then
                local message = enabled and strings.AUTO_FILL_ENABLED or strings.AUTO_FILL_DISABLED
                DEFAULT_CHAT_FRAME:AddMessage("|c" .. colors.MAGE_BLUE .. "[" .. addonPrefix .. "]|r " .. message)
            end
        end,
        onShowMessagesChanged = function(enabled)
            SetShowInfoMessages(enabled)
            local message = enabled and strings.SHOW_MESSAGES_ENABLED or strings.SHOW_MESSAGES_DISABLED
            DEFAULT_CHAT_FRAME:AddMessage("|c" .. colors.MAGE_BLUE .. "[" .. addonPrefix .. "]|r " .. message)
        end,
        getItemData = function(key, rawData)
            return {
                itemID = tonumber(rawData.itemID),  -- Ensure itemID is a number
                stackSize = rawData.stackSize,
                bid = rawData.bid or 0,
                buyout = rawData.buyout or 0,
                itemName = rawData.itemName
            }
        end,
        formatPrice = function(itemData)
            return strings.BID_LABEL .. " " .. AHPriceMemory_UI.FormatMoney(itemData.bid) .. " | " .. strings.BUYOUT_LABEL .. " " .. AHPriceMemory_UI.FormatMoney(itemData.buyout)
        end,
        formatItemName = function(itemData, itemName, itemID)
            -- Format: ItemName (x5) [ID 2592]
            local displayName = itemName or (strings.ITEM_PREFIX .. itemID)
            return displayName .. " (x" .. itemData.stackSize .. ") [ID " .. itemID .. "]"
        end,
        onTooltip = function(tooltip, itemData)
            tooltip:AddLine(strings.SAVED_AUCTION_PRICES, 1, 1, 1)
            tooltip:AddLine(strings.STACK_SIZE .. " " .. itemData.stackSize, 1, 1, 1)
            if itemData.bid then
                tooltip:AddLine(strings.BID_LABEL .. " " .. AHPriceMemory_UI.FormatMoney(itemData.bid), 1, 1, 1)
            end
            if itemData.buyout then
                tooltip:AddLine(strings.BUYOUT_LABEL .. " " .. AHPriceMemory_UI.FormatMoney(itemData.buyout), 1, 1, 1)
            end
        end,
        sortByBuyout = CreateSortCompareFunction("buyout", "bid"),
        sortByBid = CreateSortCompareFunction("bid", "buyout"),
        itemTextWidth = 420,
        priceTextWidth = 250,
        refreshData = GetFlattenedData  -- Add function to refresh data
    })
end