-- Draws Retro Redline's trackside props in Aseprite and saves one PNG per prop.
-- Run through tools/make_props.py, or directly:
--   Aseprite.exe -b --script-param out=<folder> --script tools/aseprite/trackside_props.lua
-- Top-down view, light from the upper left, palette chosen to sit beside the Wheels in Pixels art.
-- Every prop gets Aseprite's own one-pixel dark outline, like the enhanced vehicles.

local out = app.params["out"]
local rgba = app.pixelColor.rgba

local function rgb(hex, a)
  return rgba((hex >> 16) & 255, (hex >> 8) & 255, hex & 255, a or 255)
end

local seed = 1
local function rand()
  seed = (seed * 1103515245 + 12345) % 2147483648
  return seed / 2147483648
end

local P = {
  outline = 0x12141a, concrete = 0xb8b4ac, concrete_dark = 0x8d8a84, concrete_light = 0xd6d2c8,
  roof = 0x2f4a78, roof_light = 0x46669c, white = 0xf2f0ea, red = 0xd23a32, red_dark = 0x9a2622,
  yellow = 0xf2c23a, orange = 0xf07a28, orange_dark = 0xb4561c, black = 0x24242a, tire = 0x1c1c22,
  tire_hi = 0x45454f, blue = 0x2f6fd0, green = 0x3d8a3a, green_dark = 0x24602a, green_light = 0x63b04e,
  pine = 0x2c6e4a, pine_dark = 0x1b4a33, pine_light = 0x449062, snow = 0xeef3fa, snow_shadow = 0xb9c8de,
  hay = 0xe0c060, hay_dark = 0xb08c3a, rock = 0x8a8478, rock_dark = 0x5e5a52, rock_light = 0xb0a99a,
  cactus = 0x4f9a52, cactus_dark = 0x2f6a36, steel = 0x9aa3ad, steel_dark = 0x59616b, glass = 0x7fb8d8,
}
local CROWD = {0xd23a32, 0x2f6fd0, 0xf2c23a, 0xf2f0ea, 0x3d8a3a, 0xf07a28, 0x8a4ac8, 0x24242a, 0xe8a0a0}

local function canvas(w, h)
  return Image(w, h, ColorMode.RGB)
end

local function px(img, x, y, c)
  if x >= 0 and y >= 0 and x < img.width and y < img.height then img:drawPixel(x, y, c) end
end

local function rect(img, x, y, w, h, c)
  for j = y, y + h - 1 do for i = x, x + w - 1 do px(img, i, j, c) end end
end

local function ellipse(img, cx, cy, rx, ry, c)
  for j = math.floor(cy - ry), math.ceil(cy + ry) do
    for i = math.floor(cx - rx), math.ceil(cx + rx) do
      local dx, dy = (i + 0.5 - cx) / rx, (j + 0.5 - cy) / ry
      if dx * dx + dy * dy <= 1.0 then px(img, i, j, c) end
    end
  end
end

-- 3x5 pixel font for billboard lettering (fictional sponsor names only).
local FONT = {
  A = "010101111101101", B = "110101110101110", C = "011100100100011", D = "110101101101110",
  E = "111100110100111", G = "011100101101011", I = "111010010010111", K = "101101110101101",
  L = "100100100100111", N = "110101101101101", O = "010101101101010", P = "110101110100100",
  R = "110101110101101", S = "011100010001110", T = "111010010010010", U = "101101101101111",
  X = "101101010101101", ["0"] = "111101101101111", ["1"] = "010110010010111", ["2"] = "110001010100111",
  ["3"] = "110001010001110",
}

