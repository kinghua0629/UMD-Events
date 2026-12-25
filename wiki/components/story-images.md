---
type: component
tags: [images, ui, fetching]
updated: 2026-12-25
sources: [raw/2026-12-25-feed-images.md, raw/2026-12-25-images-map-request.md]
---
# Story images

- **Finding them**: `UMDEvents/Fetching/FeedImage.swift` picks an https photo from the feed, the listing or the article page (`og:image`) and stores the address in `Article.imageURL`. [[refresh-pipeline]] fetches the page of a new story whose feed has no photo. Stories already processed before this was added stay without one.
- **Showing them**: `StoryImage` in `UMDEvents/Views/StoryImage.swift`. The first story of a list gets a wide picture, the others a small square, the story page the photo in its own shape (at most square). Search results have no large picture, and the largest text sizes hide the squares.
- **Size**: publishers send up to 2 MB for a small square, so `ImageLoader` shrinks photos while decoding. Downloads stay in a 150 MB disk cache that iOS can clear.
- **Missing photos** take no space and are tried again after the next refresh. Low Data Mode skips downloads.
- Photos are hidden from VoiceOver: feeds rarely describe them and the title says what the story is.
- TerpLink events have no photos. `FeedImage.addingPosters` could match them from TerpLink's RSS but isn't used.
