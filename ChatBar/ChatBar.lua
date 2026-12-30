--------------------------------------------------------------------------
-- ChatBar.lua 
--------------------------------------------------------------------------
--[[
ChatBar

Author: AnduinLothar - karlkfi@yahoo.com
Graphics: Vynn, Zseton

-Button Bar for openning chat messages of each type.

Change Log:
v3.1 (yarko)
-Added larger buttons option to options menu
-Added channel blocking capability to channel buttons right-click menu
-"/w" is now removed if the user first clicks the whisper button then another button without entering a whisper
-toc to 30300
v3.0
-Added a fix for parsing the first character of a chinese channel (3 chars)
-Fixed battleground chat button not showing up (thanks 狂飙)
-Fixed Show Channel ID on Buttons not working
v2.9
-Fixed a channel bug
v2.8
-Added Chat Type Bindings
-Added Channel Bindings by Number
-Channel Bindings can be overridden to save by name
-Updated a lot of old code
-toc to 30200
v2.7
-Added Simplified Chinese Localization (thanks IceChen)
-Added new Squares skin (thanks Chianti/Кьянти)
-Added new skin dropdown (Solid, Glass, Squares)
v2.6
-Added Traditional Chinese Localization
-Fixed a bug with Russian Localization
v2.5
-toc to 30000
-Fixed Sea dep
v2.4
-Removed SeaPrint usage
-Made Chronos optional: Reorder Channels is disabled w/o Chronos installed.
-Added english TBC/WotLK capitol cities to the reorder management
(Best results if in a capitol city and in the LFG queue)
v2.3
-Added Russian Localization (thanks Старостин Алексей)
v2.2
-Added Alternate Artwork (thanks Zseton)
v2.1
-Added Spanish Localization (thanks NeKRoMaNT)
v2.0
-Added an option to Hide All Buttons
-Fixed menu not showing a list of hidden buttons
v1.9
-Fixed chat type openning for new editbox:SetAttribute syntax
v1.8
-Prepared for Lua 5.1
-Added embedded SeaPrint for printing (was already used, just not included)
v1.7
-Added Raid Warning (A) and Battleground (B) chat
v1.6
-Channel Reorder no longer requires Sky
-toc to 11200
v1.5
-Fixed saved variables issue with 1.11 not saving nils
-Fixed a nill bug with the right-click menu
v1.4
-Fixed a nil loading error
v1.3
-Fixed nil SetText errors
-Fixed channel 10 nil errors
-Added Channel Reorder (from ChannelManager) if you have Sky installed (uses many library functions)
v1.2
-VisibilityOptions AutoHide is now smarter and shows whenever ChatBar is sliding or being dragged or the cursor is over its menu
-Fixed Eclipse onload error
-Fixed Whisper abreviation
v1.1
-Addon Channels Hidden added GuildMap
-Text has been made Localizable
-Officer chat shows up if you CanEditOfficerNote()
-Buttons now correctly update when raid, party, and guild changes
-Hide Text now correctly says Show Text
-Fixed button for channel 8 to diplay and tooltip correctly
-Added Reset Position Option
-Added Options to hide the each button by chat type or channel name (hide from button menu, show from main sub menu)
-Added option to use Channel Numbers as text overlay
-Added VisibilityOptions, however autohide is a bit finicky atm.
v1.0
-Initial Release

]]--

--------------------------------------------------
-- Globals
--------------------------------------------------

CHAT_BAR_MAX_BUTTONS = 20;
CHAT_BAR_UPDATE_DELAY = 0.1;
CHAT_BAR_LARGEBUTTONSCALE = 1.3;
ChatBar_VerticalDisplay = false;
ChatBar_AlternateOrientation = false;
ChatBar_TextOnButtonDisplay = false;
ChatBar_ButtonFlashing = true;
ChatBar_BarBorder = true;
ChatBar_ButtonText = true;
ChatBar_TextChannelNumbers = false;
ChatBar_VerticalDisplay_Sliding = false;
ChatBar_AlternateDisplay_Sliding = false;
ChatBar_LargeButtons_Sliding = false;
ChatBar_HideSpecialChannels = true;
ChatBar_StoredStickies = { };
ChatBar_HiddenButtons = { };
ChatBar_AltArtDirs = { "SkinSolid", "SkinGlass", "SkinSquares" };
ChatBar_ChannelBindings = {};
ChatBar_ButtonScale = 1;
local orderedButtons;

--------------------------------------------------
-- Button Functions
--------------------------------------------------

local function channelKey(index, name)
	for i = 1, GetNumDisplayChannels() do
		local original, header, _, number = GetChannelDisplayInfo(i);
		if not header and number == index and original and original ~= "" then
			return original;
		end
	end
	return strmatch(name, "^(.-) %- ") or name;
end

local function resolveChannel(value)
	if not value then return; end
	local number, name = GetChannelName(value);
	if number and number > 0 and name then return number; end
	if type(value) == "string" then
		local match;
		for i = 1, 10 do
			number, name = GetChannelName(i);
			if number and number > 0 and name then
				if channelKey(number, name) == value then return number; end
				if ChatBar_GetFirstWord(name) == value then
					if match then return; end
					match = number;
				end
			end
		end
		return match;
	end
end

local drafts = {};
hooksecurefunc("ChatEdit_DeactivateChat", function(box)
	if box then drafts[box] = nil; end
end)

local function lastWhisper(sent)
	local target, kind;
	if sent then
		target, kind = ChatEdit_GetLastToldTarget();
	else
		target, kind = ChatEdit_GetLastTellTarget();
	end
	if target and target ~= "" then
		return target, kind == "BN_WHISPER" and kind or "WHISPER";
	end
end

function ChatBar_UseChatType(chatType, target)
	if not chatType then return; end
	local channelIndex = strmatch(chatType, "^CHANNEL(%d+)$");
	if channelIndex then chatType = "CHANNEL"; end
	if chatType == "BATTLEGROUND" then chatType = "INSTANCE_CHAT"; end
	if not ChatTypeInfo[chatType] then return; end
	if chatType == "CHANNEL" then
		target = resolveChannel(target or tonumber(channelIndex));
		if not target or not ChatTypeInfo["CHANNEL"..target] then return; end
	end

	local active = ChatEdit_GetActiveWindow();
	local box = active or ChatEdit_ChooseBoxForSend();
	if not box then return; end
	local text = (box.setText == 1 and box.text) or box:GetText() or "";
	local previous = box:GetAttribute("chatType");
	local whisper = chatType == "WHISPER" or chatType == "BN_WHISPER";
	if not active then
		drafts[box] = nil;
		ChatEdit_ActivateChat(box);
	end
	box.setText = 0;
	local saved = drafts[box];
	if not saved then
		saved = { WHISPER = {}, BN_WHISPER = {} };
		drafts[box] = saved;
	end
	local fromWhisper = previous == "WHISPER" or previous == "BN_WHISPER";
	if fromWhisper then
		local recipient = box:GetAttribute("tellTarget");
		if recipient and recipient ~= "" then
			saved[previous][recipient] = text ~= "" and text ~= "/w " and text or nil;
		end
	end
	if whisper then
		if not target then
			target, chatType = lastWhisper();
			if not target then target, chatType = lastWhisper(true); end
		end
		if not fromWhisper and saved.public == nil then
			saved.public = text ~= "/w " and text or "";
		end
		if not target or target == "" then
			if not fromWhisper then box:SetText("/w "); end
			return;
		end
		text = saved[chatType][target] or "";
		saved[chatType][target] = nil;
		if text ~= box:GetText() then box:SetText(""); end
		box:SetAttribute("tellTarget", target);
	else
		if fromWhisper or saved.public ~= nil then
			text = saved.public or "";
			saved.public = nil;
		end
		if chatType == "CHANNEL" then box:SetAttribute("channelTarget", target); end
	end
	box:SetAttribute("chatType", chatType);
	if text ~= box:GetText() then box:SetText(text); end
	ChatEdit_UpdateHeader(box);
