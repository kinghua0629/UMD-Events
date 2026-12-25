# Story images and campus map request

> 给新闻添加预览的头版图片，还有能不能在软件中加入学校的地图？

(Add front-page preview images to the news, and can the app include a campus map?)

## Probes on 2026-12-25
- Stored stories with an image: Diamondback 10/10, Maryland Today 13/17, CS 50/50, Engineering 10/10, Athletics 10/10. None for TerpLink, home games or alerts. The four Maryland Today stories have `og:image` on their pages.
- 82 of the 93 images checked: 73 loaded directly (24 MB together, largest 2 MB). Athletics' 9 redirect to a WebP of about 77 KB.
- `https://api.umd.io/v1/map/buildings`: 421 entries with name, code, number and coordinates. Many names are outdated (Comcast Center, Byrd Stadium, Computer and Space Sciences Building), 313 codes are empty, one parking lot has invalid coordinates.
- `https://facilities.umd.edu/info-resources/building-inventory?page=0…`: official building numbers, current names and functions. No codes or coordinates; its map links use the building number.
- Building codes in 4,000 Spring 2027 sections on umd.io: 58 codes, 45 of them in the map data. Not in it: TBA, ATL, IRB, BLD4, DC, TMH, EAF, ZUP, BLD3, BMS, RGC, PSC, SEN.
- Four buildings have no umd.io coordinates (Physical Sciences Complex, Prince Frederick, Zupnik, Cypress). Taken from OpenStreetMap search.
