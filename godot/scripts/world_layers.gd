# Physics layers of the world. SOLID: walls and ground, everything stops at it. MESH: wire mesh (#1125): bodies, throws and hands
# stop at it, but eyes, light and sound go through, because their rays only ask for SOLID.
class_name WorldLayers
extends RefCounted

const SOLID := 1
const MESH := 1 << 4   # physics layer 5
const BODY := SOLID | MESH
