# Anurja: Decisions

Each entry: the decision, then why.

## Phase 1

1. **Recovery point is the annotated tag `pre-anurja-rework` on `c6df5cf`; work happens on branch `anurja-rework`.** The brief asks for a tag before any change and a new branch. Uncommitted edits to `Anurja1/Shared/Localizable.xcstrings` and Xcode user-state files that were on disk at the start are not in the tag. They were left as they were, uncommitted.
2. **The spec was copied to `docs/ANURJA_SPEC.md`** from `~/Downloads/files/ANURJA_SPEC.md`. The brief names that path as the source of truth. The `.docx` product write-up was not used, because the brief names the Markdown spec as authoritative.
3. **The real project is `Anurja1/Anurja.xcodeproj`.** The root `Anurja1.xcodeproj` is the Xcode new-project template and builds only `Anurja1App.swift` and `ContentView.swift`. It is not backend, so it is not slated for deletion unless approved separately.
4. **On-device ML counts as backend when it is a service** (model loading, inference, training, personalisation), and its result types count as SHARED when views display them. Per the brief, BACKEND covers repositories and services, not just networking.
