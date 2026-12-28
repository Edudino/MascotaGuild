-- Guild Helper - encantamientos recomendados por clase y spec para Guild > Preparacion.
-- GENERADO por tools/prep/encantamientos.py con las listas de BiS de WoW Forever de wowtbc.gg (pre-raid y banda de
-- cada spec): no se edita a mano. Los nombres van en ingles como los da la fuente (el juego pone el de tu idioma);
-- s = hechizo del encantamiento (nombre, icono y tooltip).
local _, ns = ...

ns.PREP_ENCH = {
  WARRIOR = {
    { head = "Lesser Arcanum of Voracity (Strength)", neck = "Enchant Necklace - Strength", shoulder = "Chromatic Mantle of the Dawn", back = "Enchant Cloak - Agility", chest = "Enchant Chest - Greater Stats", wrist = "Enchant Bracer - Superior Strength", hands = "Enchant Gloves - Superior Strength", legs = "Lesser Arcanum of Voracity (Strength)", feet = "Enchant Boots - Speed", weapon = "Enchant Weapon - Crusader" }, -- arms-warrior
    { head = "Arcanum of Rapidity", neck = "Enchant Necklace - Strength", shoulder = "Chromatic Mantle of the Dawn", back = "Enchant Cloak - Agility", chest = "Enchant Chest - Greater Stats", wrist = "Enchant Bracer - Superior Strength", hands = "Enchant Gloves - Superior Strength", legs = "Arcanum of Rapidity", feet = "Enchant Boots - Speed", weapon = "Enchant Weapon - Crusader", offhand = "Enchant Weapon - Crusader" }, -- fury-warrior
    { head = "Lesser Arcanum of Constitution", neck = "Enchant Necklace - Agility", shoulder = "Chromatic Mantle of the Dawn", back = "Enchant Cloak - Agility", chest = "Wild Leather Armor Kit", wrist = "Enchant Bracer - Superior Stamina", hands = "Wild Leather Armor Kit", legs = "Wild Leather Armor Kit", feet = "Enchant Boots - Speed", weapon = "Enchant Weapon - Crusader", offhand = "Enchant Shield - Excellent Stamina" }, -- protection-warrior
  },
  PALADIN = {
    { head = "Lesser Arcanum of Voracity (Intellect)", neck = "Enchant Necklace - Healing Power", shoulder = "Chromatic Mantle of the Dawn", chest = "Enchant Chest - Major Intellect", wrist = "Enchant Bracer - Superior Intellect", hands = "Mystic Rugged Armor Kit", legs = "Lesser Arcanum of Voracity (Intellect)", feet = "Mystic Rugged Armor Kit", weapon = "Enchant Weapon - Revelation", offhand = "Enchant Shield - Critical Strike" }, -- holy-paladin
    { head = "Lesser Arcanum of Constitution", neck = "Enchant Necklace - Spell Power", shoulder = "Chromatic Mantle of the Dawn", back = "Enchant Cloak - Agility", chest = "Wild Leather Armor Kit", wrist = "Enchant Bracer - Greater Spellpower", hands = "Enchant Gloves - Holy Power", legs = "Wild Leather Armor Kit", feet = "Wild Leather Armor Kit", weapon = "Enchant Weapon - Spell Power", offhand = "Enchant Shield - Excellent Stamina" }, -- protection-paladin
    { head = "Arcanum of Rapidity", neck = "Enchant Necklace - Spell Power", shoulder = "Chromatic Mantle of the Dawn", back = "Enchant Cloak - Agility", chest = "Enchant Chest - Greater Stats", wrist = "Enchant Bracer - Greater Spellpower", hands = "Enchant Gloves - Holy Power", legs = "Arcanum of Rapidity", feet = "Enchant Boots - Greater Agility", weapon = "Enchant Weapon - Crusader" }, -- retribution-paladin
    { head = "Arcanum of Rapidity", neck = "Enchant Necklace - Spell Power", shoulder = "Chromatic Mantle of the Dawn", back = "Enchant Cloak - Agility", chest = "Enchant Chest - Greater Stats", wrist = "Enchant Bracer - Greater Spellpower", hands = "Enchant Gloves - Superior Strength", legs = "Arcanum of Rapidity", feet = "Mystic Rugged Armor Kit", weapon = "Enchant 2H Weapon - Spellblasting" }, -- shockadin-paladin
  },
  HUNTER = {
    { head = "Lesser Arcanum of Voracity (Agility)", neck = "Enchant Necklace - Agility", shoulder = "Chromatic Mantle of the Dawn", back = "Enchant Cloak - Agility", chest = "Enchant Chest - Greater Stats", wrist = "Enchant Bracer - Superior Agility", hands = "Enchant Gloves - Greater Agility", legs = "Lesser Arcanum of Voracity (Agility)", feet = "Enchant Boots - Speed", weapon = "Enchant 2H Weapon - Agility", ranged = "SAF-T Ultra Precision Scope" }, -- beast-mastery-hunter
    { head = "Lesser Arcanum of Voracity (Agility)", neck = "Enchant Necklace - Agility", shoulder = "Chromatic Mantle of the Dawn", back = "Enchant Cloak - Agility", chest = "Enchant Chest - Greater Stats", wrist = "Enchant Bracer - Superior Agility", hands = "Enchant Gloves - Greater Agility", legs = "Lesser Arcanum of Voracity (Agility)", feet = "Enchant Boots - Speed", weapon = "Enchant 2H Weapon - Agility", ranged = "SAF-T Ultra Precision Scope" }, -- marksmanship-hunter
    { head = "Lesser Arcanum of Voracity (Agility)", neck = "Enchant Necklace - Agility", shoulder = "Chromatic Mantle of the Dawn", back = "Enchant Cloak - Agility", chest = "Enchant Chest - Greater Stats", wrist = "Enchant Bracer - Superior Agility", hands = "Enchant Gloves - Greater Agility", legs = "Lesser Arcanum of Voracity (Agility)", feet = "Enchant Boots - Speed", weapon = "Enchant 2H Weapon - Agility", ranged = "SAF-T Ultra Precision Scope" }, -- survival-hunter
    { head = "Arcanum of Rapidity", neck = "Enchant Necklace - Agility", shoulder = "Chromatic Mantle of the Dawn", back = "Enchant Cloak - Agility", chest = "Enchant Chest - Greater Stats", wrist = "Enchant Bracer - Superior Agility", hands = "Enchant Gloves - Greater Agility", legs = "Arcanum of Rapidity", feet = "Enchant Boots - Speed", weapon = "Enchant Weapon - Crusader", offhand = "Enchant Weapon - Agility", ranged = "SAF-T Ultra Precision Scope" }, -- survival-melee-hunter
  },
  ROGUE = {
    { head = "Lesser Arcanum of Voracity (Agility)", neck = "Enchant Necklace - Agility", shoulder = "Chromatic Mantle of the Dawn", back = "Enchant Cloak - Agility", chest = "Enchant Chest - Greater Stats", wrist = "Enchant Bracer - Superior Agility", hands = "Enchant Gloves - Greater Agility", legs = "Lesser Arcanum of Voracity (Agility)", feet = "Enchant Boots - Speed", weapon = "Enchant Weapon - Crusader", offhand = "Enchant Weapon - Crusader" }, -- assassination-rogue
    { head = "Lesser Arcanum of Voracity (Agility)", neck = "Enchant Necklace - Agility", shoulder = "Chromatic Mantle of the Dawn", back = "Enchant Cloak - Agility", chest = "Enchant Chest - Greater Stats", wrist = "Enchant Bracer - Superior Agility", hands = "Enchant Gloves - Greater Agility", legs = "Lesser Arcanum of Voracity (Agility)", feet = "Enchant Boots - Speed", weapon = "Enchant Weapon - Crusader", offhand = "Enchant Weapon - Crusader" }, -- combat-rogue
    { head = "Lesser Arcanum of Voracity (Agility)", neck = "Enchant Necklace - Agility", shoulder = "Chromatic Mantle of the Dawn", back = "Enchant Cloak - Agility", chest = "Enchant Chest - Greater Stats", wrist = "Enchant Bracer - Superior Agility", hands = "Enchant Gloves - Greater Agility", legs = "Lesser Arcanum of Voracity (Agility)", feet = "Enchant Boots - Speed", weapon = "Enchant Weapon - Crusader", offhand = "Enchant Weapon - Crusader" }, -- subtlety-rogue
  },
  PRIEST = {
    { head = "Lesser Arcanum of Voracity (Spirit)", neck = "Enchant Necklace - Healing Power", shoulder = "Chromatic Mantle of the Dawn", chest = "Enchant Chest - Greater Stats", wrist = "Enchant Bracer - Healing Power", hands = "Mystic Rugged Armor Kit", legs = "Lesser Arcanum of Voracity (Spirit)", feet = "Enchant Boots - Speed", weapon = "Enchant Weapon - Insight", offhand = "Enchant Off-Hand - Excellent Spirit" }, -- discipline-priest
    { head = "Lesser Arcanum of Voracity (Spirit)", neck = "Enchant Necklace - Healing Power", shoulder = "Chromatic Mantle of the Dawn", chest = "Enchant Chest - Greater Stats", wrist = "Enchant Bracer - Healing Power", hands = "Mystic Rugged Armor Kit", legs = "Lesser Arcanum of Voracity (Spirit)", feet = "Enchant Boots - Speed", weapon = "Enchant Weapon - Insight", offhand = "Enchant Off-Hand - Excellent Spirit" }, -- holy-priest
    { head = "Arcanum of Focus", neck = "Enchant Necklace - Spell Power", shoulder = "Chromatic Mantle of the Dawn", chest = "Mystic Rugged Armor Kit", wrist = "Enchant Bracer - Greater Spellpower", hands = "Enchant Gloves - Shadow Power", legs = "Arcanum of Focus", feet = "Enchant Boots - Speed", weapon = "Enchant Weapon - Revelation", offhand = "Enchant Off-Hand - Superior Intellect" }, -- shadow-priest
  },
  SHAMAN = {
    { head = "Arcanum of Rapidity", neck = "Enchant Necklace - Spell Power", shoulder = "Chromatic Mantle of the Dawn", chest = "Mystic Rugged Armor Kit", wrist = "Enchant Bracer - Greater Spellpower", hands = "Enchant Gloves - Natural Power", legs = "Arcanum of Rapidity", feet = "Enchant Boots - Speed", weapon = "Enchant Weapon - Revelation", offhand = "Enchant Off-Hand - Superior Intellect" }, -- elemental-shaman
    { head = "Arcanum of Rapidity", neck = "Enchant Necklace - Strength", shoulder = "Chromatic Mantle of the Dawn", back = "Enchant Cloak - Agility", chest = "Enchant Chest - Greater Stats", wrist = "Enchant Bracer - Superior Strength", hands = "Enchant Gloves - Superior Strength", legs = "Arcanum of Rapidity", feet = "Enchant Boots - Speed", weapon = "Enchant 2H Weapon - Spellblasting" }, -- enhancement-shaman
    { head = "Lesser Arcanum of Voracity (Intellect)", neck = "Enchant Necklace - Healing Power", shoulder = "Chromatic Mantle of the Dawn", chest = "Enchant Chest - Major Intellect", wrist = "Enchant Bracer - Healing Power", hands = "Mystic Rugged Armor Kit", legs = "Lesser Arcanum of Voracity (Intellect)", feet = "Enchant Boots - Speed", weapon = "Enchant Weapon - Insight", offhand = "Enchant Off-Hand - Wisdom" }, -- restoration-shaman
  },
  MAGE = {
    { head = "Arcanum of Rapidity", neck = "Enchant Necklace - Spell Power", shoulder = "Chromatic Mantle of the Dawn", chest = "Enchant Chest - Major Intellect", wrist = "Enchant Bracer - Greater Spellpower", hands = "Enchant Gloves - Arcane Power", legs = "Arcanum of Rapidity", feet = "Enchant Boots - Speed", weapon = "Enchant Weapon - Revelation", offhand = "Enchant Off-Hand - Superior Intellect" }, -- arcane-mage
    { head = "Arcanum of Focus", neck = "Enchant Necklace - Spell Power", shoulder = "Chromatic Mantle of the Dawn", chest = "Mystic Rugged Armor Kit", wrist = "Enchant Bracer - Greater Spellpower", hands = "Enchant Gloves - Fire Power", legs = "Arcanum of Focus", feet = "Enchant Boots - Speed", weapon = "Enchant Weapon - Revelation", offhand = "Enchant Off-Hand - Superior Intellect" }, -- fire-mage
    { head = "Arcanum of Rapidity", neck = "Enchant Necklace - Spell Power", shoulder = "Chromatic Mantle of the Dawn", chest = "Mystic Rugged Armor Kit", wrist = "Enchant Bracer - Greater Spellpower", hands = "Enchant Gloves - Minor Haste", legs = "Arcanum of Rapidity", feet = "Enchant Boots - Speed", weapon = "Enchant Weapon - Revelation", offhand = "Enchant Off-Hand - Wisdom" }, -- frost-mage
  },
  WARLOCK = {
    { head = "Arcanum of Focus", neck = "Enchant Necklace - Spell Power", shoulder = "Chromatic Mantle of the Dawn", chest = "Mystic Rugged Armor Kit", wrist = "Enchant Bracer - Greater Spellpower", hands = "Enchant Gloves - Shadow Power", legs = "Arcanum of Focus", feet = "Enchant Boots - Speed", weapon = "Enchant Weapon - Revelation", offhand = "Enchant Off-Hand - Superior Intellect" }, -- affliction-warlock
    { head = "Arcanum of Focus", neck = "Enchant Necklace - Spell Power", shoulder = "Chromatic Mantle of the Dawn", chest = "Mystic Rugged Armor Kit", wrist = "Enchant Bracer - Greater Spellpower", hands = "Enchant Gloves - Fire Power", legs = "Arcanum of Focus", feet = "Enchant Boots - Speed", weapon = "Enchant Weapon - Revelation", offhand = "Enchant Off-Hand - Superior Intellect" }, -- demonology-warlock
    { head = "Arcanum of Focus", neck = "Enchant Necklace - Spell Power", shoulder = "Chromatic Mantle of the Dawn", chest = "Mystic Rugged Armor Kit", wrist = "Enchant Bracer - Greater Spellpower", hands = "Enchant Gloves - Fire Power", legs = "Arcanum of Focus", feet = "Enchant Boots - Speed", weapon = "Enchant Weapon - Revelation", offhand = "Enchant Off-Hand - Superior Intellect" }, -- destruction-warlock
  },
  DRUID = {
    { head = "Arcanum of Rapidity", neck = "Enchant Necklace - Spell Power", shoulder = "Chromatic Mantle of the Dawn", chest = "Mystic Rugged Armor Kit", wrist = "Enchant Bracer - Greater Spellpower", hands = "Enchant Gloves - Arcane Power", legs = "Arcanum of Rapidity", feet = "Enchant Boots - Speed", weapon = "Enchant Weapon - Revelation", offhand = "Enchant Off-Hand - Superior Intellect" }, -- balance-druid
    { head = "Lesser Arcanum of Voracity (Agility)", neck = "Enchant Necklace - Agility", shoulder = "Chromatic Mantle of the Dawn", back = "Enchant Cloak - Agility", chest = "Enchant Chest - Greater Stats", wrist = "Enchant Bracer - Superior Agility", hands = "Enchant Gloves - Superior Strength", legs = "Lesser Arcanum of Voracity (Agility)", feet = "Enchant Boots - Speed", weapon = "Enchant 2H Weapon - Superior Impact" }, -- feral-dps-druid
    { head = "Lesser Arcanum of Voracity (Spirit)", neck = "Enchant Necklace - Healing Power", shoulder = "Chromatic Mantle of the Dawn", chest = "Enchant Chest - Greater Stats", wrist = "Enchant Bracer - Superior Spirit", hands = "Mystic Rugged Armor Kit", legs = "Lesser Arcanum of Voracity (Spirit)", feet = "Enchant Boots - Speed", weapon = "Enchant Weapon - Insight", offhand = "Enchant Off-Hand - Excellent Spirit" }, -- restoration-druid
    { head = "Lesser Arcanum of Voracity (Stamina)", neck = "Enchant Necklace - Deflection", shoulder = "Chromatic Mantle of the Dawn", back = "Enchant Cloak - Superior Defense", chest = "Wild Leather Armor Kit", wrist = "Enchant Bracer - Superior Deflection", hands = "Wild Leather Armor Kit", legs = "Wild Leather Armor Kit", feet = "Enchant Boots - Speed", weapon = "Enchant Weapon - Crusader" }, -- feral-tank-druid
  },
}

