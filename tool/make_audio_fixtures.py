#!/usr/bin/env python3
"""Generates the tiny tagged audio files in test/fixtures/audio/.

    python3 tool/make_audio_fixtures.py

Needs only `ffmpeg` (with libmp3lame, libvorbis, libopus and the native aac
and flac encoders) and the Python standard library. ffmpeg encodes one second
of silence with `+bitexact` and no tags at all; every tag, picture and
container header the extractors read is then written here, by hand, so the
fixtures say exactly what the tests expect and nothing an ffmpeg upgrade could
change underneath them. The three VBR/CBR-header MP3s are written entirely by hand — an MPEG
frame whose side info and main data are all zero decodes as silence — so their
frame counts, byte counts and bitrates are exact numbers the tests can state.
(No tagging library is used: one would choose the encodings itself, and these
files need specific ones: a latin1 frame, a UTF-16 frame, a UTF-16 APIC
description.)

The output is byte-identical between runs with the same ffmpeg build. A
different ffmpeg may encode the silence differently; the tags, which are what
the tests assert, do not depend on it. The expected values are repeated in
test/metadata_extractor_test.dart — change both together. LAME's Info frame
may be written at a higher bitrate than the stream (it does at 32 kbps mono);
the extractor reads the bitrate of the frame after it.

Files:
  cover.jpg          16x16 JPEG, embedded in every other file
  id3v23.mp3         ID3v2.3: latin1 + UTF-16 frames, UTF-16 APIC description
  id3v24.mp3         ID3v2.4: UTF-8 + UTF-16BE frames, synchsafe sizes, TDRC
  adts_id3.aac       raw ADTS with a leading ID3v2.4 tag (a Plex transcode)
  moov_at_end.m4a    AAC in MP4, ilst with covr/trkn/disk/©lyr, moov after mdat
  alac_24.m4a        ALAC, 24 bit at 48 kHz: the depth stands in ALAC's own
                     configuration, not in the sample entry
  tags.flac          VORBIS_COMMENT + PICTURE, behind an APPLICATION block
  tags.ogg           Vorbis, comment packet split across three pages
  tags.opus          Opus, METADATA_BLOCK_PICTURE, OpusHead input rate 44100
  utf8_as_latin1.mp3 ID3v2.3 whose encoding-0 (latin1) frames hold UTF-8, as
                     many taggers write them, beside one real latin1 frame
  xing_vbr.mp3       hand-written MPEG-1 Layer III, 48 kHz mono: a Xing frame
                     (frames + bytes) over 10 frames at 320 kbps and 40 at
                     64 kbps — 1.2 s, 115.2 kbps on average
  vbri_vbr.mp3       the same stream behind a Fraunhofer VBRI header
  info_cbr.mp3       no ID3 tag; a LAME-style Info frame written at 320 kbps
                     over 50 frames at 128 kbps — the stream is 128 kbps
  big_cover.opus     Opus, a ~24 KB METADATA_BLOCK_PICTURE *before* the text
                     tags, the comment packet over three pages: the tags sit
                     behind page boundaries
  id3.wav            PCM; the ID3 tag in its own chunk, behind the sound
  info.wav           PCM; an INFO list in latin1, and no ID3 tag
  tags.aiff          PCM; NAME and AUTH chunks, and an ID3 tag that says more
  tags.dsf           DSD64; the ID3 tag at the end, where the header points
  tags.wv            WavPack, an APEv2 tag at the end
  flac.oga           FLAC in Ogg
"""

import base64
import os
import struct
import subprocess
import sys
import tempfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "test", "fixtures", "audio")

# ── The tags ────────────────────────────────────────────────────────────────

TITLE = "Ünïcødé — Title"  # the em dash is not latin1: forces UTF-16 in v2.3
ARTIST = "Città Artist"  # latin1-representable
ALBUM_ARTIST = "Album Ärtist"
ALBUM = "Città Album"
GENRE = "Electronic"
DATE = "2024-11-25"
YEAR = "2024"
COMPOSER = "Compositore Ünïcødé"
TRACK = "3/12"
DISC = "1/2"
LYRICS = "Line one\nRiga due — Città\nLine three"


