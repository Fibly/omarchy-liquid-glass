-- Files draws its own translucent face. Preserve opaque type, images and
-- controls when Omarchy's Glassy mode would fade the entire client again.
hl.window_rule({
  name = "fibly-files-surface",
  match = { class = "^folio(-preview|-chooser)?$" },
  opacity = "1.0 override 1.0 override 1.0 override",
})