end

function ChatBar_StandardButtonClick(self, button, target)
	if button == "RightButton" then
		ToggleDropDownMenu(1, self.ChatID, ChatBar_DropDown, self:GetName(), 10, 0);
	else
		local chatType = ChatBar_ChatTypes[self.ChatID].type;
		ChatBar_UseChatType(chatType, target);
	end
end

local function firstLetter(text)
	return strmatch(text, "^[%z\1-\127\194-\244][\128-\191]*") or "";
end

function ChatBar_ChannelShortText(index)
	local channelNum, channelName = GetChannelName(index);
	if channelNum and channelNum > 0 and channelName then
		if ChatBar_TextChannelNumbers then return channelNum; end
		local suffix = strmatch(channelName, "%((.-)%)");
		return firstLetter(channelName)..(suffix and firstLetter(suffix) or "");
	end
end

function ChatBar_ChannelText(index)
	local channelNum, channelName = GetChannelName(index);
	if channelNum and channelNum > 0 and channelName then
		return channelNum..") "..channelName;
	end
	return "";
end

function ChatBar_ChannelShow(index)
	local channelNum, channelName = GetChannelName(index);
	if channelNum and channelNum > 0 and channelName then
		if ChatBar_HideSpecialChannels then
			--Special Hidden Whisper Ignores
			if IsAddOnLoaded("Sky") then
				if string.len(channelName) >= 3 and string.sub(channelName,1,3) == "Sky" then
					--Hide Sky channels
					return;
				end
			elseif IsAddOnLoaded("CallToArms") and channelName == CTA_DEFAULT_RAID_CHANNEL then
				--Hide CallToArms channel
				return;
			elseif IsAddOnLoaded("CT_RaidAssist") and channelName == CT_RA_Channel then
				--Hide CT_RaidAssist channel
				return;
			elseif IsAddOnLoaded("GuildMap") and GuildMapConfig and channelName == GuildMapConfig.channel then
				--Hide GuildMap channel
				return;
			elseif channelName == "GlobalComm" then
				--Hide standard GlobalComm channel (Telepathy, AceComm)
				return;
			end
		end
		return not ChatBar_HiddenButtons[channelKey(channelNum, channelName)]
			and not ChatBar_HiddenButtons[ChatBar_GetFirstWord(channelName)];
	end
end

--------------------------------------------------
-- Button Info
--------------------------------------------------

ChatBar_ChatTypes = {
	{
		type = "SAY",
		shortText = function() return CHATBAR_SAY_ABRV; end,
		text = function() return CHAT_MSG_SAY; end,
		click = ChatBar_StandardButtonClick,
		blockable = true,
		show = function()
			return (not ChatBar_HiddenButtons[CHAT_MSG_SAY]);
		end
	},
	{
		type = "YELL",
		shortText = function() return CHATBAR_YELL_ABRV; end,
		text = function() return CHAT_MSG_YELL; end,
		click = ChatBar_StandardButtonClick,
		blockable = true,
		show = function()
			return (not ChatBar_HiddenButtons[CHAT_MSG_YELL]);
		end
	},
	{
		type = "PARTY",
		shortText = function() return CHATBAR_PARTY_ABRV; end,
		text = function() return CHAT_MSG_PARTY; end,
		click = ChatBar_StandardButtonClick,
		blockable = true,
		blockExtra = {"PARTY_LEADER"};
		show = function()
			return IsInGroup(LE_PARTY_CATEGORY_HOME) and not ChatBar_HiddenButtons[CHAT_MSG_PARTY];
		end
	},
	{
		type = "RAID",
		shortText = function() return CHATBAR_RAID_ABRV; end,
		text = function() return CHAT_MSG_RAID; end,
		click = ChatBar_StandardButtonClick,
		blockable = true,
		blockExtra = {"RAID_LEADER"};
		show = function()
			return IsInRaid(LE_PARTY_CATEGORY_HOME) and not ChatBar_HiddenButtons[CHAT_MSG_RAID];
		end
	},
	{
		type = "RAID_WARNING",
		shortText = function() return CHATBAR_RAID_WARNING_ABRV; end,
		text = function() return CHAT_MSG_RAID_WARNING; end,
		click = ChatBar_StandardButtonClick,
		show = function()
			return IsInRaid(LE_PARTY_CATEGORY_HOME) and not ChatBar_HiddenButtons[CHAT_MSG_RAID_WARNING]
				and (UnitIsGroupLeader("player", LE_PARTY_CATEGORY_HOME) or UnitIsGroupAssistant("player", LE_PARTY_CATEGORY_HOME));
		end
	},
	{
		type = "INSTANCE_CHAT",
		shortText = function() return CHATBAR_BATTLEGROUND_ABRV; end,
		text = function() return INSTANCE_CHAT or CHAT_MSG_BATTLEGROUND; end,
		click = ChatBar_StandardButtonClick,
		blockable = true,
		blockExtra = {"INSTANCE_CHAT_LEADER"};
		show = function()
			return IsInGroup(LE_PARTY_CATEGORY_INSTANCE) and not ChatBar_HiddenButtons[CHAT_MSG_BATTLEGROUND]
				and not ChatBar_HiddenButtons[INSTANCE_CHAT];
		end
	},
	{
		type = "GUILD",
		shortText = function() return CHATBAR_GUILD_ABRV; end,
		text = function() return CHAT_MSG_GUILD; end,
		click = ChatBar_StandardButtonClick,
		blockable = true,
		blockExtra = {"GUILD_ACHIEVEMENT"};
		show = function()
			return IsInGuild() and (not ChatBar_HiddenButtons[CHAT_MSG_GUILD]);
		end
	},
	{
		type = "OFFICER",
		shortText = function() return CHATBAR_OFFICER_ABRV; end,
		text = function() return CHAT_MSG_OFFICER; end,
		click = ChatBar_StandardButtonClick,
		blockable = true,
		show = function()
			return IsInGuild() and CanEditOfficerNote() and not ChatBar_HiddenButtons[CHAT_MSG_OFFICER];
		end
	},
	{
		type = "WHISPER",
		shortText = function() return CHATBAR_WHISPER_ABRV; end,
		text = function() return CHAT_MSG_WHISPER_INFORM; end,
		click = ChatBar_StandardButtonClick,
		show = function()
			return (not ChatBar_HiddenButtons[CHAT_MSG_WHISPER_INFORM]);
		end
	},
	{
		type = "EMOTE",
		shortText = function() return CHATBAR_EMOTE_ABRV; end,
		text = function() return CHAT_MSG_EMOTE; end,
		click = ChatBar_StandardButtonClick,
		blockable = true,
		show = function()
			return (not ChatBar_HiddenButtons[CHAT_MSG_EMOTE]);
		end
	},
	{
		type = "CHANNEL1",
		shortText = function() return ChatBar_ChannelShortText(1); end,
		text = function() return ChatBar_ChannelText(1); end,
		click = function(self, button) ChatBar_StandardButtonClick(self, button, 1); end,
		show = function() return ChatBar_ChannelShow(1); end
	},
	{
		type = "CHANNEL2",
		shortText = function() return ChatBar_ChannelShortText(2); end,
		text = function() return ChatBar_ChannelText(2); end,
		click = function(self, button) ChatBar_StandardButtonClick(self, button, 2); end,
		show = function() return ChatBar_ChannelShow(2); end
	},
	{
		type = "CHANNEL3",
		shortText = function() return ChatBar_ChannelShortText(3); end,
		text = function() return ChatBar_ChannelText(3); end,
		click = function(self, button) ChatBar_StandardButtonClick(self, button, 3); end,
		show = function() return ChatBar_ChannelShow(3); end
	},
	{
		type = "CHANNEL4",
		shortText = function() return ChatBar_ChannelShortText(4); end,
		text = function() return ChatBar_ChannelText(4); end,
		click = function(self, button) ChatBar_StandardButtonClick(self, button, 4); end,
		show = function() return ChatBar_ChannelShow(4); end
	},
	{
		type = "CHANNEL5",
		shortText = function() return ChatBar_ChannelShortText(5); end,
		text = function() return ChatBar_ChannelText(5); end,
		click = function(self, button) ChatBar_StandardButtonClick(self, button, 5); end,
		show = function() return ChatBar_ChannelShow(5); end
	},
	{
		type = "CHANNEL6",
		shortText = function() return ChatBar_ChannelShortText(6); end,
		text = function() return ChatBar_ChannelText(6); end,
		click = function(self, button) ChatBar_StandardButtonClick(self, button, 6); end,
		show = function() return ChatBar_ChannelShow(6); end
	},
	{
		type = "CHANNEL7",
		shortText = function() return ChatBar_ChannelShortText(7); end,
		text = function() return ChatBar_ChannelText(7); end,
		click = function(self, button) ChatBar_StandardButtonClick(self, button, 7); end,
		show = function() return ChatBar_ChannelShow(7); end
	},
	{
		type = "CHANNEL8",
		shortText = function() return ChatBar_ChannelShortText(8); end,
		text = function() return ChatBar_ChannelText(8); end,
		click = function(self, button) ChatBar_StandardButtonClick(self, button, 8); end,
		show = function() return ChatBar_ChannelShow(8); end
	},
	{
		type = "CHANNEL9",
		shortText = function() return ChatBar_ChannelShortText(9); end,
		text = function() return ChatBar_ChannelText(9); end,
		click = function(self, button) ChatBar_StandardButtonClick(self, button, 9); end,
		show = function() return ChatBar_ChannelShow(9); end
	},
	{
		type = "CHANNEL10",
		shortText = function() return ChatBar_ChannelShortText(10); end,
		text = function() return ChatBar_ChannelText(10); end,
		click = function(self, button) ChatBar_StandardButtonClick(self, button, 10); end,
		show = function() return ChatBar_ChannelShow(10); end
	}
	
};

