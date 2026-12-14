# Test fixtures

RAW samples from raw.pixls.us (CC0 / public domain dedication):

| File | Camera | Source |
|---|---|---|
| sample.NEF | Nikon D40 | https://raw.pixls.us/data/Nikon/D40/DSC_1842.NEF |
| sample.CR2 | Canon EOS 350D | https://raw.pixls.us/data/Canon/EOS%20350D/IMG_1707.CR2 |
| sample.CR3 | Canon EOS M50 (C-RAW) | https://raw.pixls.us/data/Canon/EOS%20M50/Canon_EOS_M50_CRAW_ISO_100_nocrop_nodual.CR3 |
| sample.ARW | Sony DSLR-A100 | https://raw.pixls.us/data/Sony/DSLR-A100/_DSC0258.ARW |
| sample.RAF | Fujifilm X-E1 | https://raw.pixls.us/data/Fujifilm/X-E1/DSCF6490.RAF |

Made locally:

- `portrait-orientation6.jpg`: 600×400 pixels stored with EXIF orientation 6, so it displays upright as 400×600 (red band at the top).
- `corrupt.NEF`: the first 4 KB of `sample.NEF` (an unreadable RAW).
