# Third-party notices

Ashgrave ships the third-party components listed below. This file carries the
notices their licences require. The full inventory of every asset is in
`docs/ASSETS.md`. Credits for people are in `CREDITS.md`.

Texts below were fetched verbatim from GitHub on 12 Nov 2026, not written from memory. The Godot licence text was
fetched again at the 4.5.2-stable tag on 3 Dec 2026 and is identical to the 4.4.1-stable text.

---

## 1. Godot Engine 4.5.2 (stock web export template)

Shipped as `e452-part0.wasm`, `e452-part1.wasm`, `e452-part2.wasm` (one split engine binary),
`engine452.js`, `engine452.audio.worklet.js`, `engine452.audio.position.worklet.js`.

Licence: MIT. Text from
https://github.com/godotengine/godot/blob/4.5.2-stable/LICENSE.txt

```
Copyright (c) 2014-present Godot Engine contributors (see AUTHORS.md).
Copyright (c) 2007-2014 Juan Linietsky, Ariel Manzur.

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```

### Components bundled inside the Godot engine binary

The engine binary contains third-party libraries under their own licences
(for example FreeType, HarfBuzz, ICU, libpng, zstd, Brotli, mbedTLS and others;
the exact set depends on the export template build). Godot lists each component,
its copyright holders and its licence in its own file, which is thousands of
lines long, so it is referenced here rather than copied:

- Component list and copyright notices:
  https://github.com/godotengine/godot/blob/4.5.2-stable/COPYRIGHT.txt
- Licence texts of those components:
  https://github.com/godotengine/godot/blob/4.5.2-stable/LICENSE.txt and
  https://github.com/godotengine/godot/tree/4.5.2-stable/licenses
- Contributor list (AUTHORS.md):
  https://github.com/godotengine/godot/blob/4.5.2-stable/AUTHORS.md

TODO (owner decision): Godot's licence terms expect these component notices to
reach players. Decide whether the in-game credits screen should include Godot's
licence view (the engine can export it via `Engine.get_license_text()` and
`Engine.get_license_info()` from GDScript) or link to the URLs above.

### Godot logo (index.png)

`index.png` in the repo root is the stock Godot web splash, which shows the
Godot logo. The Godot logo is (c) 2017 Andrea Calabro and is licensed
CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/), per Godot's
COPYRIGHT.txt entry "Godot Engine logo" (URL above). Attribution: "Godot Engine
logo by Andrea Calabro, CC BY 4.0". That `index.png` is the logo has been seen
by eye (docs/RECON.md Part B), not checked pixel by pixel against the original.
If the splash is replaced by Ashgrave art, this entry can go.

---

## 2. Cinzel (Bold, weight 700)

Shipped as the imported font `game/.godot/imported/cinzel-700.woff2-*.fontdata`
(source `game/fonts/cinzel-700.woff2`, not in the repo).

Verified from the font's own `name` table (decoded from the shipped file on
12 Nov 2026): family "Cinzel", style "Bold", version 2.000, copyright
"Copyright 2020 The Cinzel Project Authors (https://github.com/NDISCOVER/Cinzel)",
licence URL https://scripts.sil.org/OFL, embedding flags fsType 0 (installable).

Licence: SIL Open Font License 1.1. Text from the upstream repository
https://github.com/NDISCOVER/Cinzel/blob/master/OFL.txt (the file as published;
google/fonts `ofl/cinzel/OFL.txt` has the same licence text without the second
copyright line):

