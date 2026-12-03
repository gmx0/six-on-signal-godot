# Six on Signal

A 2D Godot RTS about route planning with rolling dice. A die rolls one face per square, so two paths to the same relay can give different results. Lock both relays with a six on top before the shared 46-second window closes. The clock starts with your first committed order, not while you plan.

## Controls
- **1 / 2**, click a die, or click its side panel to select it.
- **Left-click adjacent squares** in that die’s lane to plan a step-by-step route. The side panel shows arrival face, required relay face, and travel time while you plan.
- **Enter / right-click** commits the route. You can order the other die while one is moving.
- **Backspace** removes the last planned step; **Esc** clears the draft; **R** restarts.
- A wrong face does not lock a relay or end the round. Roll out and try again. A locked relay stays locked.

## Setup & test
Open `project.godot` in Godot 4.6.3 and press F5. No plugins or asset downloads. Install matching Godot export templates to use the Web/Linux presets. Serve the Web build over HTTP, not from a `file:` URL. Geometry and game presentation are original; only engine notices and the export-preset structure carry over from a prior prototype. See `GODOT_NOTICES.txt`.

```sh
godot --headless --path . --fixed-fps 60 --script res://tools/smoke.gd
```

The test routes 1/2, mouse, Enter and restart through a viewport. For die A, east–east arrives at its relay with 6, while north–east–east–south arrives at the same square with 1. Die B can finish its north–north route while A is still moving. The test covers wrong-face recovery, win, timeout and restart.
