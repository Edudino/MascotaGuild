-- Guild Helper - encantamientos recomendados por clase y spec para Guild > Preparacion.
-- GENERADO por tools/prep/encantamientos.py con las listas de BiS de WoW Forever de wowtbc.gg (lista pre-raid de
-- cada spec): no se edita a mano. Los nombres van en ingles como los da la fuente (el juego pone el de tu idioma);
-- s = hechizo del encantamiento (nombre, icono y tooltip).
local _, ns = ...

ns.PREP_ENCH = {
  WARRIOR = {
    { head = "Lesser Arcanum of Voracity (Strength)", neck = "Enchant Necklace - Strength", back = "Enchant Cloak - Agility", chest = "Enchant Chest - Greater Stats", wrist = "Enchant Bracer - Superior Strength", hands = "Enchant Gloves - Greater Strength", legs = "Lesser Arcanum of Voracity (Strength)", feet = "Enchant Boots - Greater Agility", weapon = "Enchant Weapon - Crusader" }, -- arms-warrior
    { head = "Arcanum of Rapidity", neck = "Enchant Necklace - Strength", back = "Enchant Cloak - Agility", chest = "Enchant Chest - Greater Stats", wrist = "Enchant Bracer - Superior Strength", hands = "Enchant Gloves - Greater Strength", legs = "Arcanum of Rapidity", feet = "Enchant Boots - Greater Agility", weapon = "Enchant Weapon - Crusader", offhand = "Enchant Weapon - Crusader" }, -- fury-warrior
    { head = "Lesser Arcanum of Voracity (Stamina)", neck = "Enchant Necklace - Agility", back = "Enchant Cloak - Agility", chest = "Enchant Chest - Major Stamina", wrist = "Enchant Bracer - Superior Stamina", hands = "Enchant Gloves - Greater Strength", legs = "Lesser Arcanum of Voracity (Stamina)", feet = "Enchant Boots - Greater Stamina", weapon = "Enchant Weapon - Crusader", offhand = "Enchant Shield - Excellent Stamina" }, -- protection-warrior
  },
  PALADIN = {
    { head = "Lesser Arcanum of Voracity (Intellect)", neck = "Enchant Necklace - Healing Power", chest = "Enchant Chest - Superior Intellect", wrist = "Enchant Bracer - Healing Power", hands = "Mystic Rugged Armor Kit", legs = "Lesser Arcanum of Voracity (Intellect)", feet = "Mystic Rugged Armor Kit", weapon = "Enchant Weapon - Insight", offhand = "Enchant Off-Hand - Wisdom" }, -- holy-paladin
    { head = "Lesser Arcanum of Constitution", neck = "Enchant Necklace - Spell Power", back = "Enchant Cloak - Superior Defense", chest = "Mystic Rugged Armor Kit", wrist = "Enchant Bracer - Greater Spellpower", hands = "Mystic Rugged Armor Kit", legs = "Lesser Arcanum of Constitution", feet = "Mystic Rugged Armor Kit", weapon = "Enchant Weapon - Crusader", offhand = "Enchant Shield - Excellent Stamina" }, -- protection-paladin
    { head = "Lesser Arcanum of Voracity (Strength)", neck = "Enchant Necklace - Strength", back = "Enchant Cloak - Agility", chest = "Enchant Chest - Greater Stats", wrist = "Enchant Bracer - Greater Spellpower", hands = "Enchant Gloves - Greater Strength", legs = "Lesser Arcanum of Voracity (Strength)", feet = "Enchant Boots - Greater Agility", weapon = "Enchant Weapon - Crusader" }, -- retribution-paladin
    { head = "Arcanum of Rapidity", neck = "Enchant Necklace - Spell Power", back = "Enchant Cloak - Agility", chest = "Enchant Chest - Greater Stats", wrist = "Enchant Bracer - Greater Spellpower", hands = "Enchant Gloves - Greater Strength", legs = "Arcanum of Rapidity", feet = "Mystic Rugged Armor Kit", weapon = "Enchant Weapon - Crusader" }, -- shockadin-paladin
  },
  HUNTER = {
    { head = "Arcanum of Rapidity", neck = "Enchant Necklace - Agility", back = "Enchant Cloak - Agility", chest = "Enchant Chest - Greater Stats", wrist = "Enchant Bracer - Superior Agility", hands = "Enchant Gloves - Greater Agility", legs = "Arcanum of Rapidity", feet = "Enchant Boots - Greater Agility", weapon = "Enchant 2H Weapon - Agility", ranged = "SAF-T Ultra Precision Scope" }, -- beast-mastery-hunter
    { head = "Lesser Arcanum of Voracity (Agility)", neck = "Enchant Necklace - Agility", back = "Enchant Cloak - Agility", chest = "Enchant Chest - Greater Stats", wrist = "Enchant Bracer - Superior Agility", hands = "Enchant Gloves - Greater Agility", legs = "Lesser Arcanum of Voracity (Agility)", feet = "Enchant Boots - Greater Agility", weapon = "Enchant 2H Weapon - Agility", ranged = "SAF-T Ultra Precision Scope" }, -- marksmanship-hunter
    { head = "Lesser Arcanum of Voracity (Agility)", neck = "Enchant Necklace - Agility", back = "Enchant Cloak - Agility", chest = "Enchant Chest - Greater Stats", wrist = "Enchant Bracer - Superior Agility", hands = "Enchant Gloves - Greater Agility", legs = "Lesser Arcanum of Voracity (Agility)", feet = "Enchant Boots - Greater Agility", weapon = "Enchant 2H Weapon - Agility", ranged = "SAF-T Ultra Precision Scope" }, -- survival-hunter
    { head = "Lesser Arcanum of Voracity (Agility)", neck = "Enchant Necklace - Agility", back = "Enchant Cloak - Agility", chest = "Enchant Chest - Greater Stats", wrist = "Enchant Bracer - Superior Agility", hands = "Enchant Gloves - Greater Agility", legs = "Lesser Arcanum of Voracity (Agility)", feet = "Enchant Boots - Greater Agility", weapon = "Enchant Weapon - Crusader", offhand = "Enchant Weapon - Agility", ranged = "SAF-T Ultra Precision Scope" }, -- survival-melee-hunter
  },
  ROGUE = {
    { head = "Lesser Arcanum of Voracity (Agility)", neck = "Enchant Necklace - Agility", back = "Enchant Cloak - Agility", chest = "Enchant Chest - Greater Stats", wrist = "Enchant Bracer - Superior Agility", hands = "Enchant Gloves - Greater Agility", legs = "Lesser Arcanum of Voracity (Agility)", feet = "Enchant Boots - Greater Agility", weapon = "Enchant Weapon - Crusader", offhand = "Enchant Weapon - Crusader" }, -- assassination-rogue
    { head = "Lesser Arcanum of Voracity (Agility)", neck = "Enchant Necklace - Agility", back = "Enchant Cloak - Agility", chest = "Enchant Chest - Greater Stats", wrist = "Enchant Bracer - Superior Agility", hands = "Enchant Gloves - Greater Agility", legs = "Lesser Arcanum of Voracity (Agility)", feet = "Enchant Boots - Greater Agility", weapon = "Enchant Weapon - Crusader", offhand = "Enchant Weapon - Crusader" }, -- combat-rogue
    { head = "Lesser Arcanum of Voracity (Agility)", neck = "Enchant Necklace - Agility", back = "Enchant Cloak - Agility", chest = "Enchant Chest - Greater Stats", wrist = "Enchant Bracer - Superior Agility", hands = "Enchant Gloves - Greater Agility", legs = "Lesser Arcanum of Voracity (Agility)", feet = "Enchant Boots - Greater Agility", weapon = "Enchant Weapon - Crusader", offhand = "Enchant Weapon - Crusader" }, -- subtlety-rogue
  },
  PRIEST = {
    { head = "Lesser Arcanum of Voracity (Spirit)", neck = "Enchant Necklace - Healing Power", chest = "Enchant Chest - Greater Stats", wrist = "Enchant Bracer - Healing Power", hands = "Mystic Rugged Armor Kit", legs = "Lesser Arcanum of Voracity (Spirit)", feet = "Enchant Boots - Spirit", weapon = "Enchant Weapon - Insight", offhand = "Enchant Off-Hand - Wisdom" }, -- discipline-priest
    { head = "Lesser Arcanum of Voracity (Spirit)", neck = "Enchant Necklace - Healing Power", chest = "Enchant Chest - Greater Stats", wrist = "Enchant Bracer - Healing Power", hands = "Mystic Rugged Armor Kit", legs = "Lesser Arcanum of Voracity (Spirit)", feet = "Enchant Boots - Spirit", weapon = "Enchant Weapon - Insight", offhand = "Enchant Off-Hand - Wisdom" }, -- holy-priest
    { head = "Arcanum of Focus", neck = "Enchant Necklace - Spell Power", chest = "Mystic Rugged Armor Kit", wrist = "Enchant Bracer - Greater Spellpower", hands = "Mystic Rugged Armor Kit", legs = "Arcanum of Focus", feet = "Mystic Rugged Armor Kit", weapon = "Enchant Weapon - Revelation", offhand = "Enchant Off-Hand - Wisdom" }, -- shadow-priest
  },
  SHAMAN = {
    { head = "Arcanum of Focus", neck = "Enchant Necklace - Spell Power", chest = "Mystic Rugged Armor Kit", wrist = "Enchant Bracer - Greater Spellpower", hands = "Mystic Rugged Armor Kit", legs = "Arcanum of Focus", feet = "Mystic Rugged Armor Kit", weapon = "Enchant Weapon - Revelation", offhand = "Enchant Off-Hand - Wisdom" }, -- elemental-shaman
    { head = "Arcanum of Rapidity", neck = "Enchant Necklace - Strength", back = "Enchant Cloak - Agility", chest = "Enchant Chest - Greater Stats", wrist = "Enchant Bracer - Superior Strength", hands = "Enchant Gloves - Greater Strength", legs = "Arcanum of Rapidity", feet = "Enchant Boots - Greater Agility", weapon = "Enchant Weapon - Crusader" }, -- enhancement-shaman
    { head = "Lesser Arcanum of Voracity (Intellect)", neck = "Enchant Necklace - Healing Power", chest = "Enchant Chest - Superior Intellect", wrist = "Enchant Bracer - Healing Power", hands = "Mystic Rugged Armor Kit", legs = "Lesser Arcanum of Voracity (Intellect)", feet = "Mystic Rugged Armor Kit", weapon = "Enchant Weapon - Insight", offhand = "Enchant Off-Hand - Wisdom" }, -- restoration-shaman
  },
  MAGE = {
    { head = "Arcanum of Focus", neck = "Enchant Necklace - Spell Power", chest = "Enchant Chest - Superior Intellect", wrist = "Enchant Bracer - Greater Spellpower", hands = "Mystic Rugged Armor Kit", legs = "Arcanum of Focus", feet = "Mystic Rugged Armor Kit", weapon = "Enchant Weapon - Revelation", offhand = "Enchant Off-Hand - Wisdom" }, -- arcane-mage
    { head = "Arcanum of Focus", neck = "Enchant Necklace - Spell Power", chest = "Mystic Rugged Armor Kit", wrist = "Enchant Bracer - Greater Spellpower", hands = "Mystic Rugged Armor Kit", legs = "Arcanum of Focus", feet = "Mystic Rugged Armor Kit", weapon = "Enchant Weapon - Revelation", offhand = "Enchant Off-Hand - Wisdom" }, -- fire-mage
    { head = "Arcanum of Focus", neck = "Enchant Necklace - Spell Power", chest = "Mystic Rugged Armor Kit", wrist = "Enchant Bracer - Greater Spellpower", hands = "Mystic Rugged Armor Kit", legs = "Arcanum of Focus", feet = "Mystic Rugged Armor Kit", weapon = "Enchant Weapon - Revelation", offhand = "Enchant Off-Hand - Wisdom" }, -- frost-mage
  },
  WARLOCK = {
    { head = "Arcanum of Focus", neck = "Enchant Necklace - Spell Power", chest = "Mystic Rugged Armor Kit", wrist = "Enchant Bracer - Greater Spellpower", hands = "Mystic Rugged Armor Kit", legs = "Arcanum of Focus", feet = "Mystic Rugged Armor Kit", weapon = "Enchant Weapon - Revelation", offhand = "Enchant Off-Hand - Wisdom" }, -- affliction-warlock
    { head = "Arcanum of Focus", neck = "Enchant Necklace - Spell Power", chest = "Mystic Rugged Armor Kit", wrist = "Enchant Bracer - Greater Spellpower", hands = "Mystic Rugged Armor Kit", legs = "Arcanum of Focus", feet = "Mystic Rugged Armor Kit", weapon = "Enchant Weapon - Revelation", offhand = "Enchant Off-Hand - Wisdom" }, -- demonology-warlock
    { head = "Arcanum of Focus", neck = "Enchant Necklace - Spell Power", chest = "Mystic Rugged Armor Kit", wrist = "Enchant Bracer - Greater Spellpower", hands = "Mystic Rugged Armor Kit", legs = "Arcanum of Focus", feet = "Mystic Rugged Armor Kit", weapon = "Enchant Weapon - Revelation", offhand = "Enchant Off-Hand - Wisdom" }, -- destruction-warlock
  },
  DRUID = {
    { head = "Arcanum of Focus", neck = "Enchant Necklace - Spell Power", chest = "Mystic Rugged Armor Kit", wrist = "Enchant Bracer - Greater Spellpower", hands = "Mystic Rugged Armor Kit", legs = "Arcanum of Focus", feet = "Mystic Rugged Armor Kit", weapon = "Enchant Weapon - Revelation", offhand = "Enchant Off-Hand - Wisdom" }, -- balance-druid
    { head = "Lesser Arcanum of Voracity (Agility)", neck = "Enchant Necklace - Agility", back = "Enchant Cloak - Agility", chest = "Enchant Chest - Greater Stats", wrist = "Enchant Bracer - Superior Agility", hands = "Enchant Gloves - Greater Agility", legs = "Lesser Arcanum of Voracity (Agility)", feet = "Enchant Boots - Greater Agility", weapon = "Enchant 2H Weapon - Agility" }, -- feral-dps-druid
    { head = "Lesser Arcanum of Voracity (Spirit)", neck = "Enchant Necklace - Healing Power", chest = "Enchant Chest - Greater Stats", wrist = "Enchant Bracer - Superior Spirit", hands = "Mystic Rugged Armor Kit", legs = "Lesser Arcanum of Voracity (Spirit)", feet = "Enchant Boots - Spirit", weapon = "Enchant Weapon - Mighty Spirit", offhand = "Enchant Off-Hand - Wisdom" }, -- restoration-druid
    { head = "Lesser Arcanum of Constitution", neck = "Enchant Necklace - Strength", back = "Enchant Cloak - Superior Defense", chest = "Enchant Chest - Major Stamina", wrist = "Enchant Bracer - Superior Deflection", hands = "Rugged Armor Kit", legs = "Lesser Arcanum of Constitution", feet = "Rugged Armor Kit", weapon = "Enchant 2H Weapon - Agility" }, -- feral-tank-druid
  },
}