```
Copyright 2020 The Cinzel Project Authors (https://github.com/NDISCOVER/Cinzel)
Copyright © 2012 Natanael Gama (www.ndiscovered.com), with Reserved Font Name “Cinzel Decorative”

This Font Software is licensed under the SIL Open Font License, Version 1.1.
This license is copied below, and is also available with a FAQ at:
http://scripts.sil.org/OFL


-----------------------------------------------------------
SIL OPEN FONT LICENSE Version 1.1 - 26 February 2007
-----------------------------------------------------------

PREAMBLE
The goals of the Open Font License (OFL) are to stimulate worldwide
development of collaborative font projects, to support the font creation
efforts of academic and linguistic communities, and to provide a free and
open framework in which fonts may be shared and improved in partnership
with others.

The OFL allows the licensed fonts to be used, studied, modified and
redistributed freely as long as they are not sold by themselves. The
fonts, including any derivative works, can be bundled, embedded, 
redistributed and/or sold with any software provided that any reserved
names are not used by derivative works. The fonts and derivatives,
however, cannot be released under any other type of license. The
requirement for fonts to remain under this license does not apply
to any document created using the fonts or their derivatives.

DEFINITIONS
"Font Software" refers to the set of files released by the Copyright
Holder(s) under this license and clearly marked as such. This may
include source files, build scripts and documentation.

"Reserved Font Name" refers to any names specified as such after the
copyright statement(s).

"Original Version" refers to the collection of Font Software components as
distributed by the Copyright Holder(s).

"Modified Version" refers to any derivative made by adding to, deleting,
or substituting -- in part or in whole -- any of the components of the
Original Version, by changing formats or by porting the Font Software to a
new environment.

"Author" refers to any designer, engineer, programmer, technical
writer or other person who contributed to the Font Software.

PERMISSION & CONDITIONS
Permission is hereby granted, free of charge, to any person obtaining
a copy of the Font Software, to use, study, copy, merge, embed, modify,
redistribute, and sell modified and unmodified copies of the Font
Software, subject to the following conditions:

1) Neither the Font Software nor any of its individual components,
in Original or Modified Versions, may be sold by itself.

2) Original or Modified Versions of the Font Software may be bundled,
redistributed and/or sold with any software, provided that each copy
contains the above copyright notice and this license. These can be
included either as stand-alone text files, human-readable headers or
in the appropriate machine-readable metadata fields within text or
binary files as long as those fields can be easily viewed by the user.

3) No Modified Version of the Font Software may use the Reserved Font
Name(s) unless explicit written permission is granted by the corresponding
Copyright Holder. This restriction only applies to the primary font name as
presented to the users.

4) The name(s) of the Copyright Holder(s) or the Author(s) of the Font
Software shall not be used to promote, endorse or advertise any
Modified Version, except to acknowledge the contribution(s) of the
Copyright Holder(s) and the Author(s) or with their explicit written
permission.

5) The Font Software, modified or unmodified, in part or in whole,
must be distributed entirely under this license, and must not be
distributed under any other license. The requirement for fonts to
remain under this license does not apply to any document created
using the Font Software.

TERMINATION
This license becomes null and void if any of the above conditions are
not met.

DISCLAIMER
THE FONT SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND,
EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO ANY WARRANTIES OF
MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT
OF COPYRIGHT, PATENT, TRADEMARK, OR OTHER RIGHT. IN NO EVENT SHALL THE
COPYRIGHT HOLDER BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY,
INCLUDING ANY GENERAL, SPECIAL, INDIRECT, INCIDENTAL, OR CONSEQUENTIAL
DAMAGES, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING
FROM, OUT OF THE USE OR INABILITY TO USE THE FONT SOFTWARE OR FROM
OTHER DEALINGS IN THE FONT SOFTWARE.
```

---

## 3. KayKit character bodies and animation clips

Shipped since Build 22 inside the game pack as the imported forms of `game/assets/rig/knight.glb`, `rogue.glb`,
`barbarian.glb`, `mage.glb`, `skeleton_warrior.glb` (five bodies: meshes and the shared 41-joint skeleton),
`anims.glb` (the animation clips) and three of the four 128 px slots of `atlas.png` (the Knight, Rogue and Skeleton
texture sheets). All are repacked from the originals by `tools/pack_characters.py`; `docs/ASSETS.md` records how, from
which commits and on which dates. The gear on the figures (`ashgrave.glb`) and the fourth atlas slot are the project's
own work.

Sources: KayKit Character Pack: Adventures 1.0,
https://github.com/KayKit-Game-Assets/KayKit-Character-Pack-Adventures-1.0, and KayKit Character Pack: Skeletons 1.0,
https://github.com/KayKit-Game-Assets/KayKit-Character-Pack-Skeletons-1.0, both by Kay Lousberg (KayKit).

Licence: CC0 1.0 Universal, a public domain dedication
(https://creativecommons.org/publicdomain/zero/1.0/). Each repository's `LICENSE.txt` says "License: (Creative Commons
Zero, CC0)"; it was read on 12 Nov 2026 in both repositories and again on 3 Dec 2026 in the Adventures one
(`docs/ASSETS.md`). CC0 asks for no notice and no attribution; this entry is here so that the list of what ships is
complete, and `CREDITS.md` names the author as thanks.

## 4. Soundfonts used to render the game's music and some effects

The game's music (`audio/music/`) and parts of its effects (`game/audio/sfx/`) are rendered from
these soundfonts by `tools/audio/`. The soundfonts themselves are not shipped.

MuseScore_General (MIT; parts PD or CC0). Adaptation for MuseScore_General Copyright (c) 2018-2021
S. Christian Collins. Contains: MuseScore Drumline samples (CC0) by S. Christian Collins and Amir Oosman;
Splendid Grand piano (public domain); Versilian Community Sample Library cymbals (CC0) by Sam Gossner;
VSCO 2.1.1 Community Edition strings (CC0) by Sam Gossner, Simon Dalzell, Elan Hickler. Fluid (R3) Mono GM
soundfont (MIT): mono version Copyright (c) 2014-2017 Michael Cowgill; Temple Blocks Copyright (c) 2002
Ethan Winer; Drumline Cymbals Copyright (c) 2016 Michael Schorsch.