ChatBar_BarTypes = {};

--------------------------------------------------
-- Frame Scripts
--------------------------------------------------

function ChatBar_OnLoad(self)
	self:RegisterEvent("UPDATE_CHAT_COLOR");
	self:RegisterEvent("CHAT_MSG_CHANNEL_NOTICE");
	self:RegisterEvent("GROUP_ROSTER_UPDATE");
	self:RegisterEvent("PARTY_LEADER_CHANGED");
	self:RegisterEvent("PLAYER_ENTERING_WORLD");
	self:RegisterEvent("PLAYER_GUILD_UPDATE");
	self:RegisterEvent("VARIABLES_LOADED");
	self:RegisterEvent("PLAYER_LOGIN");
	self:RegisterForDrag("LeftButton");
	self.count = 0;
	if (Eclipse) then
		--Register with VisibilityOptions
		Eclipse.registerForVisibility( {
			name = "ChatBarFrame";	--The name of the config, in this case also the name of the frame
			uiname = "ChatBar";	--This is the base name of this reg to display in the description and ui
			slashcom = { "chatbar", "cb" };	--These are the slash commands
			reqs = { var=ChatBar_ShowIf, val=true, show=true };
		}	);
	end
end

function ChatBar_ShowIf()
	return ChatBarFrame.isSliding or ChatBarFrame.isMoving or type(ChatBarFrame.count) == "number"
		or (UIDROPDOWNMENU_OPEN_MENU == ChatBar_DropDown and (DropDownList1:IsMouseOver() or (UIDROPDOWNMENU_MENU_LEVEL == 2 and DropDownList2:IsMouseOver())));
end

local function flashButton(kind)
	local index = ChatBar_BarTypes[kind];
	if not index then return; end
	local flash = _G["ChatBarFrameButton"..index.."Flash"];
	if not flash.pulse then
		local group = flash:CreateAnimationGroup();
		local fadeIn = group:CreateAnimation("Alpha");
		fadeIn:SetOrder(1);
		fadeIn:SetDuration(0.5);
		fadeIn:SetFromAlpha(0);
		fadeIn:SetToAlpha(1);
		local fadeOut = group:CreateAnimation("Alpha");
		fadeOut:SetOrder(2);
		fadeOut:SetDuration(0.5);
		fadeOut:SetFromAlpha(1);
		fadeOut:SetToAlpha(0);
		group:SetScript("OnFinished", function() flash:Hide(); end);
		flash.pulse = group;
	end
	flash.pulse:Stop();
	flash:Show();
	flash.pulse:Play();
end

function ChatBar_OnEvent(self, event, ...)
	if event == "UPDATE_CHAT_COLOR" or event == "CHAT_MSG_CHANNEL_NOTICE" or event == "GROUP_ROSTER_UPDATE"
	or event == "PARTY_LEADER_CHANGED" or event == "PLAYER_GUILD_UPDATE" or event == "PLAYER_ENTERING_WORLD" then
		self.count = 0;
	elseif event == "CHAT_MSG_CHANNEL" then
		local target = select(8, ...);
		if type(target) == "number" then flashButton("CHANNEL"..target); end
	elseif event == "VARIABLES_LOADED" then
		ChatBar_UpdateArt();
		ChatBar_UpdateButtonOrientation();
		ChatBar_UpdateButtonSizes();
		ChatBar_UpdateButtonFlashing();
		ChatBar_UpdateBarBorder();
		ChatBar_UpdateButtonText();
		ChatBar_UpdateChannelBindings();
	elseif event == "PLAYER_LOGIN" then
		self.applyStickies = true;
	else
		local kind = strsub(event, 10):gsub("_LEADER$", "");
		flashButton(kind == "BN_WHISPER" and "WHISPER" or kind);
	end
end

function ChatBar_ApplyStickies()
	if ChatBar_StoredStickies.INSTANCE_CHAT == nil then
		ChatBar_StoredStickies.INSTANCE_CHAT = ChatBar_StoredStickies.BATTLEGROUND;
	end
	for chatType, enabled in pairs(ChatBar_StoredStickies) do
		if ChatTypeInfo[chatType] then
			ChatTypeInfo[chatType].sticky = (enabled == 1 or enabled == true) and 1 or 0;
		end
	end
end

local slideDuration = 0.26;

