-- MacroBuilder layout template. Copy this file, rename it, and edit to make your own.
--
-- ctrl = Ctrl 1-0, alt = Alt 1-0. Each entry is a category; '' leaves that slot alone.
-- Applying a template fills the CURRENT set: each slot gets the next action from its category
-- that this job can use (strongest first for spells; weapon skills grouped by weapon type, current weapon
-- first). Slots whose category runs out are left as-is. Gear-only spells (Impact, Dispelga...) are never placed.
--
-- Categories:
--   ws ja pet item spell
--   nuke aoe cure na healing enhancing enfeeble dark divine
--   song ninjutsu blue geo summon
--   roll shot dance rune stratagem
return {
    name = 'Melee',
    description = 'Job abilities on Ctrl, weapon skills on Alt',
    ctrl = {'ja', 'ja', 'ja', 'ja', 'ja', 'ja', 'ja', 'ja', 'ja', 'ja'},
    alt  = {'ws', 'ws', 'ws', 'ws', 'ws', 'ws', 'ws', 'ws', 'ws', 'ws'},
}