-- banda (fase 1)
ns.PREP_ENCH_T1 = {
  WARRIOR = {
    { head = "Lesser Arcanum of Voracity (Strength)", neck = "Enchant Necklace - Strength", shoulder = "Chromatic Mantle of the Dawn", back = "Enchant Cloak - Agility", chest = "Enchant Chest - Greater Stats", wrist = "Enchant Bracer - Superior Strength", hands = "Enchant Gloves - Superior Strength", legs = "Lesser Arcanum of Voracity (Strength)", feet = "Enchant Boots - Speed", weapon = "Enchant Weapon - Crusader" }, -- arms-warrior
    { head = "Arcanum of Rapidity", neck = "Enchant Necklace - Strength", shoulder = "Chromatic Mantle of the Dawn", back = "Enchant Cloak - Agility", chest = "Enchant Chest - Greater Stats", wrist = "Enchant Bracer - Superior Strength", hands = "Enchant Gloves - Superior Strength", legs = "Arcanum of Rapidity", feet = "Enchant Boots - Speed", weapon = "Enchant Weapon - Crusader", offhand = "Enchant Weapon - Crusader" }, -- fury-warrior
    { head = "Lesser Arcanum of Constitution", neck = "Enchant Necklace - Agility", shoulder = "Chromatic Mantle of the Dawn", back = "Enchant Cloak - Agility", chest = "Wild Leather Armor Kit", wrist = "Enchant Bracer - Superior Stamina", hands = "Wild Leather Armor Kit", legs = "Wild Leather Armor Kit", feet = "Enchant Boots - Speed", weapon = "Enchant Weapon - Crusader", offhand = "Thorium Shield Spike" }, -- protection-warrior
  },
  PALADIN = {
    { head = "Lesser Arcanum of Voracity (Intellect)", neck = "Enchant Necklace - Healing Power", shoulder = "Chromatic Mantle of the Dawn", chest = "Enchant Chest - Major Intellect", wrist = "Enchant Bracer - Superior Intellect", hands = "Mystic Rugged Armor Kit", legs = "Lesser Arcanum of Voracity (Intellect)", feet = "Mystic Rugged Armor Kit", weapon = "Enchant Weapon - Revelation", offhand = "Enchant Shield - Critical Strike" }, -- holy-paladin
    { head = "Lesser Arcanum of Constitution", neck = "Enchant Necklace - Spell Power", shoulder = "Chromatic Mantle of the Dawn", back = "Enchant Cloak - Agility", chest = "Wild Leather Armor Kit", wrist = "Enchant Bracer - Greater Spellpower", hands = "Enchant Gloves - Holy Power", legs = "Wild Leather Armor Kit", feet = "Wild Leather Armor Kit", weapon = "Enchant Weapon - Spell Power", offhand = "Enchant Shield - Excellent Stamina" }, -- protection-paladin
    { head = "Arcanum of Rapidity", neck = "Enchant Necklace - Spell Power", shoulder = "Chromatic Mantle of the Dawn", back = "Enchant Cloak - Agility", chest = "Enchant Chest - Greater Stats", wrist = "Enchant Bracer - Greater Spellpower", hands = "Enchant Gloves - Holy Power", legs = "Arcanum of Rapidity", feet = "Enchant Boots - Greater Agility", weapon = "Enchant Weapon - Crusader" }, -- retribution-paladin
    { head = "Arcanum of Rapidity", neck = "Enchant Necklace - Spell Power", shoulder = "Chromatic Mantle of the Dawn", back = "Enchant Cloak - Agility", chest = "Enchant Chest - Greater Stats", wrist = "Enchant Bracer - Greater Spellpower", hands = "Enchant Gloves - Superior Strength", legs = "Arcanum of Rapidity", feet = "Mystic Rugged Armor Kit", weapon = "Enchant 2H Weapon - Spellblasting" }, -- shockadin-paladin
  },
  HUNTER = {
    { head = "Lesser Arcanum of Voracity (Agility)", neck = "Enchant Necklace - Agility", shoulder = "Chromatic Mantle of the Dawn", back = "Enchant Cloak - Agility", chest = "Enchant Chest - Greater Stats", wrist = "Enchant Bracer - Superior Agility", hands = "Enchant Gloves - Greater Agility", legs = "Lesser Arcanum of Voracity (Agility)", feet = "Enchant Boots - Speed", weapon = "Enchant 2H Weapon - Agility", ranged = "SAF-T Ultra Precision Scope" }, -- beast-mastery-hunter
    { head = "Lesser Arcanum of Voracity (Agility)", neck = "Enchant Necklace - Agility", shoulder = "Chromatic Mantle of the Dawn", back = "Enchant Cloak - Agility", chest = "Enchant Chest - Greater Stats", wrist = "Enchant Bracer - Superior Agility", hands = "Enchant Gloves - Greater Agility", legs = "Lesser Arcanum of Voracity (Agility)", feet = "Enchant Boots - Speed", weapon = "Enchant 2H Weapon - Agility", ranged = "SAF-T Ultra Precision Scope" }, -- marksmanship-hunter
    { head = "Lesser Arcanum of Voracity (Agility)", neck = "Enchant Necklace - Agility", shoulder = "Chromatic Mantle of the Dawn", back = "Enchant Cloak - Agility", chest = "Enchant Chest - Greater Stats", wrist = "Enchant Bracer - Superior Agility", hands = "Enchant Gloves - Greater Agility", legs = "Lesser Arcanum of Voracity (Agility)", feet = "Enchant Boots - Speed", weapon = "Enchant 2H Weapon - Agility", ranged = "SAF-T Ultra Precision Scope" }, -- survival-hunter
    { head = "Arcanum of Rapidity", neck = "Enchant Necklace - Agility", shoulder = "Chromatic Mantle of the Dawn", back = "Enchant Cloak - Agility", chest = "Enchant Chest - Greater Stats", wrist = "Enchant Bracer - Superior Agility", hands = "Enchant Gloves - Greater Agility", legs = "Arcanum of Rapidity", feet = "Enchant Boots - Speed", weapon = "Enchant Weapon - Fiery Weapon", offhand = "Enchant Weapon - Agility", ranged = "SAF-T Ultra Precision Scope" }, -- survival-melee-hunter
  },
  ROGUE = {
    { head = "Lesser Arcanum of Voracity (Agility)", neck = "Enchant Necklace - Agility", shoulder = "Chromatic Mantle of the Dawn", back = "Enchant Cloak - Agility", chest = "Enchant Chest - Greater Stats", wrist = "Enchant Bracer - Superior Agility", hands = "Enchant Gloves - Greater Agility", legs = "Lesser Arcanum of Voracity (Agility)", feet = "Enchant Boots - Speed", weapon = "Enchant Weapon - Crusader", offhand = "Enchant Weapon - Crusader" }, -- assassination-rogue
    { head = "Lesser Arcanum of Voracity (Agility)", neck = "Enchant Necklace - Agility", shoulder = "Chromatic Mantle of the Dawn", back = "Enchant Cloak - Agility", chest = "Enchant Chest - Greater Stats", wrist = "Enchant Bracer - Superior Agility", hands = "Enchant Gloves - Greater Agility", legs = "Lesser Arcanum of Voracity (Agility)", feet = "Enchant Boots - Speed", weapon = "Enchant Weapon - Crusader", offhand = "Enchant Weapon - Crusader" }, -- combat-rogue
    { head = "Lesser Arcanum of Voracity (Agility)", neck = "Enchant Necklace - Agility", shoulder = "Chromatic Mantle of the Dawn", back = "Enchant Cloak - Agility", chest = "Enchant Chest - Greater Stats", wrist = "Enchant Bracer - Superior Agility", hands = "Enchant Gloves - Greater Agility", legs = "Lesser Arcanum of Voracity (Agility)", feet = "Enchant Boots - Speed", weapon = "Enchant Weapon - Crusader", offhand = "Enchant Weapon - Crusader" }, -- subtlety-rogue
  },
  PRIEST = {
    { head = "Lesser Arcanum of Voracity (Spirit)", neck = "Enchant Necklace - Healing Power", shoulder = "Chromatic Mantle of the Dawn", chest = "Enchant Chest - Greater Stats", wrist = "Enchant Bracer - Healing Power", hands = "Mystic Rugged Armor Kit", legs = "Lesser Arcanum of Voracity (Spirit)", feet = "Enchant Boots - Speed", weapon = "Enchant Weapon - Insight", offhand = "Enchant Off-Hand - Excellent Spirit" }, -- discipline-priest
    { head = "Lesser Arcanum of Voracity (Spirit)", neck = "Enchant Necklace - Healing Power", shoulder = "Chromatic Mantle of the Dawn", chest = "Enchant Chest - Greater Stats", wrist = "Enchant Bracer - Healing Power", hands = "Mystic Rugged Armor Kit", legs = "Lesser Arcanum of Voracity (Spirit)", feet = "Enchant Boots - Speed", weapon = "Enchant Weapon - Insight", offhand = "Enchant Off-Hand - Excellent Spirit" }, -- holy-priest
    { head = "Arcanum of Focus", neck = "Enchant Necklace - Spell Power", shoulder = "Chromatic Mantle of the Dawn", chest = "Mystic Rugged Armor Kit", wrist = "Enchant Bracer - Greater Spellpower", hands = "Enchant Gloves - Shadow Power", legs = "Arcanum of Focus", feet = "Enchant Boots - Speed", weapon = "Enchant 2H Weapon - Spellblasting" }, -- shadow-priest
  },
  SHAMAN = {
    { head = "Arcanum of Rapidity", neck = "Enchant Necklace - Spell Power", shoulder = "Chromatic Mantle of the Dawn", chest = "Mystic Rugged Armor Kit", wrist = "Enchant Bracer - Greater Spellpower", hands = "Enchant Gloves - Natural Power", legs = "Arcanum of Rapidity", feet = "Enchant Boots - Speed", weapon = "Enchant Weapon - Revelation", offhand = "Enchant Shield - Critical Strike" }, -- elemental-shaman
    { head = "Arcanum of Rapidity", neck = "Enchant Necklace - Strength", shoulder = "Chromatic Mantle of the Dawn", back = "Enchant Cloak - Agility", chest = "Enchant Chest - Greater Stats", wrist = "Enchant Bracer - Greater Spellpower", hands = "Enchant Gloves - Superior Strength", legs = "Arcanum of Rapidity", feet = "Enchant Boots - Speed", weapon = "Enchant 2H Weapon - Spellblasting" }, -- enhancement-shaman
    { head = "Lesser Arcanum of Voracity (Intellect)", neck = "Enchant Necklace - Healing Power", shoulder = "Chromatic Mantle of the Dawn", chest = "Enchant Chest - Major Intellect", wrist = "Enchant Bracer - Healing Power", hands = "Mystic Rugged Armor Kit", legs = "Lesser Arcanum of Voracity (Intellect)", feet = "Enchant Boots - Speed", weapon = "Enchant Weapon - Insight", offhand = "Enchant Off-Hand - Excellent Spirit" }, -- restoration-shaman
  },
  MAGE = {
    { head = "Arcanum of Rapidity", neck = "Enchant Necklace - Spell Power", shoulder = "Chromatic Mantle of the Dawn", chest = "Enchant Chest - Major Intellect", wrist = "Enchant Bracer - Greater Spellpower", hands = "Enchant Gloves - Arcane Power", legs = "Arcanum of Rapidity", feet = "Enchant Boots - Speed", weapon = "Enchant 2H Weapon - Spellblasting" }, -- arcane-mage
    { head = "Arcanum of Focus", neck = "Enchant Necklace - Spell Power", shoulder = "Chromatic Mantle of the Dawn", chest = "Mystic Rugged Armor Kit", wrist = "Enchant Bracer - Greater Spellpower", hands = "Enchant Gloves - Fire Power", legs = "Arcanum of Focus", feet = "Enchant Boots - Speed", weapon = "Enchant 2H Weapon - Spellblasting" }, -- fire-mage
    { head = "Arcanum of Rapidity", neck = "Enchant Necklace - Spell Power", shoulder = "Chromatic Mantle of the Dawn", chest = "Mystic Rugged Armor Kit", wrist = "Enchant Bracer - Greater Spellpower", hands = "Enchant Gloves - Minor Haste", legs = "Arcanum of Rapidity", feet = "Enchant Boots - Speed", weapon = "Enchant 2H Weapon - Spellblasting" }, -- frost-mage
  },
  WARLOCK = {
    { head = "Arcanum of Focus", neck = "Enchant Necklace - Spell Power", shoulder = "Chromatic Mantle of the Dawn", chest = "Mystic Rugged Armor Kit", wrist = "Enchant Bracer - Greater Spellpower", hands = "Enchant Gloves - Shadow Power", legs = "Arcanum of Focus", feet = "Enchant Boots - Speed", weapon = "Enchant 2H Weapon - Spellblasting" }, -- affliction-warlock
    { head = "Arcanum of Focus", neck = "Enchant Necklace - Spell Power", shoulder = "Chromatic Mantle of the Dawn", chest = "Mystic Rugged Armor Kit", wrist = "Enchant Bracer - Greater Spellpower", hands = "Enchant Gloves - Fire Power", legs = "Arcanum of Focus", feet = "Enchant Boots - Speed", weapon = "Enchant 2H Weapon - Spellblasting" }, -- demonology-warlock
    { head = "Arcanum of Focus", neck = "Enchant Necklace - Spell Power", shoulder = "Chromatic Mantle of the Dawn", chest = "Mystic Rugged Armor Kit", wrist = "Enchant Bracer - Greater Spellpower", hands = "Enchant Gloves - Fire Power", legs = "Arcanum of Focus", feet = "Enchant Boots - Speed", weapon = "Enchant 2H Weapon - Spellblasting" }, -- destruction-warlock
  },
  DRUID = {
    { head = "Arcanum of Rapidity", neck = "Enchant Necklace - Spell Power", shoulder = "Chromatic Mantle of the Dawn", chest = "Mystic Rugged Armor Kit", wrist = "Enchant Bracer - Greater Spellpower", hands = "Enchant Gloves - Arcane Power", legs = "Arcanum of Rapidity", feet = "Enchant Boots - Speed", weapon = "Enchant 2H Weapon - Spellblasting" }, -- balance-druid
    { head = "Lesser Arcanum of Voracity (Agility)", neck = "Enchant Necklace - Agility", shoulder = "Chromatic Mantle of the Dawn", back = "Enchant Cloak - Agility", chest = "Enchant Chest - Greater Stats", wrist = "Enchant Bracer - Superior Agility", hands = "Enchant Gloves - Superior Strength", legs = "Lesser Arcanum of Voracity (Agility)", feet = "Enchant Boots - Speed", weapon = "Enchant 2H Weapon - Superior Impact" }, -- feral-dps-druid
    { head = "Lesser Arcanum of Voracity (Spirit)", neck = "Enchant Necklace - Healing Power", shoulder = "Chromatic Mantle of the Dawn", chest = "Enchant Chest - Greater Stats", wrist = "Enchant Bracer - Superior Spirit", hands = "Mystic Rugged Armor Kit", legs = "Lesser Arcanum of Voracity (Spirit)", feet = "Enchant Boots - Speed", weapon = "Enchant Weapon - Insight", offhand = "Enchant Off-Hand - Excellent Spirit" }, -- restoration-druid
    { head = "Lesser Arcanum of Voracity (Stamina)", neck = "Enchant Necklace - Deflection", shoulder = "Chromatic Mantle of the Dawn", back = "Enchant Cloak - Superior Defense", chest = "Wild Leather Armor Kit", wrist = "Enchant Bracer - Superior Deflection", hands = "Wild Leather Armor Kit", legs = "Wild Leather Armor Kit", feet = "Enchant Boots - Speed", weapon = "Enchant Weapon - Crusader" }, -- feral-tank-druid
  },
}