ns.PREP_ENCH_IDS = {
  ["Arcanum of Focus"] = { s = 22844 },
  ["Arcanum of Rapidity"] = { s = 22840 },
  ["Enchant 2H Weapon - Agility"] = { s = 27837 },
  ["Enchant Boots - Greater Agility"] = { s = 20023 },
  ["Enchant Boots - Greater Stamina"] = { s = 20020 },
  ["Enchant Boots - Spirit"] = { s = 20024 },
  ["Enchant Bracer - Greater Spellpower"] = { s = 1220624 },
  ["Enchant Bracer - Healing Power"] = { s = 23802 },
  ["Enchant Bracer - Superior Agility"] = { s = 1248599 },
  ["Enchant Bracer - Superior Deflection"] = { s = 1248665 },
  ["Enchant Bracer - Superior Spirit"] = { s = 20009 },
  ["Enchant Bracer - Superior Stamina"] = { s = 20011 },
  ["Enchant Bracer - Superior Strength"] = { s = 20010 },
  ["Enchant Chest - Greater Stats"] = { s = 20025 },
  ["Enchant Chest - Major Stamina"] = { s = 20026 },
  ["Enchant Chest - Superior Intellect"] = { s = 13917 },
  ["Enchant Cloak - Agility"] = { s = 1219587 },
  ["Enchant Cloak - Superior Defense"] = { s = 20015 },
  ["Enchant Gloves - Greater Agility"] = { s = 20012 },
  ["Enchant Gloves - Greater Strength"] = { s = 20013 },
  ["Enchant Necklace - Agility"] = { s = 1249059 },
  ["Enchant Necklace - Healing Power"] = { s = 1249058 },
  ["Enchant Necklace - Spell Power"] = { s = 1249057 },
  ["Enchant Necklace - Strength"] = { s = 1249019 },
  ["Enchant Off-Hand - Wisdom"] = { s = 1219579 },
  ["Enchant Shield - Excellent Stamina"] = { s = 1219581 },
  ["Enchant Weapon - Agility"] = { s = 23800 },
  ["Enchant Weapon - Crusader"] = { s = 20034 },
  ["Enchant Weapon - Insight"] = { s = 1248757 },
  ["Enchant Weapon - Mighty Spirit"] = { s = 23803 },
  ["Enchant Weapon - Revelation"] = { s = 1248805 },
  ["Lesser Arcanum of Constitution"] = { s = 15389 },
  ["Lesser Arcanum of Voracity (Agility)"] = { s = 15402 },
  ["Lesser Arcanum of Voracity (Intellect)"] = { s = 15404 },
  ["Lesser Arcanum of Voracity (Spirit)"] = { s = 15406 },
  ["Lesser Arcanum of Voracity (Stamina)"] = { s = 15400 },
  ["Lesser Arcanum of Voracity (Strength)"] = { s = 15397 },
  ["Mystic Rugged Armor Kit"] = { s = 1254770 },
  ["Rugged Armor Kit"] = { s = 19057 },
  ["SAF-T Ultra Precision Scope"] = { s = 1307050 },
}
