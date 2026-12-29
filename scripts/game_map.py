"""Reads squares from the game's handmade map, for the fixes that repair the map.

The map consists of cells with 256 x 256 squares. Each cell has two files: X_Y.lotheader has the names of its tiles, and world_X_Y.lotpack
says which of them lie on each square, chunk by chunk. A chunk has 8 x 8 squares on each level.
"""
import re
import struct

MAP = "media/maps/Muldraugh, KY"
CELL = 256
CHUNK = 8
CHUNKS_IN_CELL = CELL // CHUNK


def find_rooms(game, beginning):
    """The names of all rooms on the map that begin like this."""
    pattern = re.compile(rb"(?<!\w)" + beginning.encode() + rb"\w*")
    names = set()
    for path in (game / MAP).glob("*.lotheader"):
        names.update(name.decode() for name in pattern.findall(path.read_bytes()))
    return sorted(names)


def read_ground(game, places):
    """The names of the tiles on the ground floor, from the bottom to the top, for each of the places (x, y)."""
    chunks = {}
    for x, y in places:
        chunk = (x // CHUNK, y // CHUNK)
        if chunk not in chunks:
            chunks[chunk] = read_chunk(game, *chunk)
    return {(x, y): chunks[x // CHUNK, y // CHUNK].get((x % CHUNK, y % CHUNK), []) for x, y in places}


def read_chunk(game, chunk_x, chunk_y):
    cell_x, cell_y = chunk_x // CHUNKS_IN_CELL, chunk_y // CHUNKS_IN_CELL
    names, lowest_level = read_header(game / MAP / f"{cell_x}_{cell_y}.lotheader")
    data = (game / MAP / f"world_{cell_x}_{cell_y}.lotpack").read_bytes()
    if data[:4] != b"LOTP":
        raise ValueError(f"world_{cell_x}_{cell_y}.lotpack has a new format. Compare game_map.py with the game's class IsoLot.")

    number_in_cell = chunk_x % CHUNKS_IN_CELL * CHUNKS_IN_CELL + chunk_y % CHUNKS_IN_CELL
    position = struct.unpack_from("<q", data, 12 + 8 * number_in_cell)[0]

    def next_number():
        nonlocal position
        position += 4
        return struct.unpack_from("<i", data, position - 4)[0]

    # Below the ground floor there can be cellars, and they come first in the file.
    ground, index, first = {}, 0, -lowest_level * CHUNK * CHUNK
    while index < first + CHUNK * CHUNK:
        count = next_number()
        if count == -1:
            index += next_number()      # that many squares are empty
            continue
        if count > 1:
            next_number()               # the room
            tiles = [names[next_number()] for _ in range(count - 1)]
            if index >= first:
                ground[divmod(index - first, CHUNK)] = tiles
        index += 1
    return ground


def read_header(path):
    """The names of a cell's tiles, and its lowest level."""
    data = path.read_bytes()
    if data[:4] != b"LOTH":
        raise ValueError(f"{path.name} has a new format. Compare game_map.py with the game's class LotHeader.")
    count, position = struct.unpack_from("<i", data, 8)[0], 12
    names = []
    for _ in range(count):
        end = data.index(b"\n", position)
        names.append(data[position:end].decode("latin-1").strip())
        position = end + 1
    return names, struct.unpack_from("<i", data, position + 8)[0]
