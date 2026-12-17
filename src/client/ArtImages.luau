--!strict
-- Roblox image IDs for the hero and enemy picture sheets. The source PNGs are in art/HeroSheets.
-- Uploaded images use far less phone memory than EditableImage, and Roblox only loads the ones on screen.
-- A sheet with no ID here falls back to the copy packed in its art module.

local IDS: { [string]: { [string]: number } } = {}

local ArtImages = {}

function ArtImages.content(hero: string, sheet: string): Content?
	local sheets = IDS[hero]
	local id = sheets and sheets[sheet]
	return if id then Content.fromUri("rbxassetid://" .. id) else nil
end

return ArtImages