def ffmpeg(*args):
    subprocess.run(
        ["ffmpeg", "-hide_banner", "-loglevel", "error", "-y", *args],
        check=True,
    )


def silence(path, *codec, rate=44100, layout="mono", seconds="1"):
    ffmpeg(
        "-f", "lavfi", "-i", f"anullsrc=r={rate}:cl={layout}",
        "-t", seconds, "-map_metadata", "-1",
        "-fflags", "+bitexact", "-flags:a", "+bitexact",
        *codec, path,
    )
    with open(path, "rb") as f:
        return f.read()


def write(name, data):
    with open(os.path.join(OUT, name), "wb") as f:
        f.write(data)
    print(f"{name:18} {len(data):6} bytes")


# ── ID3v2 ───────────────────────────────────────────────────────────────────


def synchsafe(n):
    return bytes([(n >> 21) & 0x7F, (n >> 14) & 0x7F, (n >> 7) & 0x7F, n & 0x7F])


def enc_text(text, encoding):
    """Text in an ID3 encoding, no terminator."""
    if encoding == 0:
        return text.encode("latin-1")
    if encoding == 1:
        return b"\xff\xfe" + text.encode("utf-16-le")
    if encoding == 2:
        return text.encode("utf-16-be")
    return text.encode("utf-8")


def terminator(encoding):
    return b"\x00\x00" if encoding in (1, 2) else b"\x00"


def id3_frame(frame_id, body, version):
    size = synchsafe(len(body)) if version == 4 else struct.pack(">I", len(body))
    return frame_id.encode("ascii") + size + b"\x00\x00" + body


def text_frame(frame_id, text, encoding, version):
    return id3_frame(frame_id, bytes([encoding]) + enc_text(text, encoding), version)


def uslt_frame(text, encoding, version):
    body = (
        bytes([encoding]) + b"ita"
        + enc_text("", encoding) + terminator(encoding)  # empty description
        + enc_text(text, encoding)
    )
    return id3_frame("USLT", body, version)


def apic_frame(cover, encoding, description, version):
    body = (
        bytes([encoding]) + b"image/jpeg\x00" + b"\x03"  # front cover
        + enc_text(description, encoding) + terminator(encoding)
        + cover
    )
    return id3_frame("APIC", body, version)


def id3_tag(frames, version, padding=64):
    body = b"".join(frames) + b"\x00" * padding
    return b"ID3" + bytes([version, 0, 0]) + synchsafe(len(body)) + body


def id3v23(cover):
    v = 3
    return id3_tag([
        text_frame("TIT2", TITLE, 1, v),  # UTF-16 with BOM
        text_frame("TPE1", ARTIST, 0, v),  # latin1
        text_frame("TPE2", ALBUM_ARTIST, 1, v),
        text_frame("TALB", ALBUM, 0, v),
        text_frame("TCON", "(52)" + GENRE, 0, v),  # ID3v1 genre reference
        text_frame("TYER", YEAR, 0, v),
        text_frame("TCOM", COMPOSER, 1, v),
        text_frame("TRCK", TRACK, 0, v),
        text_frame("TPOS", DISC, 0, v),
        uslt_frame(LYRICS, 1, v),
        # A UTF-16 description ends in a two-byte null; a parser that stops
        # at the first zero byte returns the cover with junk in front.
        apic_frame(cover, 1, "Cover", v),
    ], v)


def raw_text_frame(frame_id, encoding, raw, version):
    """A text frame whose bytes are given as they are, whatever [encoding] says."""
    return id3_frame(frame_id, bytes([encoding]) + raw, version)


# Encoding byte 0 (latin1) with UTF-8 bytes in it.
UTF8_TITLE = "Perché — Città"
UTF8_LYRICS = "Già\nPiù su"
LATIN1_ARTIST = "Café Artist"  # real latin1: 0xE9 then a space, not UTF-8


def id3_utf8_as_latin1():
    v = 3
    uslt = (
        b"\x00" + b"ita" + b"\x00"  # latin1, empty description
        + UTF8_LYRICS.encode("utf-8")
    )
    return id3_tag([
        raw_text_frame("TIT2", 0, UTF8_TITLE.encode("utf-8"), v),
        raw_text_frame("TPE1", 0, LATIN1_ARTIST.encode("latin-1"), v),
        raw_text_frame("TALB", 0, ALBUM.encode("utf-8"), v),
        raw_text_frame("TCON", 0, GENRE.encode("utf-8"), v),  # plain ASCII
        id3_frame("USLT", uslt, v),
    ], v)


