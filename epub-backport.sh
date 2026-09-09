#!/bin/bash

# Calibre wrapper that backports a modern
# downloaded EPUB by stripping CSS etc that might
# crash old eInk devices like the Barnes & Noble
# Nook Simple Touch made in 2011

# Also accepts HTML and Firefox "Webpage, Complete" save
# (may result in needing to skip a lot of site "furniture"
# some of which may appear blank on the device)

# (c) Silas S. Brown 2026.  License: Apache 2
# (I did say "public domain no warranty" but apparently
# some corporate offices don't trust that.  Apache 2 lets
# them know I don't have a silly patent up my sleeve that
# I'd try to enforce, so their policy might accept it more
# easily if you need to use this at work.)

# Does not substitute images for fonts that will
# be missing on the old devices, but at least
# should make it so the reader doesn't 'crash'
# with an Application Not Responding (Android 2.1)

# Can take time to run on some documents

if ! [ "$1" ]; then echo "Syntax: $0 epub-files or html-files"
                    echo "(backports them inline; .html converts to .epub)"
                    exit 1; fi
set -e
T="$(mktemp XXXXXX.epub)"
for N in "$@"; do

    EXT_LOWER="$(echo "${N##*.}" | tr '[:upper:]' '[:lower:]')"
    if [ "$EXT_LOWER" = "html" ] || [ "$EXT_LOWER" = "htm" ]; then WasHTML=1; else WasHTML=0; fi
    if ! ebook-convert "$N" "$T" --output-profile nook --epub-version 2 --linearize --no-default-epub-cover --no-svg --flow-size 0 --dont-split-on-page-breaks --filter-css "position,transform,animation,transition,flex,grid,column,float"; then rm "$T"; exit 1; fi
    # Work around bug in old Nook Simple Touch: when an inserted &shy; becomes visible on the last word of an otherwise 1-line "display: block" element (usually a heading in big print) the rest of the word disappears (can often get it back by temporarily changing the zoom level, but that's not ideal).  Workaround is to set the heading to display inline: it's still separated from the surrounding paragraphs that are display block (unless two headings together) but the old software is kludged into rendering it more correctly
    # Also left-justify text because justify can stretch letters too much when a single word fits on the line at medium-large font sizes (especially in a margin'd block), and compress a couple of common fat-margin situations that can result in words being awkward to read (although you can make this slightly less bad on the device anyway with Publisher Defaults cleared in text settings and the bottom-right margin-override option set to its leftmost narrowest setting)
    mkdir "$T-unpacked"
    cd "$T-unpacked"
    unzip "../$T"
    "$( (which python || which python3 || which python2.7)2>/dev/null)" -c 'import re;o="{".join((i.replace("display: block","display: inline") if re.search("font-size: 1.[1-9]",i) or "font-weight: bold" in i else i).replace("text-align: justify","text-align: left").replace("padding-left: 3em;\n  text-indent: -3em;","padding-left: 1em; text-indent: -1em;").replace("padding-left: 2.5em;\n  text-indent: -1em;","padding-left: 1em; text-indent: -0.5em;") for i in open("stylesheet.css").read().split("{"));open("stylesheet.css","w").write(o)'
    # (EPUBs can still crash Nook's reader if they contain lots of MathJax: we can remove .mjx-* from the CSS to stop the crash but most mathematical symbols are missing from the font so we'd need glyph image substitution anyway, unless removing the equations but the kinds of texts that crash tend to be the kinds that are unusable without the equations)
    # Prime can be translated to a supported character, ditto mathematical angle brackets + subscripts; also make better use of full lines on some navigation pages:
    find . -name '*html' -exec sed -i "s/′/´/g;s/ʹ/´/g;s/‑/-/g;s/₀/_0/g;s/₁/_1/g;s/₂/_2/g;s/₃/_3/g;s/₄/_4/g;s/₅/_5/g;s/₆/_6/g;s/₇/_7/g;s/₈/_8/g;s/₉/_9/g;s/⟨/\\&lt;/g;s/⟩/\\&gt;/g;s,<div class=\"[^\"]*w_navigation[^\"]*\"> *\\(<a href[^>]*>[^<]*</a>\\)</div>, \\1,g;s,<div class=\"[^\"]*w_navigation[^\"]*\"> *\\(\\( *<a href[^>]*>[^<]*</a>\\)*\\)</div>, \\1,g" '{}' + # assumes GNU sed for -i behaviour
    # also add in-page index if it has verses:
    find . -name '*html' -exec "$( (which python || which python3 || which python2.7)2>/dev/null)" -c 'import sys,re;d=open(sys.argv[-1]).read();V=["<a href=\"#"+m.group(1)+m.group(2)+"\">"+m.group(2)+"</a>" for m in re.finditer(r"id=\"([^\"_]*_verse)([0-9]+)\"",d)];open(sys.argv[-1],"w").write(d.replace("<p","<p>"+" ".join(V)+"</p><p",1) if V else d)' '{}' ';'
    zip -r9DX ../"$T" . -x mimetype
    #echo "Trying advzip..."; advzip -z -4 ../"$T" $(zipinfo -1 ../"$T"|grep -v '^mimetype$'|grep -v /$) || echo "advzip failed but epub should still be OK" # test run at -3: 1.6% saving for 1min/15M; -4: 1.9% saving for 7min/15M
    cd .. && rm -rf "$T-unpacked"
    # Ensure resulting filename is safe
    # Characters rejected by FAT32 and Nook's YAFFS2 filesystem: "*:<>?\|/ (of which / is our directory separator)
    # Characters that result in "can't open book": #%
    # Characters that result in name truncated: &
    rm "$N"
    if [ "$WasHTML" = "1" ]; then N="${N%.html}"; N="${N%.htm}"; rm -rf "${N}_files"; N="${N}.epub"; fi
    D="${N%/*}";F=$(printf '%s' "${N##*/}"|tr -d '"*:<>?\|#%&')
    if [ "$D" = "$N" ]; then R="$F"; else R="$D/$F"; fi
    mv "$T" "$R" ; du -h "$R"
done
