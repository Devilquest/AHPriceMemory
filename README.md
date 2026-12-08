<div align="center">

# AH Price Memory

**Remembers and auto-fills Auction House prices per item and stack size for World of Warcraft Vanilla 1.12.**

[![Version](https://img.shields.io/badge/version-1.0.0-blue.svg)](#changelog)
[![License: MIT](https://img.shields.io/badge/License-MIT-f59e0b.svg)](LICENSE)
![WoW Version](https://img.shields.io/badge/WoW-1.12.x-orange.svg)

</div>

---

## Table of Contents
- [About the Project](#about-the-project)
- [Key Features](#key-features)
- [Installation](#installation)
- [Requirements](#requirements)
- [Usage](#usage)
- [How It Works](#how-it-works)
- [Data Storage](#data-storage)
- [Troubleshooting](#troubleshooting)
- [Known Limitations](#known-limitations)
- [Credits & Contact](#credits-and-contact)
- [Changelog](#changelog)
- [License](#license)

---

## About the Project

AH Price Memory is a standalone World of Warcraft Vanilla (1.12.x) addon that remembers Starting Bid and Buyout prices for each item and exact stack size, and populates them when placing matching items in the Auction House. It maintains consistent pricing across different stack sizes and shares saved prices across all characters on the account.

---

## Key Features
- **Automatic Price Memory**: Saves Starting Bid and Buyout prices for each item and stack size.
- **Auction Slot Auto-Fill**: Populates prices when placing items in the auction slot.
- **Stack Size Awareness**: Remembers separate prices for different stack sizes (e.g., singles vs. stacks of 20).
- **Account-Wide Database**: Shares the same price history across all characters on the account.
- **Toggle Controls**: Enables or disables auto-fill and chat info messages independently.
- **Database Browser**: Views, searches, sorts, and filters all saved prices:
  - Search by item name or item ID.
  - Sort by ID, name, bid price, buyout price, or rarity.
  - Filter by item quality.
  - Virtual scrolling handles large datasets without excessive UI frames.
- **Per-Character Settings**: Saves auto-fill and message preferences independently per character.

---

## Installation

### Method 1: Direct Download (Recommended)
1. Click the **`<> Code`** button at the top of the repository page.
2. Select **Download ZIP**.
3. Extract the ZIP file.
4. Rename the folder from `AHPriceMemory-main` to `AHPriceMemory` (remove `-main`).
5. Move the `AHPriceMemory` folder to `World of Warcraft/Interface/AddOns/`.
6. Restart WoW or type `/reload` in-game.

### Method 2: Git Clone
Navigate to the WoW installation folder's `Interface/AddOns/` directory and run:
```bash
git clone https://github.com/Devilquest/AHPriceMemory.git
```

### Verification
After installation, the folder structure should match:
```text
World of Warcraft/
└── Interface/
    └── AddOns/
        └── AHPriceMemory/
            ├── AHPriceMemory.toc
            ├── AHPriceMemory_Constants.lua
            ├── AHPriceMemory_UI.lua
            └── AHPriceMemory.lua
```

**Common Issues:**
- **Incorrect (too nested)**: `AddOns/AHPriceMemory-main/AHPriceMemory/`
- **Correct**: `AddOns/AHPriceMemory/`

---

## Requirements
- **Game Version**: World of Warcraft 1.12.x (Vanilla).
- **Dependencies**: None (standalone addon).

---

## Usage

### Basic Workflow
1. **First-Time Setup**: Place an item in the Auction House and enter the desired Starting Bid and Buyout prices.
2. **Create Auction**: Click **Create Auction** to save the prices.
3. **Subsequent Listings**: Place the same item with the same stack size in the auction slot to auto-fill the saved prices.

### Automatic Price Saving
Prices are saved when clicking **Create Auction**:
- Saves both Starting Bid and Buyout prices.
- Stores separate entries per stack size (e.g., singles, stacks of 5, stacks of 20).
- Saves only when prices change compared to the stored entry (avoids redundant writes).
- Runs silently in the background unless **Show Messages** is enabled.

### Auto-Fill Feature
When **Auto-fill** is enabled (default):
- Place an item in the auction slot.
- Starting Bid and Buyout fields populate with the saved values.
- If no saved price exists for that stack size, Buyout clears while Bid remains unchanged.
- Toggle via the database window (`/ahpm show`).

### Info Messages
When **Show Messages** is enabled (disabled by default; toggle in `/ahpm show`), chat displays confirmation when prices are saved or auto-filled:

```text
[AHPM] Saved prices for Wool Cloth (x20):
  - Bid: 10s | Buyout: 15s
```

### Slash Commands
- `/ahpm` or `/ahpricememory`: Display addon information and statistics.
- `/ahpm show`: Open the database browser window.

### Database Browser Window
Open with `/ahpm show` to view all saved prices.

**Search & Filter:**
- **Search Box**: Find items by name or item ID.
- **Rarity Filter**: Show only specific quality items (`All`, `Poor`, `Common`, `Uncommon`, `Rare`, `Epic`, `Legendary`).
- **Clear Button**: Reset active search text.

**Sorting:**
- **IDs / Names**: Click headers to sort.
- **Prices**: Sort by Bid or Buyout.
- **Rarity**: Group by item quality.
- *Click any sort button twice to reverse the order.*

**Display Format:**
```text
Wool Cloth (x20) [ID 2592]    Bid: 10s | Buyout: 15s
Wool Cloth (x1) [ID 2592]     Bid: 50c | Buyout: 1s
```

---

## How It Works

### Price Memory System
Prices are tracked using a **three-tier system**:
1. **Item ID**: Identifies the specific item (e.g., Wool Cloth = `2592`).
2. **Stack Size**: Exact number of items in the stack (`1`, `5`, `20`, etc.).
3. **Prices**: Starting Bid and Buyout for that combination.

**Example:**
```text
Wool Cloth (x1):  Bid 50c, Buyout 1s
Wool Cloth (x5):  Bid 2s 50c, Buyout 5s
Wool Cloth (x20): Bid 10s, Buyout 20s
```

Each combination is tracked separately, supporting different pricing strategies across stack sizes.

### Auto-Fill Logic
1. **Place Item**: Identifies the item ID and stack size.
2. **Check Memory**: Looks for an exact item ID and stack size match.
3. **Fill**: Populates saved prices if found; otherwise clears Buyout while preserving default Bid.

### Price Updates
Prices update when an auction is created with values different from those previously saved:
- Saves only when prices actually change (prevents unnecessary updates).
- Changes apply immediately in the current session without requiring `/reload`.

---

## Data Storage

**Account-Wide Database** (`SavedVariables/AHPriceMemory.lua`):
- All saved prices are stored in `AHPriceMemory_Data`.
- Shared across all characters on the same account.
- Written to disk on logout or `/reload`.
- Location: `WTF/Account/ACCOUNTNAME/SavedVariables/AHPriceMemory.lua`.

**Per-Character Settings** (`SavedVariablesPerCharacter`):
- **Auto-fill** and **Show Messages** preferences are saved per character in `AHPriceMemory_CharData`.
- Location: `WTF/Account/ACCOUNTNAME/SERVER/CHARACTER/SavedVariables/AHPriceMemory.lua`.

**Data Format (`AHPriceMemory_Data`):**
```lua
AHPriceMemory_Data = {
    [2592] = {  -- Item ID (Wool Cloth)
        itemName = "Wool Cloth",
        quantities = {
            [1] = {  -- Stack size
                bid = 50,     -- In copper
                buyout = 100  -- In copper
            },
            [20] = {
                bid = 1000,
                buyout = 2000
            }
        }
    }
}
```

---

## Troubleshooting
- **Prices not auto-filling**: Check the **Auto-fill** checkbox in `/ahpm show` and verify an auction with the exact same item and stack size has been created previously.
- **Prices auto-fill with wrong values**: The addon remembers the *last used* price. Create a new auction with the desired price to update it.
- **Info messages not showing**: Check the **Show Messages** checkbox in `/ahpm show` (disabled by default).
- **Database window shows old data**: Close and reopen the window to force a refresh.
- **Items show `(not in cache)`**: Normal for items not seen recently; the game client caches them once encountered.

---

## Known Limitations
- **Personal Tracking Only**: Tracks only prices set when creating auctions (does not scan other players' auctions).
- **Action Required**: Requires creating an auction to save prices.
- **Exact Match**: Stack sizes must match exactly for auto-fill to trigger.
- **UI Position**: Database window position is not saved between sessions.
- **WoW Version**: Compatible only with World of Warcraft 1.12.x (Vanilla).

---

## Credits & Contact <a id="credits-and-contact"></a>

### Authors
- **Devilquest** - *Lead Developer* - [@devilquest](https://github.com/devilquest)

### Related Projects
- **[AHPriceChecker](https://github.com/Devilquest/AHPriceChecker)**: WoW 1.12 addon that highlights Auction House buyouts below vendor sell price.
- **[VendorPriceScan](https://github.com/Devilquest/VendorPriceScan)**: WoW 1.12 addon for scanning and storing item vendor prices.
- **[MageUtility](https://github.com/Devilquest/MageUtility)**: WoW 1.12 interface for Mage teleports, portals, and mana gems.
- **[RaidConsumableChecker](https://github.com/Devilquest/RaidConsumableChecker)**: WoW 1.12 raid consumable tracker with inventory counts and buff timers.

---

## Changelog

### [1.0.0]
- **Added**: Initial release.
  - **Per-stack price memory**: Automatic price recording per item ID and stack size.
  - **Auction auto-fill**: Automatic population of Starting Bid and Buyout fields.
  - **Database browser**: Virtual-scrolling window with search, sort, and rarity filtering.
  - **Persistence and preferences**: Account-wide price database with per-character auto-fill and message settings.

---

## License
This project is licensed under the [MIT License](LICENSE).

Copyright &copy; 2026 Devilquest.

---

## Donations
**Donations are always greatly appreciated. Thank you for your support!**

<div align="center">
<a href="https://www.buymeacoffee.com/devilquest" target="_blank"><img src="https://i.imgur.com/RHHFQWs.png" alt="Buy Me A Dinosaur"></a>
</div>