local function text(img, x, y, s, c)
  for k = 1, #s do
    local glyph = FONT[s:sub(k, k)]
    if glyph then
      for n = 0, 14 do
        if glyph:sub(n + 1, n + 1) == "1" then px(img, x + n % 3, y + n // 3, c) end
      end
    end
    x = x + 4
  end
end

local function save(name, img, outline)
  local spr = Sprite(img.width + 2, img.height + 2, ColorMode.RGB)
  local framed = Image(img.width + 2, img.height + 2, ColorMode.RGB)
  framed:drawImage(img, Point(1, 1))
  spr.cels[1].image = framed
  app.activeSprite = spr
  if outline ~= false then
    app.command.Outline{ ui = false, color = Color{ r = 18, g = 20, b = 26, a = 255 },
      bgColor = Color{ r = 0, g = 0, b = 0, a = 0 }, place = "outside", matrix = "circle" }
  end
  spr:saveCopyAs(out .. "/" .. name .. ".png")
  spr:close()
end

-- Grandstand: stepped concrete tiers packed with spectators, roof along the back.
local function grandstand(name, w, rows)
  local h = rows * 4 + 8
  local img = canvas(w, h)
  rect(img, 0, 0, w, 6, rgb(P.roof))
  for i = 0, w - 1, 6 do rect(img, i, 1, 3, 1, rgb(P.roof_light)) end
  rect(img, 0, 5, w, 1, rgb(P.outline, 120))
  for r = 0, rows - 1 do
    local y = 6 + r * 4
    rect(img, 0, y, w, 4, rgb(r % 2 == 0 and P.concrete or P.concrete_light))
    rect(img, 0, y + 3, w, 1, rgb(P.concrete_dark))
    for x = 1, w - 2, 2 do
      if (x % 18) > 1 and rand() < 0.86 then
        px(img, x, y + 1, rgb(CROWD[1 + math.floor(rand() * #CROWD)]))
        if rand() < 0.5 then px(img, x, y + 2, rgb(0xe8c8a8)) end
      end
    end
  end
  for x = 0, w - 1, 18 do rect(img, x, 6, 2, rows * 4, rgb(P.concrete_dark)) end
  rect(img, 0, h - 2, w, 2, rgb(P.white))
  save(name, img)
end

local function pit_building()
  local w, h = 120, 34
  local img = canvas(w, h)
  rect(img, 0, 0, w, h, rgb(P.concrete_dark))
  rect(img, 0, 0, w, h - 8, rgb(P.concrete_light))
  rect(img, 0, 0, w, 3, rgb(P.concrete_dark))
  for x = 6, w - 10, 14 do rect(img, x, 6, 8, 4, rgb(P.steel_dark)); rect(img, x + 1, 7, 6, 2, rgb(P.steel)) end
  rect(img, 0, 13, w, 3, rgb(P.red))
  rect(img, 0, 16, w, 1, rgb(P.red_dark))
  for x = 2, w - 12, 12 do
    rect(img, x, h - 8, 10, 8, rgb(P.black))
    rect(img, x + 1, h - 7, 8, 1, rgb(P.steel_dark))
    rect(img, x + 1, h - 4, 8, 1, rgb(P.steel_dark))
  end
  text(img, 4, 19, "PIT LANE", rgb(P.outline))
  rect(img, w - 30, 18, 26, 6, rgb(P.glass))
  save("pit_building", img)
end

local function marshal_post()
  local img = canvas(14, 14)
  rect(img, 1, 3, 12, 10, rgb(P.orange))
  rect(img, 1, 3, 12, 2, rgb(P.white))
  rect(img, 1, 11, 12, 2, rgb(P.orange_dark))
  rect(img, 4, 6, 6, 3, rgb(P.glass))
  rect(img, 11, 0, 1, 6, rgb(P.steel_dark))
  rect(img, 12, 0, 2, 3, rgb(P.yellow))
  save("marshal_post", img)
end

local function billboard(name, words, bg, fg)
  local w = #words * 4 + 9
  local img = canvas(w, 9)
  rect(img, 0, 0, w, 9, rgb(bg))
  rect(img, 0, 0, w, 1, rgb(P.white, 200))
  rect(img, 0, 8, w, 1, rgb(P.outline, 160))
  text(img, 5, 2, words, rgb(fg))
  px(img, 2, 4, rgb(fg)); px(img, w - 3, 4, rgb(fg))
  save(name, img)
end

local function tire_wall(name, belt)
  local img = canvas(16, 9)
  for row = 0, 1 do
    for i = 0, 3 do
      local cx, cy = 2 + i * 4, 2 + row * 4
      ellipse(img, cx, cy, 2, 2, rgb(P.tire))
      px(img, cx - 1, cy - 1, rgb(P.tire_hi))
    end
  end
  rect(img, 0, 3, 16, 2, rgb(belt))
  save(name, img)
end

local function brake_board(name, stripes)
  local img = canvas(7, 11)
  rect(img, 0, 0, 7, 11, rgb(P.white))
  for s = 1, stripes do rect(img, 1, s * 3 - 1, 5, 1, rgb(P.black)) end
  rect(img, 3, 9, 1, 2, rgb(P.steel_dark))
  save(name, img)
end

local function tree_round(name, base, dark, light, size)
  local img = canvas(size, size)
  local r = size / 2
  ellipse(img, r, r, r - 0.5, r - 0.5, rgb(dark))
  for k = 1, 9 do
    local a, d = rand() * 6.283, rand() * (r - 4)
    ellipse(img, r + math.cos(a) * d, r + math.sin(a) * d, r * 0.42, r * 0.42, rgb(base))
  end
  for k = 1, 5 do
    local a, d = 3.6 + rand() * 1.2, rand() * (r - 5)
    ellipse(img, r - 2 + math.cos(a) * d, r - 2 + math.sin(a) * d, r * 0.22, r * 0.22, rgb(light))
  end
  save(name, img)
end

local function star(img, c, outer, inner, points, turn, colour)
  -- Filled jagged disc: scanline test against a star polygon.
  local verts = {}
  for k = 0, points * 2 - 1 do
    local radius = k % 2 == 0 and outer or inner
    local a = turn + k * math.pi / points
    verts[#verts + 1] = {c + math.cos(a) * radius, c + math.sin(a) * radius}
  end
  for j = 0, img.height - 1 do
    for i = 0, img.width - 1 do
      local x, y, inside = i + 0.5, j + 0.5, false
      local n = #verts
      for k = 1, n do
        local a, b = verts[k], verts[k % n + 1]
        if ((a[2] > y) ~= (b[2] > y)) and (x < (b[1] - a[1]) * (y - a[2]) / (b[2] - a[2]) + a[1]) then inside = not inside end
      end
      if inside then px(img, i, j, colour) end
    end
  end
end

local function pine(name, snowy)
  local size = 22
  local img = canvas(size, size)
  local c = size / 2
  -- Three tiers of boughs seen from above, each smaller, lighter and turned a little.
  star(img, c, c - 0.5, c - 3.2, 9, 0.0, rgb(P.pine_dark))
  star(img, c, c - 3.0, c - 5.2, 8, 0.3, rgb(P.pine))
  star(img, c, c - 5.6, c - 7.2, 6, 0.6, rgb(P.pine_light))
  if snowy then
    star(img, c - 1, c - 6.5, c - 8.0, 6, 0.6, rgb(P.snow))
    for k = 1, 30 do
      local a, d = 2.4 + rand() * 2.4, 3 + rand() * (c - 4)
      px(img, math.floor(c + math.cos(a) * d), math.floor(c + math.sin(a) * d), rgb(P.snow))
    end
    for k = 1, 14 do
      local a, d = rand() * 6.283, 4 + rand() * (c - 5)
      px(img, math.floor(c + math.cos(a) * d), math.floor(c + math.sin(a) * d), rgb(P.snow_shadow))
    end
  else
    for k = 1, 10 do
      local a, d = 3.4 + rand() * 1.6, 2 + rand() * (c - 4)
      px(img, math.floor(c + math.cos(a) * d), math.floor(c + math.sin(a) * d), rgb(0x5aa874))
    end
  end
  save(name, img)
end

local function bush()
  local img = canvas(12, 10)
  ellipse(img, 6, 5, 5.5, 4.5, rgb(P.green_dark))
  ellipse(img, 5, 4, 3.5, 3, rgb(P.green))
  px(img, 4, 3, rgb(P.green_light)); px(img, 7, 6, rgb(P.green_light))
  save("bush", img)
end

local function light_tower()
  local img = canvas(14, 14)
  rect(img, 6, 6, 2, 8, rgb(P.steel_dark))
  rect(img, 1, 1, 12, 6, rgb(P.steel))
  for x = 2, 11, 3 do rect(img, x, 2, 2, 4, rgb(0xfff4c0)) end
  save("light_tower", img)
end

local function camera_tower()
  local img = canvas(12, 12)
  rect(img, 1, 1, 10, 10, rgb(P.steel_dark))
  for i = 1, 10, 3 do rect(img, i, 1, 1, 10, rgb(P.steel)); rect(img, 1, i, 10, 1, rgb(P.steel)) end
  rect(img, 3, 3, 6, 6, rgb(P.black))
  rect(img, 4, 4, 2, 2, rgb(P.glass))
  save("camera_tower", img)
end

local function hay_bale()
  local img = canvas(14, 8)
  rect(img, 0, 0, 14, 8, rgb(P.hay))
  for y = 1, 7, 2 do for x = (y // 2) % 3, 13, 3 do px(img, x, y, rgb(P.hay_dark)) end end
  rect(img, 4, 0, 1, 8, rgb(P.red_dark)); rect(img, 9, 0, 1, 8, rgb(P.red_dark))
  rect(img, 0, 0, 14, 1, rgb(0xf2dc8a))
  save("hay_bale", img)
end

local function cone()
  local img = canvas(6, 6)
  ellipse(img, 3, 3, 3, 3, rgb(P.orange))
  ellipse(img, 3, 3, 1.6, 1.6, rgb(P.white))
  px(img, 2, 2, rgb(P.orange_dark)); px(img, 3, 3, rgb(P.orange))
  save("cone", img)
end

local function spectators(name, count)
  local img = canvas(26, 12)
  for k = 1, count do
    local x, y = 2 + math.floor(rand() * 22), 2 + math.floor(rand() * 8)
    px(img, x, y, rgb(CROWD[1 + math.floor(rand() * #CROWD)]))
    px(img, x + 1, y, rgb(CROWD[1 + math.floor(rand() * #CROWD)]))
    px(img, x, y + 1, rgb(0xe8c8a8))
  end
  save(name, img)
end

local function snowbank()
  local img = canvas(34, 14)
  ellipse(img, 17, 8, 16.5, 5.5, rgb(P.snow_shadow))
  ellipse(img, 15, 6, 14, 4.5, rgb(P.snow))
  for k = 1, 6 do px(img, 6 + math.floor(rand() * 20), 4 + math.floor(rand() * 3), rgb(0xffffff)) end
  save("snowbank", img)
end

local function rock(name, w, h)
  local img = canvas(w, h)
  ellipse(img, w / 2, h / 2, w / 2 - 0.5, h / 2 - 0.5, rgb(P.rock_dark))
  ellipse(img, w / 2 - 1, h / 2 - 1, w / 2 - 2, h / 2 - 2, rgb(P.rock))
  ellipse(img, w / 2 - 2.5, h / 2 - 2.5, w / 5, h / 5, rgb(P.rock_light))
  save(name, img)
end

local function cactus()
  local img = canvas(12, 12)
  ellipse(img, 6, 6, 3, 3, rgb(P.cactus_dark))
  ellipse(img, 6, 6, 2, 2, rgb(P.cactus))
  rect(img, 1, 5, 3, 2, rgb(P.cactus)); rect(img, 8, 4, 3, 2, rgb(P.cactus))
  px(img, 5, 5, rgb(0x8fd08a))
  save("cactus", img)
end

local function start_lights()
  local img = canvas(26, 8)
  rect(img, 0, 0, 26, 8, rgb(P.black))
  rect(img, 0, 0, 26, 1, rgb(P.steel_dark))
  for i = 0, 4 do
    ellipse(img, 3 + i * 5, 3, 1.6, 1.6, rgb(P.red))
    px(img, 2 + i * 5, 2, rgb(0xff9a90))
  end
  save("start_lights", img)
end

local function gravel_tile()
  local img = canvas(32, 32)
  rect(img, 0, 0, 32, 32, rgb(0xcdb894))
  for k = 1, 220 do
    local x, y = math.floor(rand() * 32), math.floor(rand() * 32)
    local v = rand()
    px(img, x, y, rgb(v < 0.4 and 0xa8946e or (v < 0.75 and 0xe2d2b0 or 0x8a785a)))
  end
  save("gravel", img, false)
end

grandstand("grandstand", 84, 5)
grandstand("grandstand_small", 48, 3)
pit_building()
marshal_post()
billboard("billboard_red", "REDLINE", P.red, P.white)
billboard("billboard_blue", "TURBO OIL", P.blue, P.yellow)
billboard("billboard_yellow", "GRIP TIRES", P.yellow, P.black)
billboard("billboard_black", "NITRO X", P.black, P.orange)
tire_wall("tire_wall_blue", P.blue)
tire_wall("tire_wall_red", P.red)
brake_board("brake_board_3", 3)
brake_board("brake_board_2", 2)
brake_board("brake_board_1", 1)
tree_round("tree", P.green, P.green_dark, P.green_light, 28)
tree_round("tree_autumn", 0xc87a2a, 0x8a4a1c, 0xe8a84a, 26)
pine("pine", false)
pine("pine_snow", true)
bush()
light_tower()
camera_tower()
hay_bale()
cone()
spectators("spectators", 26)
spectators("spectators_small", 12)
snowbank()
rock("rock", 18, 14)
rock("rock_small", 10, 8)
cactus()
start_lights()
gravel_tile()