def id3v24(cover):
    v = 4
    return id3_tag([
        text_frame("TIT2", TITLE, 3, v),  # UTF-8
        text_frame("TPE1", ARTIST, 3, v),
        text_frame("TPE2", ALBUM_ARTIST, 2, v),  # UTF-16BE, no BOM
        text_frame("TALB", ALBUM, 3, v),
        text_frame("TCON", GENRE, 3, v),
        text_frame("TDRC", DATE, 0, v),
        text_frame("TCOM", COMPOSER, 3, v),
        text_frame("TRCK", TRACK, 3, v),
        text_frame("TPOS", DISC, 3, v),
        uslt_frame(LYRICS, 3, v),
        # Over 127 bytes, so a v2.3-style plain size would be misread.
        apic_frame(cover, 3, "Cover", v),
    ], v)


# ── MPEG audio frames, by hand ──────────────────────────────────────────────

# MPEG-1 Layer III, 48 kHz (frame length 3 × kbps bytes, never padded), mono.
_MP3_BITRATE_INDEX = {32: 1, 64: 5, 128: 9, 320: 14}
MP3_RATE = 48000
MP3_SAMPLES_PER_FRAME = 1152


def mp3_frame(kbps, body=b""):
    """One frame: header (no CRC), [body] at the start, zeros after."""
    header = bytes([0xFF, 0xFB, (_MP3_BITRATE_INDEX[kbps] << 4) | (1 << 2), 0xC0])
    length = 144 * kbps * 1000 // MP3_RATE
    payload = body + b"\x00" * (length - 4 - len(body))
    assert len(payload) == length - 4
    return header + payload


def vbr_stream():
    """10 frames at 320 kbps, then 40 at 64 kbps."""
    return mp3_frame(320) * 10 + mp3_frame(64) * 40


def xing_vbr():
    audio = vbr_stream()
    frames = 50
    head_len = len(mp3_frame(64))
    # Side info (17 bytes, mono MPEG-1), then the Xing header: flags
    # frames + bytes; bytes count the whole stream, this frame included.
    xing = b"\x00" * 17 + b"Xing" + struct.pack(">III", 0x03, frames, head_len + len(audio))
    return mp3_frame(64, xing) + audio


def vbri_vbr():
    audio = vbr_stream()
    frames = 50
    head_len = len(mp3_frame(64))
    # 32 bytes after the header: VBRI, version 1, delay, quality, bytes,
    # frames, then an empty seek table (0 entries, scale 1, 2-byte entries).
    vbri = b"\x00" * 32 + b"VBRI" + struct.pack(
        ">HHHIIHHHH", 1, 0, 75, head_len + len(audio), frames, 0, 1, 2, 0,
    )
    return mp3_frame(64, vbri) + audio


def info_cbr():
    audio = mp3_frame(128) * 50
    info = b"\x00" * 17 + b"Info" + struct.pack(">III", 0x03, 50, len(mp3_frame(320)) + len(audio))
    return mp3_frame(320, info) + audio


# ── FLAC ────────────────────────────────────────────────────────────────────


def vorbis_comment(pairs, vendor="flumael fixtures"):
    out = struct.pack("<I", len(vendor)) + vendor.encode()
    out += struct.pack("<I", len(pairs))
    for key, value in pairs:
        entry = f"{key}={value}".encode("utf-8")
        out += struct.pack("<I", len(entry)) + entry
    return out


def flac_picture(cover, description="Cover"):
    mime = b"image/jpeg"
    desc = description.encode("utf-8")
    return (
        struct.pack(">I", 3)
        + struct.pack(">I", len(mime)) + mime
        + struct.pack(">I", len(desc)) + desc
        + struct.pack(">IIII", 16, 16, 24, 0)
        + struct.pack(">I", len(cover)) + cover
    )


def flac_block(block_type, body, last=False):
    return bytes([(0x80 if last else 0) | block_type]) + len(body).to_bytes(3, "big") + body