function ChatBar_OnUpdate(self, elapsed)
	
	if (self.applyStickies) then
		self.applyStickies = nil;
		ChatBar_ApplyStickies();
	end
	
	if self.isSliding then
		self.slideTime = math.min(self.slideTime + elapsed, slideDuration);
		local t = self.slideTime / slideDuration;
		ChatBar_SetSize(self.startsize + (self.endsize - self.startsize) * t * t * (3 - 2 * t));
		if t == 1 then
			self.isSliding = nil;
			if self.endsize == 16 then
				if ChatBar_VerticalDisplay_Sliding then ChatBar_VerticalDisplay = not ChatBar_VerticalDisplay; end
				if ChatBar_AlternateDisplay_Sliding then ChatBar_AlternateOrientation = not ChatBar_AlternateOrientation; end
				if ChatBar_LargeButtons_Sliding then
					ChatBar_ButtonScale = ChatBar_ButtonScale == 1 and CHAT_BAR_LARGEBUTTONSCALE or 1;
					ChatBar_UpdateButtonSizes();
				end
				ChatBar_VerticalDisplay_Sliding, ChatBar_AlternateDisplay_Sliding, ChatBar_LargeButtons_Sliding = nil, nil, nil;
				ChatBar_UpdateButtonOrientation();
				ChatBar_UpdateOrientationPoint();
				ChatBar_UpdateButtons();
			else
				ChatBar_UpdateOrientationPoint(true);
			end
		end
		local frame, size = nil, ChatBar_GetSize();
		for i=1, CHAT_BAR_MAX_BUTTONS do
			frame = _G["ChatBarFrameButton".. i];
			if frame.ChatID and size >= i*(16*ChatBar_ButtonScale)+18 then
				frame:Show();
			else
				frame:Hide();
			end
		end
	elseif (self.count) then
		if (self.count > CHAT_BAR_UPDATE_DELAY) then
			self.count = nil;
			ChatBar_UpdateButtons();
		else
			self.count = self.count + elapsed;
		end
	end
	
end

function ChatBar_GetSize()
	if (ChatBar_VerticalDisplay) then
		return ChatBarFrame:GetHeight();
	else
		return ChatBarFrame:GetWidth();
	end
end

function ChatBar_SetSize(size)
	if (ChatBar_VerticalDisplay) then
		ChatBarFrame:SetHeight(size);
	else
		ChatBarFrame:SetWidth(size);
	end
end

function ChatBar_Button_OnLoad(self)
	self.Text = _G["ChatBarFrameButton".. self:GetID().."Text"];
	self.ChatID = self:GetID();

	_G[self:GetName().."Highlight"]:SetAlpha(.75);
	_G[self:GetName().."UpTex_Spec"]:SetAlpha(.75);
	_G[self:GetName().."UpTex_Shad"]:SetAlpha(.75);
	--_G[self:GetName().."DownTex_Spec"]:SetAlpha(1);
	_G[self:GetName().."DownTex_Shad"]:SetAlpha(1);
	
	self:SetFrameLevel(self:GetFrameLevel()+1);
	self:RegisterForClicks("LeftButtonDown", "RightButtonDown");
end

function ChatBar_Button_OnClick(self, button)
	local entry = ChatBar_ChatTypes[self.ChatID];
	if entry then entry.click(self, button); end
end

function ChatBar_Button_OnEnter(self)
	--local id = self:GetID();
	if (self.ChatID) then
		ChatBarFrameTooltip:SetOwner(self, "ANCHOR_TOPLEFT");
		ChatBarFrameTooltip:SetText(ChatBar_ChatTypes[self.ChatID].text());
	end
end

function ChatBar_Button_OnLeave(self)
	if (ChatBarFrameTooltip:IsOwned(self)) then
		ChatBarFrameTooltip:Hide();
	end
end

function ChatBar_OnMouseDown(self, button)
	if (button == "RightButton") then
		ToggleDropDownMenu(1, "ChatBarMenu", ChatBar_DropDown, "cursor");
	else
		local x, y = GetCursorPosition();
		local scale = self:GetEffectiveScale();
		self.xOffset = x / scale - self:GetLeft();
		self.yOffset = y / scale - self:GetBottom();
	end
end

function ChatBar_OnDragStart(self)
	if (not self.isSliding) then
		local x, y = GetCursorPosition();
		self:ClearAllPoints();
		local scale = self:GetEffectiveScale();
		self:SetPoint("BOTTOMLEFT", "UIParent", "BOTTOMLEFT", x / scale - self.xOffset, y / scale - self.yOffset);
		self:StartMoving();
		self.isMoving = true;
	end
end

function ChatBar_OnDragStop(self)
	self:StopMovingOrSizing();
	self.isMoving = false;
	ChatBar_UpdateOrientationPoint(true);
end

--------------------------------------------------
-- DropDown Menu
--------------------------------------------------

function ChatBar_DropDownOnLoad(self)
	UIDropDownMenu_Initialize(self, ChatBar_LoadDropDownMenu, "MENU");
end

function ChatBar_LoadDropDownMenu()
	if (not UIDROPDOWNMENU_MENU_VALUE) then
		return;
	end
	
	if (UIDROPDOWNMENU_MENU_VALUE == "ChatBarMenu") then
		ChatBar_CreateFrameMenu();
	elseif (UIDROPDOWNMENU_MENU_VALUE == "HiddenButtonsMenu") then
		ChatBar_CreateHiddenButtonsMenu();
	elseif (UIDROPDOWNMENU_MENU_VALUE == "AltArtMenu") then
		ChatBar_CreateAltArtMenu();
	elseif type(UIDROPDOWNMENU_MENU_VALUE) == "string" and strsub(UIDROPDOWNMENU_MENU_VALUE, 1, 7) == "CHANNEL" then
		ChatBar_CreateChannelBindingMenu();
	else
		ChatBar_CreateButtonMenu();
	end
	
end

