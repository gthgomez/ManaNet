# Tech defender review set

Use the Godot export preset custom feature **tech_preview** to see these
designs in the deck, placement preview and battlefield. Without that feature
the original production sprites remain in use. The artwork is pending human
review. No Blender candidates are used.

Rebuild all six 256 px world cutouts and 64 px shop crops from their vector
masters with Godot 4.6.2 from the project root.

    godot --headless -s tools/tech_preview.gd
    godot --headless --import

At 568×320, start Arcana Plaza, switch Core to Tech and compare the six
silhouettes. Place Mana Conduit and compare the tray, ghost and installed
relay. Check that the luminous split arms are distinct from the triangular
Prism Array and the shield-shaped Firewall Generator.