def flac(audio, cover):
    assert audio[:4] == b"fLaC"
    pos, streaminfo = 4, None
    while True:
        header = audio[pos]
        size = int.from_bytes(audio[pos + 1:pos + 4], "big")
        if header & 0x7F == 0:
            streaminfo = audio[pos + 4:pos + 4 + size]
        pos += 4 + size
        if header & 0x80:
            break
    frames = audio[pos:]
    comments = vorbis_comment([
        ("TITLE", TITLE),
        ("ARTIST", ARTIST),
        ("ALBUMARTIST", ALBUM_ARTIST),
        ("ALBUM", ALBUM),
        ("GENRE", GENRE),
        ("DATE", DATE),
        ("COMPOSER", COMPOSER),
        ("TRACKNUMBER", "3"),
        ("TRACKTOTAL", "12"),
        ("DISCNUMBER", "1"),
        ("LYRICS", LYRICS),
    ])
    return (
        b"fLaC"
        + flac_block(0, streaminfo)
        # An APPLICATION block first, so the walk has a block to step over.
        + flac_block(2, b"flmL" + b"\x00" * 60)
        + flac_block(4, comments)
        + flac_block(6, flac_picture(cover))
        + flac_block(1, b"\x00" * 128, last=True)
        + frames
    )


# ── Ogg ─────────────────────────────────────────────────────────────────────


def _crc_table():
    table = []
    for i in range(256):
        r = i << 24
        for _ in range(8):
            r = ((r << 1) ^ 0x04C11DB7) if r & 0x80000000 else (r << 1)
        table.append(r & 0xFFFFFFFF)
    return table


_CRC = _crc_table()


def ogg_crc(data):
    crc = 0
    for b in data:
        crc = ((crc << 8) & 0xFFFFFFFF) ^ _CRC[((crc >> 24) & 0xFF) ^ b]
    return crc


def ogg_pages(data):
    """[(header_type, granule, serial, segments, body)] of an Ogg stream."""
    pages, pos = [], 0
    while pos < len(data):
        assert data[pos:pos + 4] == b"OggS"
        htype = data[pos + 5]
        granule, serial = struct.unpack("<qI", data[pos + 6:pos + 18])
        n = data[pos + 26]
        segs = list(data[pos + 27:pos + 27 + n])
        body_start = pos + 27 + n
        body = data[body_start:body_start + sum(segs)]
        pages.append((htype, granule, serial, segs, body))
        pos = body_start + sum(segs)
    return pages


def ogg_packets(pages):
    """Every packet of the stream, with the index of the page it ends on."""
    packets, current = [], b""
    for index, (_, _, _, segs, body) in enumerate(pages):
        p = 0
        for s in segs:
            current += body[p:p + s]
            p += s
            if s < 255:
                packets.append((current, index))
                current = b""
    return packets


