/** Fibly Liquid Glass · MIT. Optional script and CommonJS API. */
export as namespace FiblyGlass

export type HexColor = `#${string}`
export interface Palette {
  base: HexColor
  deep: HexColor
  text: HexColor
  rim: HexColor
  glow: HexColor
  flash: HexColor
  accent: HexColor
  reflection: HexColor
  stripLightness: number
  bright: boolean
}

export interface Pixels {
  readonly width: number
  readonly height: number
  readonly data: ArrayLike<number>
}

/** A small, sRGB RGBA frame with one byte per channel. */
export function colors(frame: Pixels): Palette
/** Pass an already decoded, readable source. May throw on missing pixels. */
export function sample(source: HTMLImageElement | HTMLCanvasElement | HTMLVideoElement | ImageBitmap | OffscreenCanvas): Palette
/** Only provided, valid roles are applied. */
export function setPalette(element: HTMLElement | SVGElement, palette: Partial<Palette>): void
/** Release all delegated pointer listeners with the returned function. */
export function bind(root?: Document | HTMLElement | ShadowRoot): () => void
/** Show a transient notice. The returned function dismisses it immediately. */
export function showToast(element: HTMLElement, lifetime?: number): () => void
