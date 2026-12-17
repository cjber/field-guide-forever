"""The lead image: a shiny creature on the target frame over the open Field Guide's page for it.

The target frame is tools/rarity.py's own drawing (client frame, Field Guide's pearl laurel and the shiny sheen caught
late in its sweep) and the page is tools/mockups.py's own detail pane, both for the same creature from the same mock
catalogue. The picture previews how a shiny looks. Its record is mockups.progress's, the history every mock scene
shares, counted by the rules of Core/Model.lua's Model.Record so every number agrees.

    python3 tools/lead.py
"""

import sys

import mockups
import rarity
import wowmock  # ty: ignore[import-not-found]

OUT = mockups.OUT
# Ornament and sheen reach past the 192 by 67 frame art: 48 units above it and 45 to its right.
PAD_TOP, PAD_RIGHT = 50, 50
GAP = 6


def shiny_species():
    """The shiny find with the longest history, so its page has bronze finds beside the shiny."""
    zones = mockups.load_catalogue()
    pairs = [(zone, species) for zone in zones for species in zone["species"]]
    shinies = [(zone, species) for zone, species in pairs if mockups.progress(species)["shiny"]]
    zone, species = max(shinies, key=lambda pair: mockups.progress(pair[1])["count"])
    return zones, zone, species


def main():
    ui = wowmock.Ui(build=mockups.ART_BUILD, scale=2)
    zones, zone, species = shiny_species()
    ui.wago.paths.update(mockups.MODEL_ICON_IDS)
    icons = {s["id"]: ui.texture(mockups.species_icon(s)) for z in zones for s in z["species"]}

    frame = ui.canvas(rarity.FRAME_W + PAD_RIGHT, rarity.FRAME_H + PAD_TOP)
    shiny = next(tier for tier in rarity.TIERS if tier[0] == "SHINY")
    # Late in the sweep the sheen is over the laurel's left leaves, where the ornament is, at about 70 percent alpha.
    sheen_at = rarity.SHEEN_START + 0.55
    icon = icons[species["id"]]
    rarity.target_frame(ui, frame, 0, PAD_TOP, shiny, icon, species["name"], species["max"], sheen_at=sheen_at)

    pane = ui.canvas(mockups.PANE_W, mockups.PANE_H)
    mockups.detail(pane, 0, 0, zone, species, icons)
    layers = [(frame, (pane.width - rarity.FRAME_W) / 2, 0), (pane, 0, frame.height + GAP)]
    OUT.mkdir(parents=True, exist_ok=True)
    wowmock.scene(ui, layers).save(OUT / "lead.png")
    print(f"{species['name']} in {zone['name']}")


if __name__ == "__main__":
    sys.exit(main())