def lacing(packet):
    segs = [255] * (len(packet) // 255) + [len(packet) % 255]
    return segs


def ogg_page(htype, granule, serial, seq, segs, body):
    header = (
        b"OggS\x00" + bytes([htype])
        + struct.pack("<qII", granule, serial, seq)
        + b"\x00\x00\x00\x00" + bytes([len(segs)]) + bytes(segs)
    )
    page = bytearray(header + body)
    struct.pack_into("<I", page, 22, ogg_crc(page))
    return bytes(page)


def ogg_rewrite(audio, header_count, replace, max_segments_per_page=None):
    """Re-pages [audio] with packet 1 (the comment header) replaced.

    The first [header_count] packets are the stream's headers: the id header
    keeps a page of its own, the rest are laid out afresh — with at most
    [max_segments_per_page] lacing values per page, so a comment packet can be
    made to span several pages. Audio pages are copied with new sequence
    numbers and CRCs.
    """
    pages = ogg_pages(audio)
    serial = pages[0][2]
    packets = ogg_packets(pages)
    headers = [p for p, _ in packets[:header_count]]
    first_audio_page = packets[header_count - 1][1] + 1
    headers[1] = replace

    out, seq = [], 0
    out.append(ogg_page(0x02, 0, serial, seq, lacing(headers[0]), headers[0]))
    seq += 1

    # Remaining headers: their lacing values, split into pages.
    segs, body = [], b""
    for h in headers[1:]:
        segs += lacing(h)
        body += h
    limit = max_segments_per_page or 255
    pos, continued = 0, False
    while segs:
        chunk, segs = segs[:limit], segs[limit:]
        size = sum(chunk)
        # A page that ends inside a packet has granule -1; header pages
        # that end a packet have granule 0.
        granule = 0 if chunk[-1] < 255 else -1
        out.append(ogg_page(0x01 if continued else 0, granule, serial, seq, chunk, body[pos:pos + size]))
        seq += 1
        pos += size
        continued = chunk[-1] == 255

    for htype, granule, _, segs_, body_ in pages[first_audio_page:]:
        out.append(ogg_page(htype, granule, serial, seq, segs_, body_))
        seq += 1
    return b"".join(out)


def picture_comment(cover, description="Cover"):
    return base64.b64encode(flac_picture(cover, description)).decode("ascii")


def ogg_vorbis(audio, cover):
    comments = vorbis_comment([
        ("title", TITLE),  # lower case: keys are case-insensitive
        ("ARTIST", ARTIST),
        ("ALBUM ARTIST", ALBUM_ARTIST),
        ("ALBUM", ALBUM),
        ("GENRE", GENRE),
        ("DATE", DATE),
        ("COMPOSER", COMPOSER),
        ("TRACKNUMBER", TRACK),
        ("DISCNUMBER", "1"),
        ("LYRICS", LYRICS),
        ("METADATA_BLOCK_PICTURE", picture_comment(cover)),
    ])
    packet = b"\x03vorbis" + comments + b"\x01"  # framing bit
    # Two lacing values per page: the comment packet spans several pages,
    # as a real one with a cover does.
    return ogg_rewrite(audio, 3, packet, max_segments_per_page=2)


def ogg_opus(audio, cover):
    comments = vorbis_comment([
        ("TITLE", TITLE),
        ("ARTIST", ARTIST),
        ("ALBUM_ARTIST", ALBUM_ARTIST),
        ("ALBUM", ALBUM),
        ("GENRE", GENRE),
        ("YEAR", YEAR),
        ("COMPOSER", COMPOSER),
        ("TRACK", "3"),
        ("DISC", DISC),
        ("UNSYNCEDLYRICS", LYRICS),
        ("METADATA_BLOCK_PICTURE", picture_comment(cover)),
    ])
    out = ogg_rewrite(audio, 2, b"OpusTags" + comments)
    # opusenc records the source's rate (44100 for a CD rip) in OpusHead; the
    # stream itself, and every granule position, is still 48 kHz.
    head = out.index(b"OpusHead")
    page = bytearray(out[:head + 19])
    struct.pack_into("<I", page, head + 12, 44100)
    struct.pack_into("<I", page, 22, 0)
    struct.pack_into("<I", page, 22, ogg_crc(page))
    return bytes(page) + out[head + 19:]


def ogg_opus_big_cover(audio, cover):
    # The picture comes first and is large — a long description stands in
    # for a big image, so the picture data stays `cover.jpg` exactly — and
    # the pages are small: every text tag lies after at least one page
    # header that interrupts the comment packet.
    description = "".join(chr(0x61 + i % 26) for i in range(18000))
    comments = vorbis_comment([
        ("METADATA_BLOCK_PICTURE", picture_comment(cover, description)),
        ("TITLE", TITLE),
        ("ARTIST", ARTIST),
        ("ALBUM_ARTIST", ALBUM_ARTIST),
        ("ALBUM", ALBUM),
        ("GENRE", GENRE),
        ("DATE", DATE),
        ("COMPOSER", COMPOSER),
        ("TRACKNUMBER", TRACK),
        ("DISCNUMBER", DISC),
        ("LYRICS", LYRICS),
    ])
    return ogg_rewrite(audio, 2, b"OpusTags" + comments, max_segments_per_page=40)


# ── MP4 ─────────────────────────────────────────────────────────────────────


def m4a(tmp, cover_path, codec=("-c:a", "aac", "-b:a", "32k"), rate=44100):
    path = os.path.join(tmp, "a.m4a")
    ffmpeg(
        "-f", "lavfi", "-i", f"anullsrc=r={rate}:cl=stereo", "-i", cover_path,
        "-t", "1", "-map", "0:a", "-map", "1:v",
        *codec, "-c:v", "copy",
        "-disposition:v", "attached_pic",
        "-map_metadata", "-1", "-fflags", "+bitexact", "-flags", "+bitexact",
        "-metadata", f"title={TITLE}",
        "-metadata", f"artist={ARTIST}",
        "-metadata", f"album_artist={ALBUM_ARTIST}",
        "-metadata", f"album={ALBUM}",
        "-metadata", f"genre={GENRE}",
        "-metadata", f"date={DATE}",
        "-metadata", f"composer={COMPOSER}",
        "-metadata", f"track={TRACK}",
        "-metadata", f"disc={DISC}",
        "-metadata", f"lyrics={LYRICS}",
        # No `-movflags faststart`: moov stays after mdat.
        path,
    )
    with open(path, "rb") as f:
        data = f.read()
    # ftyp, then mdat, then moov — the layout the readahead test needs.
    atoms, pos = [], 0
    while pos < len(data):
        size = struct.unpack(">I", data[pos:pos + 4])[0]
        atoms.append(data[pos + 4:pos + 8].decode("latin-1"))
        pos += size
    assert atoms.index("moov") > atoms.index("mdat"), atoms
    for atom in ("covr", "trkn", "disk", "\xa9lyr", "\xa9wrt", "aART"):
        assert atom.encode("latin-1") in data, f"ffmpeg wrote no {atom!r}"
    return data


# ── WAV, AIFF, DSF, WavPack ─────────────────────────────────────────────────


def chunk(name, body, big=False):
    return name + struct.pack(">I" if big else "<I", len(body)) + body + b"\x00" * (len(body) & 1)


def wav(*after):
    fmt = struct.pack("<HHIIHH", 1, 1, 44100, 88200, 2, 16)
    body = b"WAVE" + chunk(b"fmt ", fmt) + chunk(b"data", b"\x00" * 88200) + b"".join(after)
    return b"RIFF" + struct.pack("<I", len(body)) + body


def info_list():
    words = [(b"INAM", "Perché"), (b"IART", "Café Artist"), (b"IPRD", "Città Album"),
             (b"IGNR", GENRE), (b"ICRD", DATE), (b"ITRK", "3")]
    return chunk(b"LIST", b"INFO" + b"".join(
        chunk(name, text.encode("latin-1") + b"\x00") for name, text in words))


def aiff(tag):
    # 44100 as an 80-bit number.
    rate = struct.pack(">HQ", 16383 + 15, 44100 << 48)
    body = (
        b"AIFF"
        + chunk(b"NAME", b"Plain title", big=True)
        + chunk(b"AUTH", b"Plain artist", big=True)
        + chunk(b"COMM", struct.pack(">HIH", 1, 44100, 16) + rate, big=True)
        + chunk(b"SSND", b"\x00" * (8 + 88200), big=True)
        + chunk(b"ID3 ", tag, big=True)
    )
    return b"FORM" + struct.pack(">I", len(body)) + body


def dsf(tag):
    # A second of DSD64 would be 350 KB: a tenth of one is enough here.
    samples = 282240
    data = b"\x69" * (samples // 8)
    fmt = b"fmt " + struct.pack("<QIIIIIIQII", 52, 1, 0, 1, 1, 2822400, 1, samples, 4096, 0)
    sound = b"data" + struct.pack("<Q", 12 + len(data)) + data
    at = 28 + len(fmt) + len(sound)
    return b"DSD " + struct.pack("<QQQ", 28, at + len(tag), at) + fmt + sound + tag


def ape_tag(cover):
    def item(name, value, flags=0):
        return struct.pack("<II", len(value), flags) + name.encode() + b"\x00" + value

    items = [item(name, text.encode("utf-8")) for name, text in [
        ("Title", TITLE), ("Artist", ARTIST), ("Album Artist", ALBUM_ARTIST),
        ("Album", ALBUM), ("Genre", GENRE), ("Year", DATE), ("Composer", COMPOSER),
        ("Track", TRACK), ("Disc", DISC), ("Lyrics", LYRICS), ("Compilation", "1"),
    ]]
    items.append(item("Cover Art (Front)", b"cover.jpg\x00" + cover, 2))
    body = b"".join(items)

    def edge(flags):
        return b"APETAGEX" + struct.pack("<IIII", 2000, len(body) + 32, len(items), flags) + b"\x00" * 8

    return edge(0xA0000000) + body + edge(0x80000000)


def without_ape(audio):
    at = audio.find(b"APETAGEX")
    return audio if at < 0 else audio[:at]


def ogg_flac(audio, cover):
    comments = vorbis_comment([
        ("TITLE", TITLE), ("ARTIST", ARTIST), ("ALBUMARTIST", ALBUM_ARTIST),
        ("ALBUM", ALBUM), ("GENRE", GENRE), ("DATE", DATE), ("COMPOSER", COMPOSER),
        ("TRACKNUMBER", "3"), ("DISCNUMBER", "1"), ("LYRICS", LYRICS),
        ("METADATA_BLOCK_PICTURE", picture_comment(cover)),
    ])
    return ogg_rewrite(audio, 2, flac_block(4, comments, last=True))


def uncommon(tmp, cover):
    write("id3.wav", wav(chunk(b"id3 ", id3v23(cover))))
    write("info.wav", wav(info_list()))
    write("tags.aiff", aiff(id3v24(cover)))
    write("tags.dsf", dsf(id3v24(cover)))
    audio = silence(os.path.join(tmp, "a.wv"), "-c:a", "wavpack")
    write("tags.wv", without_ape(audio) + ape_tag(cover))
    audio = silence(os.path.join(tmp, "f.oga"), "-c:a", "flac", "-f", "ogg")
    write("flac.oga", ogg_flac(audio, cover))


# ── Main ────────────────────────────────────────────────────────────────────


def main():
    os.makedirs(OUT, exist_ok=True)
    with tempfile.TemporaryDirectory() as tmp:
        cover_path = os.path.join(tmp, "cover.jpg")
        ffmpeg(
            "-f", "lavfi", "-i", "testsrc=s=16x16:d=1", "-frames:v", "1",
            "-fflags", "+bitexact", "-flags", "+bitexact", "-q:v", "4",
            cover_path,
        )
        with open(cover_path, "rb") as f:
            cover = f.read()
        write("cover.jpg", cover)

        mp3 = silence(
            os.path.join(tmp, "a.mp3"),
            "-c:a", "libmp3lame", "-b:a", "64k", "-id3v2_version", "0",
            "-write_id3v1", "0",
        )
        write("id3v23.mp3", id3v23(cover) + mp3)
        write("id3v24.mp3", id3v24(cover) + mp3)
        write("utf8_as_latin1.mp3", id3_utf8_as_latin1() + mp3)
        write("xing_vbr.mp3", id3v24(cover) + xing_vbr())
        write("vbri_vbr.mp3", id3v24(cover) + vbri_vbr())
        write("info_cbr.mp3", info_cbr())

        adts = silence(
            os.path.join(tmp, "a.aac"), "-c:a", "aac", "-b:a", "32k", "-f", "adts",
        )
        write("adts_id3.aac", id3v24(cover) + adts)

        write("moov_at_end.m4a", m4a(tmp, cover_path))
        write("alac_24.m4a", m4a(
            tmp, cover_path,
            codec=("-c:a", "alac", "-sample_fmt", "s32p", "-bits_per_raw_sample", "24"),
            rate=48000,
        ))

        audio = silence(os.path.join(tmp, "a.flac"), "-c:a", "flac")
        write("tags.flac", flac(audio, cover))

        audio = silence(
            os.path.join(tmp, "a.ogg"), "-c:a", "libvorbis", "-q:a", "0",
        )
        write("tags.ogg", ogg_vorbis(audio, cover))

        audio = silence(
            os.path.join(tmp, "a.opus"), "-c:a", "libopus", "-b:a", "16k",
            rate=48000,
        )
        write("tags.opus", ogg_opus(audio, cover))
        write("big_cover.opus", ogg_opus_big_cover(audio, cover))

        uncommon(tmp, cover)


if __name__ == "__main__":
    sys.exit(main())