-- effect = ID del enlace de objeto, enchantsData de WoW Forever.
ns.PREP_ENCH_IDS = {
  ["Arcanum of Focus"] = { s = 22844, effect = 2544 },
  ["Arcanum of Rapidity"] = { s = 22840, effect = 2543 },
  ["Chromatic Mantle of the Dawn"] = { s = 22599, effect = 2488 },
  ["Enchant 2H Weapon - Agility"] = { s = 27837, effect = 2646 },
  ["Enchant 2H Weapon - Spellblasting"] = { s = 1219580, effect = 7662 },
  ["Enchant 2H Weapon - Superior Impact"] = { s = 20030, effect = 1896 },
  ["Enchant Boots - Greater Agility"] = { s = 20023, effect = 1887 },
  ["Enchant Boots - Speed"] = { s = 1328948, effect = 8737 },
  ["Enchant Bracer - Greater Spellpower"] = { s = 1220624, effect = 7665 },
  ["Enchant Bracer - Healing Power"] = { s = 23802, effect = 2566 },
  ["Enchant Bracer - Superior Agility"] = { s = 1248599, effect = 7656 },
  ["Enchant Bracer - Superior Deflection"] = { s = 1248665, effect = 8214 },
  ["Enchant Bracer - Superior Intellect"] = { s = 1248661, effect = 1901 },
  ["Enchant Bracer - Superior Spirit"] = { s = 20009, effect = 1884 },
  ["Enchant Bracer - Superior Stamina"] = { s = 20011, effect = 1886 },
  ["Enchant Bracer - Superior Strength"] = { s = 20010, effect = 1885 },
  ["Enchant Chest - Greater Stats"] = { s = 20025, effect = 1891 },
  ["Enchant Chest - Major Intellect"] = { s = 20028, effect = 1893 },
  ["Enchant Cloak - Agility"] = { s = 1219587, effect = 7667 },
  ["Enchant Cloak - Superior Defense"] = { s = 20015, effect = 1889 },
  ["Enchant Gloves - Arcane Power"] = { s = 1213626, effect = 7647 },
  ["Enchant Gloves - Fire Power"] = { s = 25078, effect = 2616 },
  ["Enchant Gloves - Greater Agility"] = { s = 20012, effect = 8206 },
  ["Enchant Gloves - Holy Power"] = { s = 1213622, effect = 7646 },
  ["Enchant Gloves - Minor Haste"] = { s = 13948, effect = 931 },
  ["Enchant Gloves - Natural Power"] = { s = 1248645, effect = 8213 },
  ["Enchant Gloves - Shadow Power"] = { s = 25073, effect = 2614 },
  ["Enchant Gloves - Superior Strength"] = { s = 1248640, effect = 2563 },
  ["Enchant Necklace - Agility"] = { s = 1249059, effect = 904 },
  ["Enchant Necklace - Deflection"] = { s = 1249060, effect = 925 },
  ["Enchant Necklace - Healing Power"] = { s = 1249058, effect = 8219 },
  ["Enchant Necklace - Spell Power"] = { s = 1249057, effect = 8218 },
  ["Enchant Necklace - Strength"] = { s = 1249019, effect = 856 },
  ["Enchant Off-Hand - Excellent Spirit"] = { s = 1219578, effect = 7660 },
  ["Enchant Off-Hand - Superior Intellect"] = { s = 1219577, effect = 7659 },
  ["Enchant Off-Hand - Wisdom"] = { s = 1219579, effect = 7661 },
  ["Enchant Shield - Critical Strike"] = { s = 1220623, effect = 7664 },
  ["Enchant Shield - Excellent Stamina"] = { s = 1219581, effect = 7663 },
  ["Enchant Weapon - Agility"] = { s = 23800, effect = 2564 },
  ["Enchant Weapon - Crusader"] = { s = 20034, effect = 1900 },
  ["Enchant Weapon - Fiery Weapon"] = { s = 13898, effect = 803 },
  ["Enchant Weapon - Insight"] = { s = 1248757, effect = 8216 },
  ["Enchant Weapon - Revelation"] = { s = 1248805, effect = 8217 },
  ["Enchant Weapon - Spell Power"] = { s = 22749, effect = 2504 },
  ["Lesser Arcanum of Constitution"] = { s = 15389, effect = 1503 },
  ["Lesser Arcanum of Voracity (Agility)"] = { s = 15402, effect = 1508 },
  ["Lesser Arcanum of Voracity (Intellect)"] = { s = 15404, effect = 1509 },
  ["Lesser Arcanum of Voracity (Spirit)"] = { s = 15406, effect = 1510 },
  ["Lesser Arcanum of Voracity (Stamina)"] = { s = 15400, effect = 1507 },
  ["Lesser Arcanum of Voracity (Strength)"] = { s = 15397, effect = 1506 },
  ["Mystic Rugged Armor Kit"] = { s = 1254770, effect = 8492 },
  ["SAF-T Ultra Precision Scope"] = { s = 1307050, effect = 8720 },
  ["Thorium Shield Spike"] = { s = 16623, effect = 1704 },
  ["Wild Leather Armor Kit"] = { s = 1306907, effect = 8719 },
}