function ChatBar_CreateFrameMenu()
	--Title
	local info = {};
	info.text = CHATBAR_MENU_MAIN_TITLE;
	info.notClickable = 1;
	info.isTitle = 1;
	UIDropDownMenu_AddButton(info, UIDROPDOWNMENU_MENU_LEVEL);
	
	--Large Buttons
	local info = {};
	info.text = CHATBAR_MENU_MAIN_LARGE;
	info.func = ChatBar_Toggle_LargeButtonsSlide;
	if (ChatBar_ButtonScale > 1) then
		info.checked = 1;
	end
	UIDropDownMenu_AddButton(info, UIDROPDOWNMENU_MENU_LEVEL);
	
	--Vertical
	local info = {};
	info.text = CHATBAR_MENU_MAIN_VERTICAL;
	info.func = ChatBar_Toggle_VerticalButtonOrientationSlide;
	if (ChatBar_VerticalDisplay) then
		info.checked = 1;
	end
	UIDropDownMenu_AddButton(info, UIDROPDOWNMENU_MENU_LEVEL);
	
	--Alt Button
	local info = {};
	info.text = CHATBAR_MENU_MAIN_REVERSE;
	info.func = ChatBar_Toggle_AlternateButtonOrientationSlide;
	if (ChatBar_AlternateOrientation) then
		info.checked = 1;
	end
	UIDropDownMenu_AddButton(info, UIDROPDOWNMENU_MENU_LEVEL);
	
	--Alt Art
	local info = {};
	info.text = CHATBAR_MENU_MAIN_ALTART;
	info.hasArrow = 1;
	info.value = "AltArtMenu";
	UIDropDownMenu_AddButton(info, UIDROPDOWNMENU_MENU_LEVEL);
	
	--Text On Buttons
	local info = {};
	info.text = CHATBAR_MENU_MAIN_TEXTONBUTTONS;
	info.func = ChatBar_Toggle_TextOrientation;
	info.keepShownOnClick = 1;
	if (ChatBar_TextOnButtonDisplay) then
		info.checked = 1;
	end
	UIDropDownMenu_AddButton(info, UIDROPDOWNMENU_MENU_LEVEL);
	
	--Show Button Text
	local info = {};
	info.text = CHATBAR_MENU_MAIN_SHOWTEXT;
	info.func = ChatBar_Toggle_ButtonText;
	info.keepShownOnClick = 1;
	if (ChatBar_ButtonText) then
		info.checked = 1;
	end
	UIDropDownMenu_AddButton(info, UIDROPDOWNMENU_MENU_LEVEL);
	
	--Use Channel ID on Buttons
	local info = {};
	info.text = CHATBAR_MENU_MAIN_CHANNELID;
	info.func = ChatBar_Toggle_TextChannelNumbers;
	info.keepShownOnClick = 1;
	if (ChatBar_TextChannelNumbers) then
		info.checked = 1;
	end
	UIDropDownMenu_AddButton(info, UIDROPDOWNMENU_MENU_LEVEL);
	
	--Button Flashing
	local info = {};
	info.text = CHATBAR_MENU_MAIN_BUTTONFLASHING;
	info.func = ChatBar_Toggle_ButtonFlashing;
	info.keepShownOnClick = 1;
	if (ChatBar_ButtonFlashing) then
		info.checked = 1;
	end
	UIDropDownMenu_AddButton(info, UIDROPDOWNMENU_MENU_LEVEL);

	--Bar Border
	local info = {};
	info.text = CHATBAR_MENU_MAIN_BARBORDER;
	info.func = ChatBar_Toggle_BarBorder;
	info.keepShownOnClick = 1;
	if (ChatBar_BarBorder) then
		info.checked = 1;
	end
	UIDropDownMenu_AddButton(info, UIDROPDOWNMENU_MENU_LEVEL);
	
	--Hide Special
	local info = {};
	info.text = CHATBAR_MENU_MAIN_ADDONCHANNELS;
	info.func = ChatBar_Toggle_HideSpecialChannels;
	if (ChatBar_HideSpecialChannels) then
		info.checked = 1;
	end
	UIDropDownMenu_AddButton(info, UIDROPDOWNMENU_MENU_LEVEL);
	
	--Hide All
	local info = {};
	info.text = CHATBAR_MENU_MAIN_HIDEALL;
	info.func = ChatBar_Toggle_HideAllButtons;
	if (ChatBar_HideAllButtons) then
		info.checked = 1;
	end
	UIDropDownMenu_AddButton(info, UIDROPDOWNMENU_MENU_LEVEL);
	
	local size = 0;
	for _, v in pairs(ChatBar_HiddenButtons) do
		if (v) then
			size = size+1
		end
	end
	if (size > 0) then
		--Show Hidden Buttons
		local info = {};
		info.text = CHATBAR_MENU_MAIN_HIDDENBUTTONS;
		info.hasArrow = 1;
		info.func = nil;
		info.value = "HiddenButtonsMenu";
		UIDropDownMenu_AddButton(info, UIDROPDOWNMENU_MENU_LEVEL);
	end
	
	--Reset Position
	local info = {};
	info.text = CHATBAR_MENU_MAIN_RESET;
	info.func = ChatBar_Reset;
	if (not ChatBarFrame:IsUserPlaced()) then
		info.checked = 1;
	end
	UIDropDownMenu_AddButton(info, UIDROPDOWNMENU_MENU_LEVEL);
	
	--Reorder Channels
	local info = {};
	info.text = CHATBAR_MENU_MAIN_REORDER;
	info.checked = ChatBar_SortChannelButtons;
	info.func = ChatBar_ReorderChannels;
	UIDropDownMenu_AddButton(info, UIDROPDOWNMENU_MENU_LEVEL);
end

function ChatBar_CreateHiddenButtonsMenu()
	for k,v in pairs(ChatBar_HiddenButtons) do
		--Show Button
		local info = {};
		info.text = format(CHATBAR_MENU_SHOW_BUTTON, k);
		local ctype = k;
		info.func = function() ChatBar_HiddenButtons[ctype]=nil ChatBarFrame.count = 0; end;
		info.notCheckable = 1;
		UIDropDownMenu_AddButton(info, UIDROPDOWNMENU_MENU_LEVEL);
	end
end

function ChatBar_CreateAltArtMenu()
	for k,v in pairs(ChatBar_AltArtDirs) do
		--Show Button
		local info = {};
		info.text = _G["CHATBAR_SKIN"..k];
		local skinIndex = k;
		info.func = function() ChatBar_AltArt=skinIndex; ChatBar_UpdateArt(); end;
		if (ChatBar_AltArt == k) then
			info.checked = 1;
		end
		UIDropDownMenu_AddButton(info, UIDROPDOWNMENU_MENU_LEVEL);
	end
end

function ChatBar_CreateButtonMenu()
	local entry = ChatBar_ChatTypes[UIDROPDOWNMENU_MENU_VALUE];
	if not entry or not entry.show() then return; end
	local buttonHeader = entry.type;
	
	--Title
	local info = {};
	info.text = ChatBar_ChatTypes[UIDROPDOWNMENU_MENU_VALUE].text();
	info.notClickable = 1;
	info.isTitle = 1;
	UIDropDownMenu_AddButton(info, UIDROPDOWNMENU_MENU_LEVEL);
	
	local chatType, channelIndex = string.gmatch(buttonHeader, "([^%d]*)([%d]+)$")();
	
	if channelIndex then
		local channelNum, channelName = GetChannelName(tonumber(channelIndex));
		if not channelNum or channelNum == 0 or not channelName then return; end
		local channelShortName = channelKey(channelNum, channelName);
		
		--Block
		local info = {};
		info.text = format(CHATBAR_MENU_CHANNEL_BLOCK, channelShortName);
		info.arg1 = channelShortName;
		info.func = function(self, channel, arg2, checked) ChatBar_ToggleChatChannel(checked, channel) end;
		info.checked = not ChatBar_IsListeningForChannel(channelShortName);
		UIDropDownMenu_AddButton(info, UIDROPDOWNMENU_MENU_LEVEL);
		
		--Leave
		local info = {};
		info.text = CHATBAR_MENU_CHANNEL_LEAVE;
		info.func = function()
			if resolveChannel(channelShortName) == channelNum then LeaveChannelByName(channelNum); end
		end;
		UIDropDownMenu_AddButton(info, UIDROPDOWNMENU_MENU_LEVEL);

		--Channel User List
		local info = {};
		info.text = CHATBAR_MENU_CHANNEL_LIST;
		info.func = function()
			if resolveChannel(channelShortName) == channelNum then ListChannelByName(channelNum); end
		end;
		UIDropDownMenu_AddButton(info, UIDROPDOWNMENU_MENU_LEVEL);
		
		--Hide Button
		local info = {};
		info.text = format(CHATBAR_MENU_HIDE_BUTTON, channelShortName);
		info.func = function() ChatBar_HiddenButtons[channelShortName]=true; ChatBarFrame.count = 0; end;
		UIDropDownMenu_AddButton(info, UIDROPDOWNMENU_MENU_LEVEL);
	else
		local localizedChatType = ChatBar_ChatTypes[UIDROPDOWNMENU_MENU_VALUE].text()

		--Block
		if ChatBar_ChatTypes[UIDROPDOWNMENU_MENU_VALUE].blockable then
			local info = {};
			info.text = format(CHATBAR_MENU_CHANNEL_BLOCK, localizedChatType);
			info.arg1 = UIDROPDOWNMENU_MENU_VALUE;
			info.func = function(self, chatTypeIndex, arg2, checked) ChatBar_ToggleChatMessageGroup(checked, chatTypeIndex) end;
			info.checked = not ChatBar_IsListeningForChatType(ChatBar_ChatTypes[UIDROPDOWNMENU_MENU_VALUE].chatGroup or buttonHeader);
			UIDropDownMenu_AddButton(info, UIDROPDOWNMENU_MENU_LEVEL);
		end
		
		--Hide Button
		local info = {};
		info.text = format(CHATBAR_MENU_HIDE_BUTTON, localizedChatType);
		info.func = function() ChatBar_HiddenButtons[localizedChatType]=true; ChatBarFrame.count = 0; end;
		UIDropDownMenu_AddButton(info, UIDROPDOWNMENU_MENU_LEVEL);
	end
	
	if buttonHeader == "WHISPER" then
		
		--Reply
		local info = {};
		info.text = CHATBAR_MENU_WHISPER_REPLY;
		info.func = function()
			local target, kind = lastWhisper();
			if target then ChatBar_UseChatType(kind, target); end
		end;
		if not lastWhisper() then
			info.disabled = 1;
		end
		UIDropDownMenu_AddButton(info, UIDROPDOWNMENU_MENU_LEVEL);
		
		--Retell
		local info = {};
		info.text = CHATBAR_MENU_WHISPER_RETELL;
		info.func = function()
			local target, kind = lastWhisper(true);
			if target then ChatBar_UseChatType(kind, target); end
		end;
		if not lastWhisper(true) then
			info.disabled = 1;
		end
		UIDropDownMenu_AddButton(info, UIDROPDOWNMENU_MENU_LEVEL);
	end
	
	if channelIndex then
		local info = {};
		info.text = CHATBAR_MENU_BINDING;
		info.hasArrow = 1;
		info.value = buttonHeader;
		UIDropDownMenu_AddButton(info, UIDROPDOWNMENU_MENU_LEVEL);
	end
	
	--Sticky
	local info = {};
	if chatType then
		info.text = CHATBAR_MENU_CHANNEL_STICKY;
	else
		info.text = CHATBAR_MENU_STICKY;
		chatType = buttonHeader;
	end
	local settings = ChatTypeInfo[chatType];
	if settings then
		info.func = function()
			settings.sticky = settings.sticky == 1 and 0 or 1;
			ChatBar_StoredStickies[chatType] = settings.sticky;
		end;
		info.checked = settings.sticky == 1;
	else
		info.disabled = 1;
	end
	UIDropDownMenu_AddButton(info, UIDROPDOWNMENU_MENU_LEVEL);

