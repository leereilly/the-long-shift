# Third-party notices

The proprietary terms in [LICENSE](LICENSE) and [EULA.md](EULA.md) apply only
to covered original materials. The following third-party components retain
their own licenses and permissions.

## Godot Engine

The Long Shift is made with Godot Engine, released under the MIT license.
Godot's license does not require the original game code or assets to be
released under MIT.

Source: <https://github.com/godotengine/godot>
License: <https://godotengine.org/license/>

```text
Copyright (c) 2014-present Godot Engine contributors.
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

### Libraries included with Godot

Godot distributions include third-party libraries with their own copyright
and license notices. The upstream inventory and license texts are available at:
<https://github.com/godotengine/godot/blob/master/COPYRIGHT.txt>.

When preparing a release, include the applicable third-party copyright and
license texts from the exact Godot build/export templates used. The upstream
link is a reference, not a substitute for checking the notices required by
the components actually shipped.

## Pondering the Cosmos

- Title: **Pondering the Cosmos**
- Author: **Ruskerdax**
- Bundled file: `assets/audio/pondering-the-cosmos.mp3`
- Source: <https://opengameart.org/content/pondering-the-cosmos>
- License: **CC0 1.0 Universal**
- License text: <https://creativecommons.org/publicdomain/zero/1.0/legalcode>
- Modifications: original MP3 unchanged; Godot import enables looping.

The author's notice, recorded in `assets/audio/manifest.json`, states:

> This music is released to the public domain, which means you are free to use,
> modify, and distribute it in any form as you see fit. I would appreciate being
> credited and notified if you use this music for something, however you are not
> required to do so.

This track is not subject to The Long Shift's proprietary restrictions. The
game's license does not remove the permissions provided by CC0.

## Casualty loops

- Author: **White Bat Audio**
- Pack: [Free Cyberpunk Loop Pack](https://whitebataudio.itch.io/free-cyberpunk-loop-pack)
- Download: <https://drive.google.com/file/d/12_5XMvwcfZ27XpO-JsbWPFKsjld812bT/view>
- Bundled files: `assets/audio/casualty-loop-1.wav`, `casualty-loop-2.wav`,
  and `casualty-loop-3.wav`.

The pack page describes the loops as royalty-free and cleared for use in
creative projects. The original WAV files are unchanged; Godot imports them
with looping enabled.

## GitHub Invertocat

The username-entry mark is adapted from
[Octicons](https://github.com/primer/octicons), recolored for the game. The
mark remains subject to GitHub's applicable trademark guidelines.

```text
MIT License

Copyright (c) 2026 GitHub Inc.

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

## Opening logos

The supplied `godot-logo.svg`, `game-off-Logo.png`, and
`panda-and-tuna-productions.png` are copied unchanged to
`assets/logos/boot-godot.svg`, `assets/logos/boot-game-off.png`, and
`assets/logos/boot-panda-and-tuna.png`. Godot and Game Off retain their original
logo colors; the production artwork is tinted at runtime. The logo assets and
marks retain their respective owners' rights. These files were supplied locally;
verify their source and applicable logo-use permissions before distribution.

`assets/logos/boot-copilot.png` is derived from the locally supplied
`assets/logos/github-copilot.webp`: its black monochrome artwork is inverted to
white for the dark opening background, preserving the original transparency.
Its grayscale source is tinted to the selected game theme for the collaborator credit.
The GitHub Copilot mark retains its owner's rights; this credit is not an
endorsement, and does not grant additional trademark permissions.

## Release review

Before distribution, verify the provenance and permissions for all bundled
materials, including replacement or placeholder story artwork, and add any
required notices here. This file is not a certification of rights in assets
whose provenance has not been documented.
