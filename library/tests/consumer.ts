// Compile with tsc --noEmit --strict --lib es2020,dom --module commonjs.
import kit = require("../web")
import lens = require("../web/lens")

const root = document.createElement("section")
const wallpaper = document.createElement("img")
const canvas = document.createElement("canvas")
const colors: kit.Palette = kit.sample(wallpaper)
kit.setPalette(root, { accent: colors.accent, bright: colors.bright })
kit.setPalette(root, kit.colors(new ImageData(8, 8)))
const dispose = kit.bind(root)
const material: lens.Lens = lens.bind(canvas, wallpaper)
const painted: boolean = material.refresh()
const close = kit.showToast(root, 4500)
close()
material.destroy()
dispose()
// @ts-expect-error Only an image or canvas can supply the wallpaper.
lens.paint(canvas, root)
// @ts-expect-error stripLightness is a number.
kit.setPalette(root, {stripLightness: "0.42"})
