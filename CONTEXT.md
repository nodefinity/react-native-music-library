# React Native Music Library

Shared domain vocabulary for a React Native library that exposes a user's local music collection to app code, keeping product concepts distinct from platform implementation details.

## Terms

- **Local Music Library**: The user's on-device, platform-managed collection of playable audio items. *(Avoid: file system, storage, playlist)*
- **Track**: A playable audio item in the **Local Music Library**. *(Avoid: song, file, media item)*
- **Album**: A named release grouping one or more **Tracks**. *(Avoid: collection, folder)*
- **Artist**: A credited performer grouping one or more **Tracks** and zero or more **Albums**. *(Avoid: author, creator)*
- **Library Metadata**: Metadata supplied by the **Local Music Library** catalog for a **Track**, **Album**, or **Artist**. *(Avoid: database metadata)*
- **Embedded Metadata**: Metadata stored inside a **Track**'s audio resource (tags and audio stream headers). *(Avoid: raw tags, file metadata)*
- **Track Metadata**: Detailed descriptive and technical result for one **Track**, combining **Library Metadata** and **Embedded Metadata** (using available catalog data and filling gaps from the audio resource when readable). *(Avoid: full metadata, tag dump)*
- **Lyrics**: Text associated with a **Track**, from **Library Metadata** or **Embedded Metadata**. *(Avoid: subtitles, transcript)*
- **Artwork Reference**: A string reference app code can pass to image loaders to display artwork for a **Track** or **Album**. *(Avoid: image, cover data)*
- **Cursor**: An opaque pagination token used to continue a paginated list; valid only with the entity type, filters, and sort options that produced it. *(Avoid: offset, page number)*
- **Directory Scope**: An Android-only filter restricting **Track** queries to a specific folder path or supported external-storage SAF tree URI.

## Invariants & Scope

- A **Track** belongs to zero or one **Album**, has **Library Metadata**, and may have **Embedded Metadata** when its audio resource is locally readable.
- A **Track** or **Album** has zero or one **Artwork Reference** (`null` when unavailable).
- Missing or unreadable **Embedded Metadata** degrades gracefully to available **Library Metadata** and `null` fields rather than failing the query.
- The library verifies **Local Music Library** authorization and rejects with `PERMISSION_DENIED` when unauthorized; requesting permissions is the host app's responsibility.
