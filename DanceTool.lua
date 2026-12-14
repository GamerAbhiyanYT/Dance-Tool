--[[
	Dance Tool
	Custom Uhhhhhh dances + official Roblox FE emotes, as Tools. No UI.
	Version 1.0.0

	Copyright (c) 2026 GamerAbhiyan

	Contributors:
	  - GamerAbhiyan: author, testing, and direction
	  - Claude (AI assistant by Anthropic): co-developed the code and documentation

	Based on Uhhhhhh Reanimator by STEVETHEREALONE
	(https://github.com/STEVE-916-create/Uhhhhhh)
	Copyright (c) 2025 STEVETHEREALONE

	MIT License

	Permission is hereby granted, free of charge, to any person obtaining a copy
	of this software and associated documentation files (the "Software"), to deal
	in the Software without restriction, including without limitation the rights
	to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
	copies of the Software, and to permit persons to whom the Software is
	furnished to do so, subject to the following conditions:

	The above copyright notice and this permission notice shall be included in all
	copies or substantial portions of the Software.

	THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
	IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
	FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
	AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
	LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
	OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
	SOFTWARE.

	NOT INCLUDED: this script contains no animation or music files. The .anim
	and .mp3 files are downloaded at runtime from the Uhhhhhh repository. Most of
	them were made by other people; see THIRD_PARTY in that repository for their
	credits and licenses. Use this script at your own risk: running scripts in
	Roblox games may violate the Roblox Terms of Use or a game's rules.

	HOW TO USE
	  - Run the script. Tools appear in your Backpack.
	  - Equip a Tool   -> the dance/emote and its song turn ON
	  - Unequip a Tool -> it turns OFF
	  - "Limb Mode" is always in slot 1.

	TWO KINDS OF TOOLS
	  "Dance: ..."    Custom dances from the repository (46 dances + songs). They
	                  are played through Motor6D.Transform, so BY DEFAULT only you
	                  can see them.
	  "FE Emote: ..." Official Roblox emotes played through the Animator. Roblox
	                  REPLICATES these, so other players see them in any game that
	                  allows the animation ID (if it will not load, you get a
	                  notification).
	  "R15 Emote: ..." Same as above, but the emote only exists for R15 rigs.

	LIMB MODE (experimental) - makes custom dances visible to other players
	  Equip the "Limb Mode" Tool to cycle: OFF -> LIMBS -> TORSO -> FULL -> OFF.
	  When a dance starts, the joints are removed and each body part's CFrame is
	  written directly (your client owns your character's network ownership, so
	  that is replicated). This only works in games that let the client remove
	  character parts (Workspace.RejectCharacterDeletions off). In other games it
	  looks the same as normal mode (only you see it).
	  LIMBS : arms and legs are detached. Torso and head stay rigid.
	  TORSO : + torso detached. The neck stays, so the head follows the torso (it
	          cannot turn on its own) and the character is safe from neck death.
	  FULL  : + neck disabled (Enabled = false, NOT deleted), so the head moves
	          on its own. EXPERIMENTAL: deleting the neck is known to kill the
	          character, and this alternative is not proven safe. If the
	          character dies, the mode drops to TORSO automatically.
	  After a dance stops, detached parts are held at their rest pose. Cycle
	  "Limb Mode" back to OFF to reattach every joint (or respawn).
	  FE emotes do not move parts that are currently detached.
	  ANTI-FLING: detached parts get a NoCollisionConstraint against every part of
	  the character and their collision is turned off every frame, so they do not
	  push the HumanoidRootPart (which makes the character float or fly). The
	  FallingDown/Ragdoll Humanoid states are disabled while parts are detached.
	  R6 FLOOR SUPPORT: an R6 character stands on its legs and torso. When those are
	  detached, the script holds the root at standing height with a downward
	  raycast (only while falling, so jumping still works).

	Rigs: R6 is used as-is. R15 is converted (approximately) from the R6 poses.
]]

if _G.DanceToolCleanup then
	pcall(_G.DanceToolCleanup)
end

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local TweenService = game:GetService("TweenService")
local SoundService = game:GetService("SoundService")

local LocalPlayer = Players.LocalPlayer

----------------------------------------------------------------------
-- CONFIG
----------------------------------------------------------------------
local CONFIG = {
	ToolPrefix = "Dance: ",
	EmotePrefix = "FE Emote: ",
	R15EmotePrefix = "R15 Emote: ", -- prefix for emotes that only support R15
	ShowCustom = true, -- show the custom dances (46)
	ShowEmotes = true, -- show the official Roblox FE emotes
	IncludeVariants = false, -- true = also add the custom dance variants
	LimbMode = "off", -- "off" | "limbs" | "torso" | "full" (can be changed with the "Limb Mode" Tool)
	FilterBrokenEmotes = true, -- remove FE emote Tools whose animation does not load in this game
	MusicVolume = 1,
	StopOnMove = false, -- true = the dance stops when your character walks
	RepoRaw = "https://raw.githubusercontent.com/STEVE-916-create/Uhhhhhh/main/content/",
	CacheFolder = "DanceTool",
}

--[[
	Fill this in if you have uploaded a custom dance animation to Roblox (FE):
	FE_IDS["Gangnam Style"] = { R6 = "rbxassetid://123", R15 = "rbxassetid://456" }
	The key must match the Name in the DANCES table exactly.
	It only plays in games that are allowed to play that ID (usually your own game).
]]
local FE_IDS = {}

--[[
	Format of one custom dance:
	Name     Tool name
	Anim     .anim file from the repository
	Music    .mp3 file from the repository, or "rbxassetid://..." (optional)
	Region   {start, end} loop region of the song, in seconds
	Loop     repeat the animation (modulo the track length)
	Speed    animation speed multiplier
	Clock    true = animation time comes from the clock (os.clock), false = from the song position
	Map      {{a,b},{c,d}} remaps time a..b to c..d
	Offset   seconds added to the time before processing
	Variant  true = hidden unless CONFIG.IncludeVariants is on
]]
local DANCES = {
	{ Name = "Rat Dance", Anim = "RatDance.anim", Music = "RatDance.mp3", Region = { 2.13, 87.3 }, Loop = true, Speed = 1.127157, Clock = true },
	{ Name = "Rat Dance (Alt)", Anim = "RatDance2.anim", Music = "RatDance.mp3", Region = { 2.13, 87.3 }, Loop = true, Speed = 1.127157, Clock = true, Variant = true },
	{ Name = "Assumptions", Anim = "Assumptions.anim", Music = "Assumptions.mp3", Region = { 15.22, 76.19 }, Loop = true, Map = { { 15.22, 76.19 }, { 0, 78.944 } } },
	{ Name = "Mesmerizer", Anim = "Mesmerizer.anim", Music = "Mesmerizer.mp3", Region = { 2.56, 67.435 }, Loop = true, Map = { { 44.113, 54.456 }, { 0, 10.367 } } },
	{ Name = "Caramelldansen", Anim = "Caramelldansen.anim", Music = "Caramelldansen.mp3", Loop = true, Map = { { 0, 46.683 }, { 0, 44.8 } } },
	{ Name = "Hakari", Anim = "Hakari.anim", Music = "Hakari.mp3", Loop = true, Map = { { 0, 73.845 }, { 0, 75.6 } } },
	{ Name = "California Girls", Anim = "CaliforniaGirls.anim", Music = "CaliforniaGirls.mp3", Loop = true, Speed = 1.010493, Clock = true },
	{ Name = "Subject Three", Anim = "SubjectThree.anim", Music = "SubjectThree.mp3", Region = { 3.71, 77.611 }, Loop = true, Speed = 1.01034703, Clock = true },
	{ Name = "Subject Three (Forsaken Dubmood)", Anim = "SubjectThreeForsaken.anim", Music = "SubjectThreeDubmood.mp3", Loop = true, Clock = true, Variant = true },
	{ Name = "Subject Three (Forsaken OST)", Anim = "SubjectThreeForsaken.anim", Music = "SubjectThreeForsaken.mp3", Loop = true, Clock = true, Variant = true },
	{ Name = "Static", Anim = "StaticV1.anim", Music = "Static.mp3" },
	{ Name = "Lag Train", Anim = "Lagtrain.anim", Music = "Lagtrain.mp3", Map = { { 0, 26.117 }, { 0, 25.53 } } },
	{ Name = "Gangnam Style", Anim = "Gangnam.anim", Music = "Gangnam.mp3", Region = { 1.505, 30.583 }, Loop = true, Speed = 1.01795171, Clock = true, Offset = -1.505 },
	{ Name = "Distraction", Anim = "Distraction.anim", Music = "Distraction.mp3", Region = { 0, 1.833 }, Loop = true, Offset = 0.67 },
	{ Name = "Distraction (Flipped)", Anim = "DistractionFlipped.anim", Music = "Distraction.mp3", Region = { 0, 1.833 }, Loop = true, Offset = 0.67, Variant = true },
	{ Name = "Class C-14", Anim = "ClassC14.anim", Music = "ClassC14.mp3", Region = { 0.492, 29.169 }, Map = { { 0.492, 29.169 }, { 0, 28.63 } } },
	{ Name = "It Burns", Anim = "ItBurns.anim", Music = "ItBurns.mp3" },
	{ Name = "Kasane Teto - Igaku", Anim = "Igaku.anim", Music = "Igaku.mp3", Loop = true, Map = { { 0, 22.572 }, { 0, 22.4 } } },
	{ Name = "Kasane Teto - Igaku (Sutibu)", Anim = "IgakuSutibu.anim", Music = "Igaku.mp3", Loop = true, Map = { { 0, 22.572 }, { 0, 19.2 } }, Variant = true },
	{ Name = "Smug Dance", Anim = "SmugDance.anim", Music = "SmugDance.mp3", Loop = true, Speed = 1.152266177, Clock = true },
	{ Name = "Stocks", Anim = "StockDance.anim", Music = "StockDance.mp3" },
	{ Name = "Do The Flop", Anim = "DoTheFlop.anim", Music = "DoTheFlop.mp3" },
	{ Name = "Tenna Cabbage", Anim = "TennaCabbage.anim", Music = "TennaBaciPerugina.mp3", Loop = true, Clock = true },
	{ Name = "Tenna Swingy", Anim = "TennaSwing.anim", Music = "TennaBaciPerugina.mp3", Loop = true, Clock = true },
	{ Name = "Squidward Yell 1", Anim = "SquidwardYell1.anim", Music = "SquidwardYell1.mp3" },
	{ Name = "Squidward Yell 2", Anim = "SquidwardYell2.anim", Music = "SquidwardYell2.mp3" },
	{ Name = "Squidward Yell 3", Anim = "SquidwardYell3.anim", Music = "SquidwardYell3.mp3" },
	{ Name = "Take The L", Anim = "TakeTheL.anim", Music = "TakeTheLDubmood.mp3", Loop = true, Clock = true },
	{ Name = "Torture Dance", Anim = "TortureDance1.anim", Music = "TortureDance.mp3", Region = { 1.234, 140.28 }, Loop = true, Clock = true },
	{ Name = "Torture Dance (2)", Anim = "TortureDance2.anim", Music = "TortureDance.mp3", Region = { 1.234, 140.28 }, Loop = true, Clock = true, Variant = true },
	{ Name = "Kazotsky Kick", Anim = "Kazotsky.anim", Music = "Kazotsky.mp3", Loop = true, Clock = true },
	{ Name = "Kazotsky Kick (Demoman)", Anim = "KazotskyDemoman.anim", Music = "Kazotsky.mp3", Loop = true, Clock = true, Variant = true },
	{ Name = "Kazotsky Kick (Engineer)", Anim = "KazotskyEngineer.anim", Music = "Kazotsky.mp3", Loop = true, Clock = true, Variant = true },
	{ Name = "Kazotsky Kick (Heavy)", Anim = "KazotskyHeavy.anim", Music = "Kazotsky.mp3", Loop = true, Clock = true, Variant = true },
	{ Name = "Kazotsky Kick (Medic)", Anim = "KazotskyMedic.anim", Music = "Kazotsky.mp3", Loop = true, Clock = true, Variant = true },
	{ Name = "Kazotsky Kick (Pyro)", Anim = "KazotskyPyro.anim", Music = "Kazotsky.mp3", Loop = true, Clock = true, Variant = true },
	{ Name = "Kazotsky Kick (Scout)", Anim = "KazotskyScout.anim", Music = "Kazotsky.mp3", Loop = true, Clock = true, Variant = true },
	{ Name = "Kazotsky Kick (Sniper)", Anim = "KazotskySniper.anim", Music = "Kazotsky.mp3", Loop = true, Clock = true, Variant = true },
	{ Name = "Kazotsky Kick (Soldier)", Anim = "KazotskySoldier.anim", Music = "Kazotsky.mp3", Loop = true, Clock = true, Variant = true },
	{ Name = "Kazotsky Kick (Spy)", Anim = "KazotskySpy.anim", Music = "Kazotsky.mp3", Loop = true, Clock = true, Variant = true },
	{ Name = "Doodle", Anim = "Doodle.anim", Music = "Doodle.mp3", Loop = true, Clock = true },
	{ Name = "Doodle (Reconstructed)", Anim = "Doodle.anim", Music = "Doodle2.mp3", Loop = true, Clock = true, Variant = true },
	{ Name = "Brain", Anim = "Brain.anim", Music = "Brain.mp3", Loop = true, Map = { { 0, 66.527 }, { 0, 65.52 } } },
	{ Name = "Left Right Left Right", Anim = "LeftRight.anim", Music = "LeftRight.mp3", Loop = true },
	{ Name = "Silly Billy", Anim = "Billy.anim", Music = "Billy.mp3" },
	{ Name = "Silly Billy (Alt)", Anim = "Billy2.anim", Music = "Billy.mp3", Variant = true },
	{ Name = "Skipping", Anim = "SkippingHappily.anim", Music = "SkippingHappily.mp3", Loop = true, Clock = true },
	{ Name = "Backflips", Anim = "Backflips.anim", Music = "Backflips.mp3", Loop = true, Clock = true },
	{ Name = "Headlock", Anim = "Headlock.anim", Music = "Headlock.mp3", Region = { 0, 73.866 }, Loop = true, Map = { { 0, 73.866 }, { 0, 73.8 } } },
	{ Name = "Cat Dance", Anim = "CatDance.anim", Music = "rbxassetid://9039445224", Loop = true, Clock = true },
	{ Name = "Default Dance", Anim = "Fortnite.anim", Music = "Fortnite.mp3", Speed = 0.875 },
	{ Name = "Boogie", Anim = "Boogie.anim", Music = "Boogie.mp3", Loop = true },
	{ Name = "It's Going Down", Anim = "GoingDown.anim", Music = "GoingDown.mp3", Loop = true },
	{ Name = "Results", Anim = "Results.anim", Music = "Results.mp3" },
	{ Name = "Birdbrain", Anim = "Birdbrain.anim", Music = "Birdbrain.mp3" },
	{ Name = "Birdbrain (Laggy)", Anim = "BirdbrainLaggy.anim", Music = "Birdbrain.mp3", Variant = true },
	{ Name = "Thriller", Anim = "Thriller.anim", Music = "Thriller.mp3", Loop = true, Clock = true },
	{ Name = "Monster Mash", Anim = "RetroMonsterMash.anim", Music = "rbxassetid://35930009", Loop = true, Clock = true },
	{ Name = "So Retro", Anim = "RetroSoRetro.anim", Music = "RetroSoRetro.mp3", Loop = true, Clock = true },
	{ Name = "Lux", Anim = "Lux.anim", Music = "Lux.mp3", Region = { 0, 5.88 }, Map = { { 0, 5.88 }, { 0, 5.69999 } } },
	{ Name = "Jitterbug", Anim = "Jitterbug.anim", Music = "Jitterbug1.mp3", Loop = true, Clock = true },
	{ Name = "Jitterbug (Deltarune)", Anim = "Jitterbug.anim", Music = "Jitterbug2.mp3", Loop = true, Clock = true, Variant = true },
	{ Name = "Egypt", Anim = "Egypt.anim", Music = "Egypt.mp3", Region = { 0, 24.481 }, Loop = true, Map = { { 0, 24.481 }, { 0, 24 } } },
	{ Name = "Rambunctious", Anim = "Rambunctious.anim", Music = "Rambunctious.mp3", Region = { 0, 7.341 }, Loop = true, Map = { { 0, 7.341 }, { 0, 7.34 } } },
	{ Name = "Looping The Rooms", Anim = "LoopingTheRooms.anim", Music = "LoopingTheRooms.mp3" },
}

--[[
	FE emotes: official Roblox animations played through the Animator (replicated).
	R15 / R6 = animation asset ID. A Tool is made for the matching rig type, and
	R15-only emotes are also listed for R6 characters (with an "R15 Emote:" prefix).
	Dance 1-3 were verified from Roblox's built-in Animate script (DevForum). The
	rest come from a public emote list (Eazvy/Public-Scripts) and have NOT been
	tested one by one: if an ID does not load in a game, you get a notification.
	You can add your own entries: { Name = "...", R15 = 123, R6 = 456 }
]]
local EMOTES = {
	{ Name = "Dance 1", R15 = 507771019, R6 = 182435998 },
	{ Name = "Dance 2", R15 = 507776043, R6 = 182436842 },
	{ Name = "Dance 3", R15 = 507777268, R6 = 182436935 },
	{ Name = "Floss Dance", R15 = 5917459365 },
	{ Name = "Dolphin Dance", R15 = 5918726674 },
	{ Name = "Break Dance", R15 = 5915648917 },
	{ Name = "Top Rock", R15 = 3361276673 },
	{ Name = "Hype Dance", R15 = 3695333486 },
	{ Name = "Baby Dance", R15 = 4265725525 },
	{ Name = "Fashion", R15 = 3333331310 },
	{ Name = "Monkey", R15 = 3333499508 },
	{ Name = "Shuffle", R15 = 4349242221 },
	{ Name = "Samba", R15 = 6869766175 },
	{ Name = "Cha-Cha", R15 = 6862001787 },
	{ Name = "Line Dance", R15 = 4049037604 },
	{ Name = "Fancy Feet", R15 = 3333432454 },
	{ Name = "Around Town", R15 = 3303391864 },
	{ Name = "Bodybuilder", R15 = 3333387824 },
	{ Name = "Idol", R15 = 4101966434 },
	{ Name = "Happy", R15 = 4841405708 },
	{ Name = "Quiet Waves", R15 = 7465981288 },
	{ Name = "Hero Landing", R15 = 5104344710 },
	{ Name = "Celebrate", R15 = 3338097973 },
	{ Name = "Twirl", R15 = 3334968680 },
	{ Name = "Dizzy", R15 = 3361426436 },
	{ Name = "Jumping Cheer", R15 = 5895324424 },
	{ Name = "Rock On", R15 = 5915714366 },
	{ Name = "Robot", R15 = 3338025566 },
	{ Name = "Zombie", R15 = 4210116953 },
	{ Name = "Chicken Dance", R15 = 4841399916 },
	{ Name = "Sandwich Dance", R15 = 4406555273 },
	{ Name = "Bunny Hop", R15 = 4641985101 },
	{ Name = "Swag Walk", R15 = 10478341260 },
	{ Name = "Super Charge", R15 = 10478338114 },
	{ Name = "Rock n Roll", R15 = 15505458452 },
	{ Name = "Victory Dance", R15 = 15505456446 },
	{ Name = "Flex Walk", R15 = 15505459811 },
	{ Name = "Tilt", R15 = 3334538554 },
	{ Name = "Applaud", R15 = 5915693819 },
	{ Name = "Salute", R15 = 3333474484 },
	{ Name = "Stadium", R15 = 3338055167 },
	{ Name = "Hello", R15 = 3344650532 },
	{ Name = "Shrug", R15 = 3334392772 },
	-- R6 only
	{ Name = "Moon Walk", R6 = 30196114 },
	{ Name = "Charleston", R6 = 429703734 },
	{ Name = "Spin Dance", R6 = 429730430 },
	{ Name = "Spin Dance 2", R6 = 186934910 },
	{ Name = "Jumping Jacks", R6 = 429681631 },
	{ Name = "Dab", R6 = 183412246 },
	{ Name = "Party Time", R6 = 33796059 },
	{ Name = "Beat Box", R6 = 45504977 },
	{ Name = "Moon Dance", R6 = 27789359 },
	{ Name = "Penguin Slide", R6 = 282574440 },
	{ Name = "Dino Walk", R6 = 204328711 },
}

----------------------------------------------------------------------
-- UTILITIES
----------------------------------------------------------------------
local function notify(text)
	pcall(function()
		StarterGui:SetCore("SendNotification", { Title = "Dance Tool", Text = text, Duration = 5 })
	end)
end

local hasFS = type(readfile) == "function"
	and type(writefile) == "function"
	and type(isfile) == "function"
	and type(makefolder) == "function"
local hasAsset = hasFS and type(getcustomasset) == "function"

local function fetch(file)
	local path = CONFIG.CacheFolder .. "/" .. file
	if hasFS then
		local okExist, exist = pcall(isfile, path)
		if okExist and exist then
			local ok, data = pcall(readfile, path)
			if ok and type(data) == "string" and #data > 0 then
				return data
			end
		end
	end
	local ok, data = pcall(function()
		return game:HttpGet(CONFIG.RepoRaw .. file)
	end)
	if not ok or type(data) ~= "string" or #data < 100 then
		return nil
	end
	if hasFS then
		pcall(makefolder, CONFIG.CacheFolder)
		pcall(writefile, path, data)
	end
	return data
end

----------------------------------------------------------------------
-- .anim READER (Uhhhhhh's binary format)
-- string = u16 length + bytes; numbers = little-endian u32 / f32
-- name, keyframe count, then per keyframe: time, pose count, and per pose:
-- joint name, weight, easing style, easing direction, 12 CFrame floats.
----------------------------------------------------------------------
local USED_JOINTS = { ["Torso"] = true, ["Head"] = true, ["Left Arm"] = true, ["Right Arm"] = true, ["Left Leg"] = true, ["Right Leg"] = true }

local function resolveStyle(name)
	if name == "Constant" or name == "Linear" then
		return name
	end
	if name == "CubicV2" then
		name = "Cubic"
	end
	local ok, v = pcall(function()
		return Enum.EasingStyle[name]
	end)
	if ok and v then
		return v
	end
	return "Linear"
end

local function resolveDir(name)
	local ok, v = pcall(function()
		return Enum.EasingDirection[name]
	end)
	if ok and v then
		return v
	end
	return Enum.EasingDirection.In
end

local function parseTrack(data)
	local buf = buffer.fromstring(data)
	local len = buffer.len(buf)
	local pos = 0
	local function need(n)
		if len - pos < n then
			error("truncated .anim file")
		end
	end
	local function rstr()
		need(2)
		local n = buffer.readu16(buf, pos)
		pos = pos + 2
		need(n)
		local s = buffer.readstring(buf, pos, n)
		pos = pos + n
		return s
	end
	local function ru32()
		need(4)
		local v = buffer.readu32(buf, pos)
		pos = pos + 4
		return v
	end
	local function rf32()
		need(4)
		local v = buffer.readf32(buf, pos)
		pos = pos + 4
		return v
	end

	local track = { Name = rstr(), Time = 0, Joints = {} }
	local nkeyframes = ru32()
	for _ = 1, nkeyframes do
		local t = rf32()
		if t > track.Time then
			track.Time = t
		end
		local nposes = ru32()
		for _ = 1, nposes do
			local pname = rstr()
			local weight = rf32()
			local es = rstr()
			local ed = rstr()
			local m = {}
			for i = 1, 12 do
				m[i] = rf32()
			end
			if weight > 0 and USED_JOINTS[pname] then
				local list = track.Joints[pname]
				if not list then
					list = {}
					track.Joints[pname] = list
				end
				list[#list + 1] = {
					t = t,
					cf = CFrame.new(table.unpack(m)),
					es = resolveStyle(es),
					ed = resolveDir(ed),
					edName = ed,
				}
			end
		end
	end
	for _, list in pairs(track.Joints) do
		table.sort(list, function(a, b)
			return a.t < b.t
		end)
	end
	return track
end

local trackCache = {}
local function loadTrack(file)
	if trackCache[file] then
		return trackCache[file]
	end
	local data = fetch(file)
	if not data then
		return nil
	end
	local ok, track = pcall(parseTrack, data)
	if not ok then
		warn("[DanceTool] Failed to read " .. file .. ": " .. tostring(track))
		return nil
	end
	trackCache[file] = track
	return track
end

local function ease(a, es, ed, edName)
	if es == "Constant" then
		if edName == "In" then
			return 1
		elseif edName == "Out" then
			return 0
		end
		return a < 0.5 and 0 or 1
	elseif es == "Linear" then
		return a
	end
	return TweenService:GetValue(a, es, ed)
end

local function sample(list, t)
	local n = #list
	if n == 0 then
		return CFrame.identity
	end
	if t < list[1].t then
		return list[1].cf
	end
	if t >= list[n].t then
		return list[n].cf
	end
	local lo, hi = 1, n
	while lo < hi do
		local mid = math.floor((lo + hi + 1) / 2)
		if list[mid].t <= t then
			lo = mid
		else
			hi = mid - 1
		end
	end
	local k1, k2 = list[lo], list[lo + 1]
	local dt = k2.t - k1.t
	if dt <= 0 then
		return k1.cf
	end
	local a = ease((t - k1.t) / dt, k1.es, k1.ed, k1.edName)
	return k1.cf:Lerp(k2.cf, a)
end

----------------------------------------------------------------------
-- RIG: R6 is used directly, R15 is converted from the R6 poses
----------------------------------------------------------------------
-- standard R6 joint C0/C1 values, used to compute each part's world rotation
local R6J = {
	Root = { CFrame.new(0, 0, 0, -1, 0, 0, 0, 0, 1, 0, 1, 0), CFrame.new(0, 0, 0, -1, 0, 0, 0, 0, 1, 0, 1, 0) },
	Neck = { CFrame.new(0, 1, 0, -1, 0, 0, 0, 0, 1, 0, 1, 0), CFrame.new(0, -0.5, 0, -1, 0, 0, 0, 0, 1, 0, 1, 0) },
	RightShoulder = { CFrame.new(1, 0.5, 0, 0, 0, 1, 0, 1, 0, -1, 0, 0), CFrame.new(-0.5, 0.5, 0, 0, 0, 1, 0, 1, 0, -1, 0, 0) },
	LeftShoulder = { CFrame.new(-1, 0.5, 0, 0, 0, -1, 0, 1, 0, 1, 0, 0), CFrame.new(0.5, 0.5, 0, 0, 0, -1, 0, 1, 0, 1, 0, 0) },
	RightHip = { CFrame.new(1, -1, 0, 0, 0, 1, 0, 1, 0, -1, 0, 0), CFrame.new(0.5, 1, 0, 0, 0, 1, 0, 1, 0, -1, 0, 0) },
	LeftHip = { CFrame.new(-1, -1, 0, 0, 0, -1, 0, 1, 0, 1, 0, 0), CFrame.new(-0.5, 1, 0, 0, 0, -1, 0, 1, 0, 1, 0, 0) },
}

-- {R15 part, R6 pose source, parent part}
local R15_CHAIN = {
	{ "LowerTorso", "Torso", nil },
	{ "UpperTorso", "Torso", "LowerTorso" },
	{ "Head", "Head", "UpperTorso" },
	{ "RightUpperArm", "Right Arm", "UpperTorso" },
	{ "RightLowerArm", "Right Arm", "RightUpperArm" },
	{ "RightHand", "Right Arm", "RightLowerArm" },
	{ "LeftUpperArm", "Left Arm", "UpperTorso" },
	{ "LeftLowerArm", "Left Arm", "LeftUpperArm" },
	{ "LeftHand", "Left Arm", "LeftLowerArm" },
	{ "RightUpperLeg", "Right Leg", "LowerTorso" },
	{ "RightLowerLeg", "Right Leg", "RightUpperLeg" },
	{ "RightFoot", "Right Leg", "RightLowerLeg" },
	{ "LeftUpperLeg", "Left Leg", "LowerTorso" },
	{ "LeftLowerLeg", "Left Leg", "LeftUpperLeg" },
	{ "LeftFoot", "Left Leg", "LeftLowerLeg" },
}

-- Parts detached in limb mode. LIMBS = limbs; TORSO = + torso; FULL = + head.
-- Always parent first, so a child's world position can be computed from its parent.
-- Level: 1 = LIMBS (arms + legs), 2 = TORSO (+ torso, neck STAYS), 3 = FULL (+ neck/head)
local R6_ORDER = { "Torso", "Head", "Right Arm", "Left Arm", "Right Leg", "Left Leg" }
local R6_LEVEL = { ["Torso"] = 2, ["Head"] = 3, ["Right Arm"] = 1, ["Left Arm"] = 1, ["Right Leg"] = 1, ["Left Leg"] = 1 }
local R15_LEVEL = {
	LowerTorso = 2, UpperTorso = 2, Head = 3,
	RightUpperArm = 1, RightLowerArm = 1, RightHand = 1,
	LeftUpperArm = 1, LeftLowerArm = 1, LeftHand = 1,
	RightUpperLeg = 1, RightLowerLeg = 1, RightFoot = 1,
	LeftUpperLeg = 1, LeftLowerLeg = 1, LeftFoot = 1,
}

-- parts detached up to `level`, parent first
local function limbOrderFor(rig, level)
	local order = {}
	if rig.r15 then
		for _, e in ipairs(R15_CHAIN) do
			local lv = R15_LEVEL[e[1]]
			if lv and lv <= level then
				order[#order + 1] = e[1]
			end
		end
	else
		for _, n in ipairs(R6_ORDER) do
			if R6_LEVEL[n] <= level then
				order[#order + 1] = n
			end
		end
	end
	return order
end

local MODE_LEVEL = { off = 0, limbs = 1, torso = 2, full = 3 }
local refreshLimbToggle = function() end -- filled in when the "Limb Mode" Tool is created

local function limbModeName()
	local m = CONFIG.LimbMode
	if m == true then
		return "limbs"
	end
	if MODE_LEVEL[m] then
		return m
	end
	return "off"
end

local function buildRig(char, hum)
	local rig = { char = char, hum = hum, r15 = hum.RigType == Enum.HumanoidRigType.R15, scale = 1, joints = {}, rest = {}, detached = false, limbOrder = {} }
	pcall(function()
		rig.scale = char:GetScale()
	end)
	for _, v in ipairs(char:GetDescendants()) do
		if v:IsA("Motor6D") and v.Part0 and v.Part1 and v.Part1:IsDescendantOf(char) then
			rig.joints[v.Part1.Name] = { m = v, c0 = v.C0, c1 = v.C1, p0 = v.Part0, p1 = v.Part1, gone = false }
		end
	end
	if rig.r15 then
		for _, e in ipairs(R15_CHAIN) do
			local j = rig.joints[e[1]]
			if j then
				local parentRest = e[3] and rig.rest[e[3]] or CFrame.identity
				rig.rest[e[1]] = parentRest * j.c0.Rotation * j.c1.Rotation:Inverse()
			end
		end
	end
	return rig
end

local function r6Delta(poses)
	local id = CFrame.identity
	local function J(key, parent, pose)
		return parent * R6J[key][1] * (pose or id) * R6J[key][2]:Inverse()
	end
	local torso = J("Root", id, poses["Torso"])
	return {
		["Torso"] = torso.Rotation,
		["Head"] = J("Neck", torso, poses["Head"]).Rotation,
		["Right Arm"] = J("RightShoulder", torso, poses["Right Arm"]).Rotation,
		["Left Arm"] = J("LeftShoulder", torso, poses["Left Arm"]).Rotation,
		["Right Leg"] = J("RightHip", torso, poses["Right Leg"]).Rotation,
		["Left Leg"] = J("LeftHip", torso, poses["Left Leg"]).Rotation,
	}
end

-- result: table of part name (Part1) -> CFrame for Motor6D.Transform
local function computeTransforms(rig, poses)
	local scale = rig.scale
	local out = {}
	if not rig.r15 then
		for name in pairs(USED_JOINTS) do
			local cf = poses[name] or CFrame.identity
			out[name] = cf.Rotation + cf.Position * scale
		end
		return out
	end
	local delta = r6Delta(poses)
	local torsoPos = (poses["Torso"] or CFrame.identity).Position
	local abs = {}
	for _, e in ipairs(R15_CHAIN) do
		local part, src, parent = e[1], e[2], e[3]
		local j = rig.joints[part]
		local rest = rig.rest[part]
		if j and rest then
			local target = delta[src] * rest
			local parentAbs = parent and abs[parent] or CFrame.identity
			local tr = j.c0.Rotation:Inverse() * parentAbs:Inverse() * target * j.c1.Rotation
			if part == "LowerTorso" then
				local world = R6J.Root[1]:VectorToWorldSpace(torsoPos)
				tr = tr.Rotation + j.c0:VectorToObjectSpace(world) * scale
			end
			out[part] = tr
			abs[part] = target
		end
	end
	return out
end

-- A Humanoid that loses its Torso/Head can enter FallingDown/Ragdoll (the character
-- collapses or cannot jump). Disable those states while parts are detached.
local function setFallStates(hum, enabled)
	if not hum then
		return
	end
	pcall(function()
		hum:SetStateEnabled(Enum.HumanoidStateType.FallingDown, enabled)
		hum:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, enabled)
	end)
end

local function guardHumanoid(rig)
	local hum = rig.hum
	if not hum then
		return
	end
	pcall(function()
		local st = hum:GetState()
		if st == Enum.HumanoidStateType.FallingDown or st == Enum.HumanoidStateType.Ragdoll or st == Enum.HumanoidStateType.PlatformStanding then
			hum.PlatformStand = false
			hum:ChangeState(Enum.HumanoidStateType.GettingUp)
		end
	end)
end

-- limb mode: remove the limb joints; after this the part CFrames are written directly
local function detachLimbs(rig, mode)
	local level = MODE_LEVEL[mode] or 0
	if level >= 3 and rig.hum and not rig.neckWatch then
		-- Without a neck the Humanoid dies (RequiresNeck is checked on the server, so
		-- a client-side setting does not help). If that happens, drop the mode to
		-- TORSO for the next attempt.
		pcall(function()
			rig.hum.RequiresNeck = false
		end)
		rig.neckWatch = rig.hum.Died:Connect(function()
			if limbModeName() == "full" then
				CONFIG.LimbMode = "torso"
				refreshLimbToggle()
				notify("Character died because the neck was detached. Limb Mode lowered to TORSO (neck stays).")
			end
		end)
	end
	for _, name in ipairs(limbOrderFor(rig, level)) do
		local j = rig.joints[name]
		if j and not j.gone then
			j.name = j.m.Name
			j.parent = j.m.Parent
			pcall(function()
				j.cc = j.p1.CanCollide
				j.massless = j.p1.Massless
				j.cantouch = j.p1.CanTouch
			end)
			pcall(function()
				j.p1.CanCollide = false
				j.p1.CanTouch = false
				j.p1.Massless = true
			end)
			if name == "Head" then
				-- NECK: do not delete it. Deletion replicates to the server and Roblox
				-- kills a character without a neck. Enabled=false only changes the joint
				-- on your side (the head becomes free); the server's joint stays intact.
				local okEn = pcall(function()
					j.m.Enabled = false
				end)
				j.disabled = okEn
				if not okEn then
					pcall(function()
						j.m:Destroy()
					end)
				end
			else
				pcall(function()
					j.m:Destroy()
				end)
			end
			j.gone = true
		end
	end
	-- Why the character flies: detached parts overlap the HumanoidRootPart and the
	-- physics engine keeps pushing it. A NoCollisionConstraint cannot be overridden
	-- by the Humanoid (unlike CanCollide), so pair every detached part with every
	-- other part of the character.
	rig.ncs = rig.ncs or {}
	rig.ncPairs = rig.ncPairs or {}
	local others = {}
	for _, d in ipairs(rig.char:GetDescendants()) do
		if d:IsA("BasePart") and not (d.Parent and d.Parent:IsA("Accessory")) then
			others[#others + 1] = d
		end
	end
	for _, name in ipairs(limbOrderFor(rig, level)) do
		local j = rig.joints[name]
		if j and j.gone then
			local a = j.p1
			for _, b in ipairs(others) do
				if b ~= a then
					local done = (rig.ncPairs[a] and rig.ncPairs[a][b]) or (rig.ncPairs[b] and rig.ncPairs[b][a])
					if not done then
						pcall(function()
							local nc = Instance.new("NoCollisionConstraint")
							nc.Part0 = a
							nc.Part1 = b
							nc.Parent = a
							rig.ncs[#rig.ncs + 1] = nc
						end)
						rig.ncPairs[a] = rig.ncPairs[a] or {}
						rig.ncPairs[a][b] = true
					end
				end
			end
		end
	end
	setFallStates(rig.hum, false)
	-- re-sort every detached part, parent first
	rig.limbOrder = {}
	for _, name in ipairs(limbOrderFor(rig, 3)) do
		local j = rig.joints[name]
		if j and j.gone then
			rig.limbOrder[#rig.limbOrder + 1] = name
		end
	end
	rig.detached = #rig.limbOrder > 0
	if type(sethiddenproperty) == "function" then
		pcall(sethiddenproperty, LocalPlayer, "SimulationRadius", math.huge)
		pcall(sethiddenproperty, LocalPlayer, "MaximumSimulationRadius", math.huge)
	end
end

-- Real Limb Mode OFF: reattach every removed joint (parent first), restore
-- collision, then clean up the Humanoid state so walking and jumping are normal.
local function restoreLimbs(rig)
	if not rig then
		return
	end
	if rig.neckWatch then
		rig.neckWatch:Disconnect()
		rig.neckWatch = nil
	end
	local world = {}
	for _, name in ipairs(rig.limbOrder) do
		local j = rig.joints[name]
		if j and j.gone then
			local base = world[j.p0.Name] or j.p0.CFrame
			local cf = base * j.c0 * j.c1:Inverse() -- rest pose
			world[name] = cf
			pcall(function()
				j.p1.CFrame = cf
				j.p1.AssemblyLinearVelocity = Vector3.zero
				j.p1.AssemblyAngularVelocity = Vector3.zero
			end)
			if j.disabled then
				pcall(function()
					j.m.Enabled = true
				end)
				j.disabled = false
			else
			pcall(function()
				local m = Instance.new("Motor6D")
				m.Name = j.name or name
				m.Part0 = j.p0
				m.Part1 = j.p1
				m.C0 = j.c0
				m.C1 = j.c1
				m.Parent = j.parent or j.p0
				j.m = m
			end)
			end
			pcall(function()
				if j.cc ~= nil then
					j.p1.CanCollide = j.cc
				end
				if j.massless ~= nil then
					j.p1.Massless = j.massless
				end
				if j.cantouch ~= nil then
					j.p1.CanTouch = j.cantouch
				end
			end)
			j.gone = false
		end
	end
	rig.limbOrder = {}
	rig.detached = false
	for _, nc in ipairs(rig.ncs or {}) do
		pcall(function()
			nc:Destroy()
		end)
	end
	rig.ncs = {}
	rig.ncPairs = {}
	setFallStates(rig.hum, true)
	local hum = rig.hum
	if hum and hum.Health > 0 then
		pcall(function()
			hum.PlatformStand = false
			hum.Sit = false
			hum:ChangeState(Enum.HumanoidStateType.GettingUp)
		end)
	end
end

-- R6: the body is held up by the Torso and legs. If those are detached and do not
-- collide, the HumanoidRootPart falls through the floor into the void. Hold the root
-- height ourselves with a downward raycast (only while falling, so jumping is normal).
local function supportRoot(rig)
	if rig.r15 or not rig.hum then
		return
	end
	-- active when the Torso OR a leg is detached (LIMBS too: without legs the
	-- character rests only on the Torso and can sink / fall into the void while walking)
	local lost = false
	for _, n in ipairs({ "Torso", "Right Leg", "Left Leg" }) do
		local j = rig.joints[n]
		if j and j.gone then
			lost = true
		end
	end
	if not lost then
		return
	end
	pcall(function()
		local ws = workspace
		local root = rig.hum.RootPart or rig.char:FindFirstChild("HumanoidRootPart")
		if not (ws and root) then
			return
		end
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { rig.char }
		local standH = root.Size.Y / 2 + 2 * rig.scale + rig.hum.HipHeight -- root height above the floor when standing
		local pos = root.CFrame.Position
		local hit = ws:Raycast(pos, Vector3.new(0, -(standH + 6), 0), params)
		if not hit then
			return
		end
		local want = hit.Position.Y + standH
		local vel = root.AssemblyLinearVelocity
		if pos.Y < want - 0.02 and vel.Y <= 1 then
			root.CFrame = CFrame.new(pos.X, want, pos.Z) * root.CFrame.Rotation
			root.AssemblyLinearVelocity = Vector3.new(vel.X, 0, vel.Z)
		end
	end)
end

local function driveLimbs(rig, transforms)
	if rig.hum and rig.hum.Health <= 0 then
		return -- character is dead: stop dragging body parts
	end
	local world = {}
	for _, name in ipairs(rig.limbOrder) do
		local j = rig.joints[name]
		local base = world[j.p0.Name] or j.p0.CFrame
		local cf = base * j.c0 * (transforms[name] or CFrame.identity) * j.c1:Inverse()
		world[name] = cf
		pcall(function()
			j.p1.CanCollide = false -- the Humanoid can turn it back on; colliding with the body flings the character
			j.p1.CFrame = cf
			j.p1.AssemblyLinearVelocity = Vector3.zero
			j.p1.AssemblyAngularVelocity = Vector3.zero
		end)
	end
	guardHumanoid(rig)
	supportRoot(rig)
end

local function applyPoses(rig, poses)
	local tf = computeTransforms(rig, poses)
	for name, j in pairs(rig.joints) do
		local t = tf[name]
		if t and not j.gone then
			j.m.Transform = t
		end
	end
	if rig.detached then
		driveLimbs(rig, tf)
	end
end

local function resetRig(rig)
	for _, j in pairs(rig.joints) do
		if not j.gone then
			pcall(function()
				j.m.Transform = CFrame.identity
			end)
		end
	end
end

----------------------------------------------------------------------
-- MUSIC
----------------------------------------------------------------------
local assetCache = {}
local function resolveMusic(m)
	if type(m) ~= "string" then
		return nil
	end
	if m:find("^rbxasset") or m:match("^%d+$") then
		return m
	end
	if assetCache[m] then
		return assetCache[m]
	end
	if not hasAsset then
		return nil
	end
	local path = CONFIG.CacheFolder .. "/" .. m
	local okExist, exist = pcall(isfile, path)
	if not (okExist and exist) then
		local data = fetch(m) -- fetch also saves it to disk
		if not data then
			return nil
		end
	end
	local ok, asset = pcall(getcustomasset, path)
	if ok and asset then
		assetCache[m] = asset
		return asset
	end
	return nil
end

----------------------------------------------------------------------
-- DANCE
----------------------------------------------------------------------
local current = nil
local limbRig = nil -- rig whose joints were detached (held until OFF or respawn)
local filterToken = 0 -- bumped on every giveTools/cleanup so an old emote filter stops
local createdTools = {}
local globalConns = {}
local frameConn = nil

local function getTime(s)
	local d = s.dance
	local track = s.track
	local elapsed = os.clock() - s.startClock
	local t
	if d.Clock or not s.sound then
		if not d.Clock and d.Region then
			-- song failed to load: imitate the region loop with the clock
			local len = d.Region[2] - d.Region[1]
			t = d.Region[1] + (len > 0 and elapsed % len or elapsed)
		else
			t = elapsed
		end
	else
		t = s.sound.TimePosition
	end
	t = t + (d.Offset or 0)
	t = t * (d.Speed or 1)
	if d.Map then
		local a, b = d.Map[1], d.Map[2]
		t = b[1] + (t - a[1]) * (b[2] - b[1]) / (a[2] - a[1])
	end
	if d.Loop and track.Time > 0 then
		t = t % track.Time
	end
	return t
end

local function onFrame()
	local s = current
	if s and not s.stopped and s.ready and s.track and s.rig and LocalPlayer.Character == s.rig.char then
		local t = getTime(s)
		local poses = {}
		for name, list in pairs(s.track.Joints) do
			poses[name] = sample(list, t)
		end
		applyPoses(s.rig, poses)
		return
	end
	-- no dance running: hold the parts whose joints were detached
	local r = limbRig
	if r and r.detached and LocalPlayer.Character == r.char then
		pcall(function()
			driveLimbs(r, computeTransforms(r, {}))
		end)
	end
end

local function stopDance(s)
	if not s or s.stopped then
		return
	end
	s.stopped = true
	if s.fetrack then
		pcall(function()
			s.fetrack:Stop(0.2)
		end)
	end
	if s.sound then
		pcall(function()
			s.sound:Stop()
			s.sound:Destroy()
		end)
	end
	if s.rig then
		resetRig(s.rig)
	end
	for _, c in ipairs(s.conns) do
		c:Disconnect()
	end
	if current == s then
		current = nil
	end
end

local function startDance(dance, tool)
	local char = LocalPlayer.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then
		return
	end
	if current then
		stopDance(current)
	end

	local s = { dance = dance, tool = tool, conns = {}, stopped = false, ready = false }
	current = s

	table.insert(s.conns, hum.Died:Connect(function()
		stopDance(s)
	end))
	if CONFIG.StopOnMove then
		table.insert(s.conns, RunService.Heartbeat:Connect(function()
			if hum.MoveDirection.Magnitude > 0.1 then
				pcall(function()
					hum:UnequipTools()
				end)
			end
		end))
	end

	task.spawn(function()
		-- FE path: official / uploaded animation, played through the Roblox Animator
		local fe = dance.FE or FE_IDS[dance.Name]
		if fe then
			local isR15 = hum.RigType == Enum.HumanoidRigType.R15
			local id = isR15 and fe.R15 or fe.R6
			if not id then
				notify(dance.Name .. " is only available for " .. (isR15 and "R6" or "R15") .. ".")
				stopDance(s)
				pcall(function()
					hum:UnequipTools()
				end)
				return
			end
			if type(id) == "number" then
				id = "rbxassetid://" .. id
			end
			if limbRig and limbRig.char == char and limbRig.detached then
				notify("Joints are detached (Limb Mode): FE emotes do not move those parts. Set Limb Mode to OFF first.")
			end
			local animator = hum:FindFirstChildOfClass("Animator")
			if not animator then
				animator = Instance.new("Animator")
				animator.Parent = hum
			end
			local anim = Instance.new("Animation")
			anim.AnimationId = id
			local ok, track = pcall(function()
				return animator:LoadAnimation(anim)
			end)
			if ok and track then
				s.fetrack = track
				track.Priority = Enum.AnimationPriority.Action4
				track.Looped = (dance.Loop ~= false)
				track:Play(0.2)
				task.delay(1.5, function()
					if not s.stopped and track.Length == 0 then
						notify("Animation " .. dance.Name .. " did not load in this game (the ID is not allowed here).")
					end
				end)
			else
				notify("Failed to play " .. dance.Name .. ".")
			end
		else
			-- local path: read the .anim from the repository and write Motor6D.Transform
			local track = loadTrack(dance.Anim)
			if s.stopped then
				return
			end
			if not track then
				notify("Failed to load animation " .. dance.Name .. " (check HttpGet / connection).")
				stopDance(s)
				pcall(function()
					hum:UnequipTools()
				end)
				return
			end
			s.track = track
			if limbRig and limbRig.char == char then
				s.rig = limbRig -- joints were already detached, reuse the same rig data
			else
				s.rig = buildRig(char, hum)
			end
			local mode = limbModeName()
			if mode ~= "off" then
				detachLimbs(s.rig, mode) -- safe to call again: only detaches what is not detached yet
			end
			if s.rig.detached then
				limbRig = s.rig
			end
		end

		-- music
		if dance.Music then
			local sid = resolveMusic(dance.Music)
			if s.stopped then
				return
			end
			if sid then
				local snd = Instance.new("Sound")
				snd.Name = "DanceToolMusic"
				snd.SoundId = sid
				snd.Looped = true
				snd.Volume = CONFIG.MusicVolume
				if dance.Region then
					snd.PlaybackRegionsEnabled = true
					snd.LoopRegion = NumberRange.new(dance.Region[1], dance.Region[2])
				else
					snd.PlaybackRegionsEnabled = false
				end
				snd.TimePosition = 0
				snd.Parent = SoundService
				local t0 = os.clock()
				while not snd.IsLoaded and os.clock() - t0 < 10 and not s.stopped do
					task.wait()
				end
				if s.stopped then
					snd:Destroy()
					return
				end
				s.sound = snd
			else
				warn("[DanceTool] Song not available for " .. dance.Name .. " (needs getcustomasset / connection).")
			end
		end

		-- start together
		s.startClock = os.clock()
		if s.sound then
			s.sound:Play()
		end
		s.ready = true
	end)
end

-- runs before physics (PreSimulation) and after it (Heartbeat): detached parts
-- must follow the latest HumanoidRootPart position when the data is replicated
local frameConn2 = nil
if RunService.PreSimulation then
	frameConn = RunService.PreSimulation:Connect(onFrame)
else
	frameConn = RunService.Stepped:Connect(onFrame)
end
frameConn2 = RunService.Heartbeat:Connect(onFrame)
-- Stepped too: the Humanoid turns CanCollide back on before physics, so rewrite it here
local frameConn3 = nil
if RunService.PreSimulation and RunService.Stepped then
	frameConn3 = RunService.Stepped:Connect(onFrame)
end

----------------------------------------------------------------------
-- TOOLS
----------------------------------------------------------------------
local function makeTool(dance, prefix)
	local tool = Instance.new("Tool")
	tool.Name = prefix .. dance.Name
	tool.ToolTip = dance.Name
	tool.RequiresHandle = false
	tool.CanBeDropped = false
	tool.Equipped:Connect(function()
		startDance(dance, tool)
	end)
	tool.Unequipped:Connect(function()
		if current and current.tool == tool then
			stopDance(current)
		end
	end)
	return tool
end

local function makeLimbToggle()
	local tool = Instance.new("Tool")
	tool.RequiresHandle = false
	tool.CanBeDropped = false
	local function label()
		tool.Name = "Limb Mode: " .. limbModeName():upper()
		tool.ToolTip = "Equip once to change mode: OFF, LIMBS, TORSO, FULL"
	end
	label()
	refreshLimbToggle = function()
		pcall(label)
	end
	tool.Equipped:Connect(function()
		local m = limbModeName()
		CONFIG.LimbMode = (m == "off" and "limbs") or (m == "limbs" and "torso") or (m == "torso" and "full") or "off"
		label()
		local now = limbModeName()
		if now == "limbs" then
			notify("Limb Mode LIMBS: the next custom dance detaches arms and legs until OFF or respawn.")
		elseif now == "torso" then
			notify("Limb Mode TORSO: arms, legs, and torso are detached. The neck stays, so the head follows the torso and you will not die from it.")
		elseif now == "full" then
			notify("Limb Mode FULL: the neck is disabled too. RISK: your character may die in many games.")
		else
			if current then
				stopDance(current)
			end
			if limbRig then
				restoreLimbs(limbRig)
				limbRig = nil
			end
			notify("Limb Mode OFF: joints reattached, character back to normal.")
		end
		task.defer(function()
			local c = LocalPlayer.Character
			local h = c and c:FindFirstChildOfClass("Humanoid")
			if h then
				pcall(function()
					h:UnequipTools()
				end)
			end
		end)
	end)
	return tool
end

-- test-load every FE emote in this game, then remove the Tools whose animation failed
-- (an ID that is not allowed in this game will never play)
local function filterEmotes(list, hum)
	filterToken = filterToken + 1
	local token = filterToken
	task.spawn(function()
		local animator = hum:FindFirstChildOfClass("Animator")
		if not animator then
			return
		end
		local ContentProvider = game:GetService("ContentProvider")
		local removed, names = 0, {}
		for _, item in ipairs(list) do
			if token ~= filterToken then
				return
			end
			local anim = Instance.new("Animation")
			anim.AnimationId = item.id
			local good = false
			local ok, track = pcall(function()
				return animator:LoadAnimation(anim)
			end)
			if ok and track then
				pcall(function()
					ContentProvider:PreloadAsync({ anim })
				end)
				local t0 = os.clock()
				while track.Length == 0 and os.clock() - t0 < 3 and token == filterToken do
					task.wait()
				end
				good = track.Length > 0
				pcall(function()
					track:Destroy()
				end)
			end
			anim:Destroy()
			if token ~= filterToken then
				return
			end
			if not good then
				removed = removed + 1
				names[#names + 1] = item.name
				pcall(function()
					item.tool:Destroy()
				end)
			end
		end
		if removed > 0 then
			warn("[DanceTool] Emotes that did not load in this game: " .. table.concat(names, ", "))
			notify(removed .. " emote(s) removed because their animation did not load in this game (list is in the console).")
		end
	end)
end

local function giveTools()
	local backpack = LocalPlayer:FindFirstChildOfClass("Backpack") or LocalPlayer:WaitForChild("Backpack", 10)
	if not backpack then
		return
	end
	local char = LocalPlayer.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local isR15 = hum and hum.RigType == Enum.HumanoidRigType.R15
	for _, t in ipairs(createdTools) do
		pcall(function()
			t:Destroy()
		end)
	end
	createdTools = {}
	local function add(t)
		t.Parent = backpack
		table.insert(createdTools, t)
	end
	-- Slot 1: the Roblox hotbar order follows the order Tools enter the Backpack.
	-- The game's own Tools are taken out briefly, Limb Mode goes in first, then the game's Tools go back in behind it.
	local foreign = {}
	for _, t in ipairs(backpack:GetChildren()) do
		if t:IsA("Tool") then
			foreign[#foreign + 1] = t
		end
	end
	for _, t in ipairs(foreign) do
		t.Parent = nil
	end
	add(makeLimbToggle())
	for _, t in ipairs(foreign) do
		t.Parent = backpack
	end
	if CONFIG.ShowCustom then
		for _, d in ipairs(DANCES) do
			if CONFIG.IncludeVariants or not d.Variant then
				add(makeTool(d, CONFIG.ToolPrefix))
			end
		end
	end
	if CONFIG.ShowEmotes then
		local toTest = {}
		for _, e in ipairs(EMOTES) do
			local id = isR15 and e.R15 or ((not isR15) and e.R6)
			local r15Only = e.R15 and not e.R6
			if id or r15Only then
				-- emotes that only support R15 get the "R15 Emote: " prefix
				local prefix = r15Only and CONFIG.R15EmotePrefix or CONFIG.EmotePrefix
				local t = makeTool({ Name = e.Name, FE = { R15 = e.R15, R6 = e.R6 }, Loop = true }, prefix)
				add(t)
				if id then
					toTest[#toTest + 1] = { tool = t, name = e.Name, id = "rbxassetid://" .. id }
				end
			end
		end
		if CONFIG.FilterBrokenEmotes and hum then
			filterEmotes(toTest, hum)
		end
	end
end

giveTools()

table.insert(globalConns, LocalPlayer.CharacterAdded:Connect(function()
	stopDance(current)
	limbRig = nil -- new character: joints are fresh
	task.wait(1) -- the Backpack is recreated on respawn
	giveTools()
end))
table.insert(globalConns, LocalPlayer.CharacterRemoving:Connect(function()
	stopDance(current)
	limbRig = nil
end))

_G.DanceToolCleanup = function()
	stopDance(current)
	if limbRig and limbRig.detached then
		restoreLimbs(limbRig)
		limbRig = nil
	end
	if frameConn3 then
		frameConn3:Disconnect()
	end
	if frameConn then
		frameConn:Disconnect()
	end
	if frameConn2 then
		frameConn2:Disconnect()
	end
	filterToken = filterToken + 1
	for _, c in ipairs(globalConns) do
		c:Disconnect()
	end
	for _, t in ipairs(createdTools) do
		pcall(function()
			t:Destroy()
		end)
	end
	createdTools = {}
	_G.DanceToolCleanup = nil
end

notify(#createdTools .. " Tools ready in your Backpack. Equip = on, unequip = off.")
if CONFIG.ShowCustom and not hasAsset then
	warn("[DanceTool] Your executor has no readfile/writefile/getcustomasset: the mp3 songs cannot play.")
end