end

function ChatBar_ReplaceChannelBinding(index, newTarget)
	if newTarget then
		for i=1, 10 do
			if ChatBar_ChannelBindings[i] == newTarget then
				ChatBar_ChannelBindings[i] = nil;
				_G["BINDING_NAME_CHATBAR_CHANNEL"..i] = format(BINDING_NAME_CHATBAR_CHANNEL_FORMAT, i)
			end
		end
	end
	if index then
		ChatBar_ChannelBindings[index] = newTarget;
		_G["BINDING_NAME_CHATBAR_CHANNEL"..index] = format(BINDING_NAME_CHATBAR_CHANNEL_FORMAT, newTarget or index)
	end
end

function ChatBar_CreateChannelBindingMenu()
	local buttonHeader = UIDROPDOWNMENU_MENU_VALUE;
	local chatType, channelIndex = string.gmatch(buttonHeader, "([^%d]*)([%d]+)$")();
	if not channelIndex then return; end
	local channelNum, channelName = GetChannelName(tonumber(channelIndex));
	if not channelNum or channelNum == 0 or not channelName then return; end
	local channelShortName = channelKey(channelNum, channelName);
	
	--Title
	local info = {};
	info.text = CHATBAR_MENU_BINDING_TITLE;
	info.notClickable = 1;
	info.isTitle = 1;
	UIDropDownMenu_AddButton(info, UIDROPDOWNMENU_MENU_LEVEL);
	
	--None
	local info = {};
	info.text = CHATBAR_MENU_NONE;
	info.func = function() ChatBar_ReplaceChannelBinding(nil, channelShortName) end;
	info.checked = 1;
	for i=1, 10 do
		if ChatBar_ChannelBindings[i] == channelShortName then
			info.checked = nil;
			break;
		end
	end
	UIDropDownMenu_AddButton(info, UIDROPDOWNMENU_MENU_LEVEL);

	for i=1, 10 do
		local info = {};
		info.text = _G["BINDING_NAME_CHATBAR_CHANNEL"..i];
		local channelIndex = i;
		info.func = function() ChatBar_ReplaceChannelBinding(channelIndex, channelShortName) end;
		if ChatBar_ChannelBindings[i] == channelShortName then
			info.checked = 1;
		end
		UIDropDownMenu_AddButton(info, UIDROPDOWNMENU_MENU_LEVEL);
	end
end

--------------------------------------------------
-- Blocking Functions
--------------------------------------------------

local function print(text)
	local color = ChatTypeInfo["SYSTEM"]
	local frame = SELECTED_CHAT_FRAME or DEFAULT_CHAT_FRAME
	frame:AddMessage(text, color.r, color.g, color.b)
end

function ChatBar_IsListeningForChatType(chatType)
	local frame = SELECTED_CHAT_FRAME or DEFAULT_CHAT_FRAME
	local messageTypeList = frame.messageTypeList;
	if ( messageTypeList ) then
		for index, value in pairs(messageTypeList) do
			if ( value == chatType ) then
				return true;
			end
		end
		
		local entry = ChatBar_ChatTypes[UIDROPDOWNMENU_MENU_VALUE];
		local blockExtra = entry and entry.blockExtra;
		if (blockExtra) then
			for i, v in ipairs(blockExtra) do
				for index, value in pairs(messageTypeList) do
					if ( value == v ) then
						return true;
					end
				end
			end
		end
	end
	return false;
end

function ChatBar_IsListeningForChannel(channel)
	local frame = SELECTED_CHAT_FRAME or DEFAULT_CHAT_FRAME
	local channelList = frame.channelList;
	local zoneChannelList = frame.zoneChannelList;
	if ( channelList ) then
		for index, value in pairs(channelList) do
			if ( value == channel ) then
				return true;
			end
		end
	end
	if ( zoneChannelList ) then
		for index, value in pairs(zoneChannelList) do
			if ( value == channel ) then
				return true;
			end
		end
	end
	return false;
end

function ChatBar_ToggleChatMessageGroup(checked, chatTypeIndex)
	local frame = SELECTED_CHAT_FRAME or DEFAULT_CHAT_FRAME
	local chatType = (ChatBar_ChatTypes[chatTypeIndex].chatGroup or ChatBar_ChatTypes[chatTypeIndex].type);
	local channelName = ChatBar_ChatTypes[chatTypeIndex].text();
	if ( checked ) then
		ChatFrame_AddMessageGroup(frame, chatType);
		print(format(CHATBAR_UNBLOCKED, channelName));
	else
		ChatFrame_RemoveMessageGroup(frame, chatType);
		print(format(CHATBAR_BLOCKED, channelName));
	end
		
	local blockExtra = ChatBar_ChatTypes[chatTypeIndex].blockExtra;
	if (blockExtra) then
		for i, v in ipairs(blockExtra) do
			if ( checked ) then
				ChatFrame_AddMessageGroup(frame, v);
			else
				ChatFrame_RemoveMessageGroup(frame, v);
			end
		end
	end
end

function ChatBar_ToggleChatChannel(checked, channel)
	local frame = SELECTED_CHAT_FRAME or DEFAULT_CHAT_FRAME
	if ( checked ) then
		ChatFrame_AddChannel(frame, channel);
		print(format(CHATBAR_UNBLOCKED, channel));
	else
		ChatFrame_RemoveChannel(frame, channel);
		print(format(CHATBAR_BLOCKED, channel));
	end
end

--------------------------------------------------
-- Update Functions
--------------------------------------------------

