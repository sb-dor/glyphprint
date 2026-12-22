# Third-party licenses

## Terminus Font (bundled bitmap font data)

The bitmap font data in `lib/src/font/data/` (shipped as
**GlyphprintFont12x24**, exposed as `BitmapFont.regular` and
`BitmapFont.bold`) is derived from **Terminus Font** 4.49.1 by Dimitar
Toshkov Zhekov (<https://terminus-font.sourceforge.net/>).

- Copyright (C) 2020 Dimitar Toshkov Zhekov, with Reserved Font Name
  "Terminus Font".
- Licensed under the SIL Open Font License, Version 1.1 (full text below).

**This is a Modified Version** in the sense of the OFL. It is a subset of the
Terminus 24px regular (`ter-u24n.bdf`) and bold (`ter-u24b.bdf`) BDF fonts,
with Terminus's own upstream alternative variants `alt/dv1.diff` (в д) and
`alt/ij1.diff` (и й ѝ ӣ ӥ) applied, so the standard (Russian) letter forms are
used instead of the default Bulgarian ones. These variant glyphs are drawn by
the Terminus author, not by glyphprint. The data is reduced to the runes listed in `tool/required_runes.dart` (the main font and
the optional Greek set) and re-encoded by
`tool/generate_font.dart`, plus hand-drawn glyphs (defined in
`tool/glyph_patches.dart`). 12 glyphs that Terminus does not contain:

- U+20B8 TENGE SIGN (₸), regular and bold
- U+20BC MANAT SIGN (₼), regular and bold
- U+20BD RUBLE SIGN (₽), regular and bold
- U+20B4 HRYVNIA SIGN (₴), regular and bold
- U+20BA TURKISH LIRA SIGN (₺), regular and bold
- U+1E9E LATIN CAPITAL LETTER SHARP S (ẞ), regular and bold

No Terminus glyph is redrawn. The exact steps from the Terminus 4.49.1 source
release to the shipped data are in the header of `tool/generate_font.dart`.

Because "Terminus Font" is a Reserved Font Name, the modified data is not
named "Terminus Font"; it is called GlyphprintFont12x24.

### License text

```
Copyright (C) 2020 Dimitar Toshkov Zhekov,
with Reserved Font Name "Terminus Font".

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
