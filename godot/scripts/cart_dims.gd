# Measures of the scrap cart that more than one script needs. Constants only and no preloads, so that anything may read it
# (the cart preloads things that preload net_loot.gd).
extends RefCounted

const HANDLE_Z := 1.1   # the drawbar, axle to hook: where your feet are when you push it, behind the axle