function ChatBar_UpdateButtons()
	
	ChatBar_BarTypes = {};
	local buttonIndex = 1;
	if not ChatBar_HideAllButtons then
		for _, i in ipairs(orderedButtons()) do
			if buttonIndex > CHAT_BAR_MAX_BUTTONS then break; end
			if ChatTypeInfo[ChatBar_ChatTypes[i].type] and ChatBar_ChatTypes[i].show() then
				local info = ChatTypeInfo[ChatBar_ChatTypes[i].type];
				ChatBar_BarTypes[ChatBar_ChatTypes[i].type] = buttonIndex;
				_G["ChatBarFrameButton".. buttonIndex.."Highlight"]:SetVertexColor(info.r, info.g, info.b);
				_G["ChatBarFrameButton".. buttonIndex.."Flash"]:SetVertexColor(info.r, info.g, info.b);
				_G["ChatBarFrameButton".. buttonIndex.."Center"]:SetVertexColor(info.r, info.g, info.b);
				_G["ChatBarFrameButton".. buttonIndex.."Text"]:SetText(ChatBar_ChatTypes[i].shortText());
				local button = _G["ChatBarFrameButton"..buttonIndex];
				if button.ChatID ~= i then
					local flash = _G[button:GetName().."Flash"];
					if flash.pulse then flash.pulse:Stop(); flash:Hide(); end
				end
				button.ChatID = i;
				--_G["ChatBarFrameButton".. buttonIndex]:Show();
				buttonIndex = buttonIndex+1;
			end
		end
	end
	local size = (buttonIndex-1)*(16*ChatBar_ButtonScale)+20;
	if ChatBar_VerticalDisplay then
		ChatBarFrame:SetWidth(16);
		if ChatBarFrame:GetTop() then
			ChatBar_StartSlidingTo(size);
		else
			ChatBarFrame:SetHeight(size);
		end
	else
		ChatBarFrame:SetHeight(16);
		if ChatBarFrame:GetRight() then
			ChatBar_StartSlidingTo(size);
		else
			ChatBarFrame:SetWidth(size);
		end
	end
	while buttonIndex <= CHAT_BAR_MAX_BUTTONS do
		local button = _G["ChatBarFrameButton"..buttonIndex];
		button.ChatID = nil;
		button:Hide();
		buttonIndex = buttonIndex+1;
	end

end

function ChatBar_StartSlidingTo(size)
	if ChatBarFrame.isSliding and ChatBarFrame.endsize == 16 then return; end
	ChatBarFrame.startsize = ChatBar_GetSize();
	ChatBarFrame.slideTime = 0;
	ChatBarFrame.endsize = size;
	ChatBarFrame.isSliding = true;
end

function ChatBar_UpdateButtonSizes()
	for i = 1, CHAT_BAR_MAX_BUTTONS do
		_G["ChatBarFrameButton"..i]:SetScale(ChatBar_ButtonScale);
	end
end

function ChatBar_UpdateButtonOrientation()
	local button = ChatBarFrameButton1;
	button:ClearAllPoints();
	button.Text:ClearAllPoints();
	if ChatBar_VerticalDisplay then
		if ChatBar_AlternateOrientation then
			button:SetPoint("TOP", "ChatBarFrame", "TOP", 0, (-10/ChatBar_ButtonScale));
		else
			button:SetPoint("BOTTOM", "ChatBarFrame", "BOTTOM", 0, (10/ChatBar_ButtonScale));
		end
		if (ChatBar_TextOnButtonDisplay) then
			button.Text:SetPoint("CENTER", button);
		else
			button.Text:SetPoint("RIGHT", button, "LEFT", 0, 0);
		end
	else
		if ChatBar_AlternateOrientation then
			button:SetPoint("RIGHT", "ChatBarFrame", "RIGHT", (-10/ChatBar_ButtonScale), 0);
		else
			button:SetPoint("LEFT", "ChatBarFrame", "LEFT", (10/ChatBar_ButtonScale), 0);
		end
		if ChatBar_TextOnButtonDisplay then
			button.Text:SetPoint("CENTER", button);
		else
			button.Text:SetPoint("BOTTOM", button, "TOP");
		end
	end
	for i=2, CHAT_BAR_MAX_BUTTONS do
		button = _G["ChatBarFrameButton"..i];
		button:ClearAllPoints();
		button.Text:ClearAllPoints();
		if ChatBar_VerticalDisplay then
			if ChatBar_AlternateOrientation then
				button:SetPoint("TOP", "ChatBarFrameButton"..(i-1), "BOTTOM");
			else
				button:SetPoint("BOTTOM", "ChatBarFrameButton"..(i-1), "TOP");
			end
			if ChatBar_TextOnButtonDisplay then
				button.Text:SetPoint("CENTER", button);
			else
				button.Text:SetPoint("RIGHT", button, "LEFT");
			end
		else
			if ChatBar_AlternateOrientation then
				button:SetPoint("RIGHT", "ChatBarFrameButton"..(i-1), "LEFT");
			else
				button:SetPoint("LEFT", "ChatBarFrameButton"..(i-1), "RIGHT");
			end
			if ChatBar_TextOnButtonDisplay then
				button.Text:SetPoint("CENTER", button);
			else
				button.Text:SetPoint("BOTTOM", button, "TOP");
			end
		end
	end
end

local flashingEvents = {
	"SAY", "YELL", "PARTY", "PARTY_LEADER", "RAID", "RAID_LEADER", "RAID_WARNING",
	"INSTANCE_CHAT", "INSTANCE_CHAT_LEADER", "GUILD", "OFFICER", "WHISPER", "BN_WHISPER", "EMOTE", "CHANNEL"
};

function ChatBar_UpdateButtonFlashing()
	for _, kind in ipairs(flashingEvents) do
		if ChatBar_ButtonFlashing then
			ChatBarFrame:RegisterEvent("CHAT_MSG_"..kind);
		else
			ChatBarFrame:UnregisterEvent("CHAT_MSG_"..kind);
		end
	end
end

function ChatBar_UpdateBarBorder()
	if ChatBar_BarBorder then
		ChatBarFrameBackground:Show();
	else
		ChatBarFrameBackground:Hide();
	end
end

function ChatBar_Reset()
	ChatBarFrame:ClearAllPoints();
	ChatBarFrame:SetPoint("BOTTOMLEFT", "ChatFrame1", "TOPLEFT", 0, 34);
	ChatBarFrame:SetUserPlaced(0);
end

function ChatBar_UpdateArt()
	if type(ChatBar_AltArt) == "boolean" or ChatBar_AltArt == nil or not ChatBar_AltArtDirs[ChatBar_AltArt] then
		ChatBar_AltArt = 1;
	end
	local dir = ChatBar_AltArtDirs[ChatBar_AltArt]
	
	for i=1, 20 do
		_G["ChatBarFrameButton"..i.."UpTex_Spec"]:SetTexture("Interface\\AddOns\\ChatBar\\"..dir.."\\ChanButton_Up_Spec");
		_G["ChatBarFrameButton"..i.."DownTex_Spec"]:SetTexture("Interface\\AddOns\\ChatBar\\"..dir.."\\ChanButton_Down_Spec");
		_G["ChatBarFrameButton"..i.."Flash"]:SetTexture("Interface\\AddOns\\ChatBar\\"..dir.."\\ChanButton_Glow_Alpha");
		
		_G["ChatBarFrameButton"..i.."Center"]:SetTexture("Interface\\AddOns\\ChatBar\\"..dir.."\\ChanButton_Center");
		_G["ChatBarFrameButton"..i.."Background"]:SetTexture("Interface\\AddOns\\ChatBar\\"..dir.."\\ChanButton_BG");
		
		_G["ChatBarFrameButton"..i.."UpTex_Shad"]:SetTexture("Interface\\AddOns\\ChatBar\\"..dir.."\\ChanButton_Up_Shad");
		_G["ChatBarFrameButton"..i.."DownTex_Shad"]:SetTexture("Interface\\AddOns\\ChatBar\\"..dir.."\\ChanButton_Down_Shad");
		_G["ChatBarFrameButton"..i.."Highlight"]:SetTexture("Interface\\AddOns\\ChatBar\\"..dir.."\\ChanButton_Glow_Alpha");
	end
	
	ChatBarFrameBackground:SetBackdrop({
		edgeFile = "Interface\\AddOns\\ChatBar\\"..dir.."\\ChatBarBorder";
		bgFile = "Interface\\AddOns\\ChatBar\\"..dir.."\\BlackBg";
		tile = true, tileSize = 8, edgeSize = 8;
		insets = { left = 8, right = 8, top = 8, bottom = 8 };
	});
