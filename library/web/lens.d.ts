/** Optional wallpaper-only renderer. Use with glass.css. */
export as namespace FiblyLens

export type Wallpaper = HTMLImageElement | HTMLCanvasElement

export interface Lens {
  /** Repaint after changing art, layout position or a custom palette. */
  readonly refresh: () => boolean
  /** Disconnect observers, clear the marker and restore the fallback. */
  readonly destroy: () => void
}

/** True when the supplied canvas has a valid refracted frame. */
export function paint(canvas: HTMLCanvasElement, image: Wallpaper): boolean
/** Paint and observe size, image load, alert, solid and preference changes. */
export function bind(canvas: HTMLCanvasElement, image: Wallpaper): Lens