Fluid (R3) GM SoundFont (MIT): Copyright (c) 2000-2002, 2008 Frank Wen.

Permission is hereby granted, free of charge, to any person obtaining a copy of this software and
associated documentation files (the "Software"), to deal in the Software without restriction, including
without limitation the rights to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is furnished to do so, subject to the
following conditions:

The above copyright notice and this permission notice shall be included in all copies or substantial
portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT
LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO
EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER
IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR
THE USE OR OTHER DEALINGS IN THE SOFTWARE.

---

## 5. Badmen Brush (subset of Shojumaru)

Shipped as `game/fonts/badmen_brush.ttf` inside the game pack (with its licence, `game/fonts/badmen_brush_OFL.txt`).
A Latin subset of Shojumaru Regular from https://github.com/google/fonts/tree/main/ofl/shojumaru (fetched 7 Dec 2026),
renamed "Badmen Brush" because Shojumaru is a Reserved Font Name and a subset is a modified version. Licence text,
verbatim from the same folder's OFL.txt:

```
Copyright (c) 2012 by Brian J. Bonislawsky DBA Astigmatic (AOETI)
(astigma@astigmatic.com), with Reserved Font Names "Shojumaru"

This Font Software is licensed under the SIL Open Font License, Version 1.1.
This license is copied below, and is also available with a FAQ at:
http://scripts.sil.org/OFL


-----------------------------------------------------------
SIL OPEN FONT LICENSE Version 1.1 - 26 February 2007
-----------------------------------------------------------

PREAMBLE
The goals of the Open Font License (OFL) are to stimulate worldwide
development of collaborative font projects, to support the font creation
efforts of academic and linguistic communities, and to provide a free and
open framework in which fonts may be shared and improved in partnership
with others.

The OFL allows the licensed fonts to be used, studied, modified and
redistributed freely as long as they are not sold by themselves. The
fonts, including any derivative works, can be bundled, embedded, 
redistributed and/or sold with any software provided that any reserved
names are not used by derivative works. The fonts and derivatives,
however, cannot be released under any other type of license. The
requirement for fonts to remain under this license does not apply
to any document created using the fonts or their derivatives.

DEFINITIONS
"Font Software" refers to the set of files released by the Copyright
Holder(s) under this license and clearly marked as such. This may
include source files, build scripts and documentation.

"Reserved Font Name" refers to any names specified as such after the
copyright statement(s).

"Original Version" refers to the collection of Font Software components as
distributed by the Copyright Holder(s).

"Modified Version" refers to any derivative made by adding to, deleting,
or substituting -- in part or in whole -- any of the components of the
Original Version, by changing formats or by porting the Font Software to a
new environment.

"Author" refers to any designer, engineer, programmer, technical
writer or other person who contributed to the Font Software.

PERMISSION & CONDITIONS
Permission is hereby granted, free of charge, to any person obtaining
a copy of the Font Software, to use, study, copy, merge, embed, modify,
redistribute, and sell modified and unmodified copies of the Font
Software, subject to the following conditions:

1) Neither the Font Software nor any of its individual components,
in Original or Modified Versions, may be sold by itself.

2) Original or Modified Versions of the Font Software may be bundled,
redistributed and/or sold with any software, provided that each copy
contains the above copyright notice and this license. These can be
included either as stand-alone text files, human-readable headers or
in the appropriate machine-readable metadata fields within text or
binary files as long as those fields can be easily viewed by the user.

3) No Modified Version of the Font Software may use the Reserved Font
Name(s) unless explicit written permission is granted by the corresponding
Copyright Holder. This restriction only applies to the primary font name as
presented to the users.

4) The name(s) of the Copyright Holder(s) or the Author(s) of the Font
Software shall not be used to promote, endorse or advertise any
Modified Version, except to acknowledge the contribution(s) of the
Copyright Holder(s) and the Author(s) or with their explicit written
permission.

5) The Font Software, modified or unmodified, in part or in whole,
must be distributed entirely under this license, and must not be
distributed under any other license. The requirement for fonts to
remain under this license does not apply to any document created
using the Font Software.

TERMINATION
This license becomes null and void if any of the above conditions are
not met.

DISCLAIMER
THE FONT SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND,
EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO ANY WARRANTIES OF
MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT
OF COPYRIGHT, PATENT, TRADEMARK, OR OTHER RIGHT. IN NO EVENT SHALL THE
COPYRIGHT HOLDER BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY,
INCLUDING ANY GENERAL, SPECIAL, INDIRECT, INCIDENTAL, OR CONSEQUENTIAL
DAMAGES, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING
FROM, OUT OF THE USE OR INABILITY TO USE THE FONT SOFTWARE OR FROM
OTHER DEALINGS IN THE FONT SOFTWARE.
```