end

--------------------------------------------------
-- Configuration Functions
--------------------------------------------------

function ChatBar_Toggle_LargeButtonsSlide()
	if not ChatBarFrame.isMoving then
		ChatBar_LargeButtons_Sliding = not ChatBar_LargeButtons_Sliding;
		ChatBar_StartSlidingTo(16);
	end
end

function ChatBar_Toggle_VerticalButtonOrientationSlide()
	if not ChatBarFrame.isMoving then
		ChatBar_VerticalDisplay_Sliding = not ChatBar_VerticalDisplay_Sliding;
		ChatBar_StartSlidingTo(16);
	end
end

function ChatBar_Toggle_AlternateButtonOrientationSlide()
	if not ChatBarFrame.isMoving then
		ChatBar_AlternateDisplay_Sliding = not ChatBar_AlternateDisplay_Sliding;
		ChatBar_StartSlidingTo(16);
	end
end

function ChatBar_Toggle_LargeButtons()
	ChatBar_ButtonScale = (ChatBar_ButtonScale == 1 and CHAT_BAR_LARGEBUTTONSCALE) or 1;
	ChatBar_UpdateButtonSizes();
	ChatBar_UpdateButtonOrientation();
	ChatBar_UpdateButtons();
end

function ChatBar_Toggle_VerticalButtonOrientation()
	ChatBar_VerticalDisplay = not ChatBar_VerticalDisplay;
	--ChatBar_UpdateOrientationPoint();
	ChatBar_UpdateButtonOrientation();
	ChatBar_UpdateButtons();
end

function ChatBar_UpdateOrientationPoint(expanded)
	local x, y;
	if ChatBarFrame:IsUserPlaced() then
		if expanded then
			if ChatBar_AlternateOrientation then
				x = ChatBarFrame:GetRight();
				y = ChatBarFrame:GetTop();
				ChatBarFrame:ClearAllPoints();
				ChatBarFrame:SetPoint("TOPRIGHT", "UIParent", "BOTTOMLEFT", x, y);
			else
				x = ChatBarFrame:GetLeft();
				y = ChatBarFrame:GetBottom();
				ChatBarFrame:ClearAllPoints();
				ChatBarFrame:SetPoint("BOTTOMLEFT", "UIParent", "BOTTOMLEFT", x, y);
			end
		else
			if ChatBar_AlternateOrientation then
				x = ChatBarFrame:GetLeft()+16;
				y = ChatBarFrame:GetBottom()+16;
				ChatBarFrame:ClearAllPoints();
				ChatBarFrame:SetPoint("TOPRIGHT", "UIParent", "BOTTOMLEFT", x, y);
			else
				x = ChatBarFrame:GetRight()-16;
				y = ChatBarFrame:GetTop()-16;
				ChatBarFrame:ClearAllPoints();
				ChatBarFrame:SetPoint("BOTTOMLEFT", "UIParent", "BOTTOMLEFT", x, y);
			end
		end
	else
		ChatBarFrame:ClearAllPoints();
		ChatBarFrame:SetPoint("BOTTOMLEFT", "ChatFrame1", "TOPLEFT", 0, 34);
	end
end

function ChatBar_Toggle_AlternateButtonOrientation()
	ChatBar_AlternateOrientation = not ChatBar_AlternateOrientation;
	--ChatBar_UpdateOrientationPoint();
	ChatBar_UpdateButtonOrientation();
	ChatBar_UpdateButtons();
end

function ChatBar_Toggle_TextOrientation()
	ChatBar_TextOnButtonDisplay = not ChatBar_TextOnButtonDisplay;
	ChatBar_UpdateButtonOrientation();
end

function ChatBar_Toggle_ButtonFlashing()
	ChatBar_ButtonFlashing = not ChatBar_ButtonFlashing;
	ChatBar_UpdateButtonFlashing();
end

function ChatBar_Toggle_BarBorder()
	ChatBar_BarBorder = not ChatBar_BarBorder;
	ChatBar_UpdateBarBorder();
end

function ChatBar_Toggle_HideSpecialChannels()
	ChatBar_HideSpecialChannels = not ChatBar_HideSpecialChannels;
	ChatBar_UpdateButtons();
end

function ChatBar_Toggle_HideAllButtons()
	ChatBar_HideAllButtons = not ChatBar_HideAllButtons
	ChatBar_UpdateButtons();
end

function ChatBar_UpdateButtonText()
	if ChatBar_ButtonText then
		for i=1, CHAT_BAR_MAX_BUTTONS do
			local button = _G["ChatBarFrameButton"..i];
			button.Text:Show();
		end
	else
		for i=1, CHAT_BAR_MAX_BUTTONS do
			local button = _G["ChatBarFrameButton"..i];
			button.Text:Hide();
		end
	end
end

function ChatBar_Toggle_ButtonText()
	ChatBar_ButtonText = not ChatBar_ButtonText;
	ChatBar_UpdateButtonText();
end

function ChatBar_Toggle_TextChannelNumbers()
	ChatBar_TextChannelNumbers = not ChatBar_TextChannelNumbers;
	ChatBar_UpdateButtons();
end

function ChatBar_UpdateChannelBindings()
	if ChatBar_ChannelBindings then
		for i=1, 10 do
			_G["BINDING_NAME_CHATBAR_CHANNEL"..i] = format(BINDING_NAME_CHATBAR_CHANNEL_FORMAT, ChatBar_ChannelBindings[i] or i);
		end
	else 
		ChatBar_ChannelBindings = {}
	end
end

--------------------------------------------------
-- Helper Functions
--------------------------------------------------

function ChatBar_GetFirstWord(s)
	local firstWord = gsub(s or "", ":?%s.*", "")
	return firstWord;
end

--------------------------------------------------
-- Reorder Channels
--------------------------------------------------

-- Standard Channel Order
local STANDARD_CHANNEL_ORDER = {
	[CHATBAR_GENERAL] = 1,
	[CHATBAR_TRADE] = 2,
	[CHATBAR_LFG] = 3,
	[CHATBAR_LOCALDEFENSE] = 4,
	[CHATBAR_WORLDDEFENSE] = 5,
	[CHATBAR_GUILDRECRUITMENT] = 6,
};

orderedButtons = function()
	local order, rank = {}, {};
	for i, entry in ipairs(ChatBar_ChatTypes) do
		order[i] = i;
		if ChatBar_SortChannelButtons then
			local index = tonumber(strmatch(entry.type, "^CHANNEL(%d+)$"));
			if index then
				local id, name = GetChannelName(index);
				rank[i] = 7;
				if id and id > 0 and name then
					local short = strmatch(name, "^(.-) %- ") or name;
					rank[i] = STANDARD_CHANNEL_ORDER[channelKey(id, name)] or STANDARD_CHANNEL_ORDER[short] or 7;
				end
			else
				rank[i] = 0;
			end
		end
	end
	if ChatBar_SortChannelButtons then
		table.sort(order, function(a, b)
			if rank[a] == rank[b] then return a < b; end
			return rank[a] < rank[b];
		end);
	end
	return order;
end

function ChatBar_ReorderChannels()
	ChatBar_SortChannelButtons = not ChatBar_SortChannelButtons or nil;
	ChatBar_UpdateButtons();
end
