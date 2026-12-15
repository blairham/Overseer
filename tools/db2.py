"""A small reader for the client's WDC5 DB2 files (the WoW: Forever client, 1.60.1).

Only what Overseer's data generator needs: plain (non-sparse) tables, every field storage kind, the id list,
the copy table, the relationship map and inline strings. Encrypted sections that the extract left zero-filled are skipped.
Layout per wowdev.wiki/DB2 (WDC3, which WDC5 extends with a 128-byte schema string after the version).
"""
import struct


class DB2:
    def __init__(self, path):
        with open(path, "rb") as fh:
            self.data = data = fh.read()
        if data[:4] != b"WDC5":
            raise ValueError("%s: not a WDC5 file (%r)" % (path, data[:4]))
        o = 4 + 4 + 128
        (self.record_count, self.field_count, self.record_size, self.string_table_size, self.table_hash,
         self.layout_hash, self.min_id, self.max_id, self.locale, self.flags, self.id_index,
         self.total_field_count, self.bitpacked_offset, self.lookup_columns, self.storage_info_size,
         self.common_size, self.pallet_size, section_count) = struct.unpack_from("<9IHH7I", data, o)
        o += struct.calcsize("<9IHH7I")
        if self.flags & 1:
            raise ValueError("%s: sparse (offset-map) tables are not supported" % path)
        self.sections = []
        for _ in range(section_count):
            s = struct.unpack_from("<QIIIIIIII", data, o)
            o += struct.calcsize("<QIIIIIIII")
            self.sections.append(dict(key=s[0], offset=s[1], records=s[2], strings=s[3], records_end=s[4],
                                      id_list=s[5], relationships=s[6], offset_map=s[7], copies=s[8]))
        self.structure = [struct.unpack_from("<hH", data, o + 4 * i) for i in range(self.total_field_count)]
        o += 4 * self.total_field_count
        self.storage = []
        for i in range(self.storage_info_size // 24):
            self.storage.append(struct.unpack_from("<HHIIIII", data, o + 24 * i))
        o += self.storage_info_size
        # Pallet and common data: each field's block follows the previous field's.
        self.pallet, self.common = {}, {}
        po, co = o, o + self.pallet_size
        for i, (_, _, extra, kind, _, _, _) in enumerate(self.storage):
            if kind in (3, 4):
                self.pallet[i] = data[po:po + extra]
                po += extra
            elif kind == 2:
                block = data[co:co + extra]
                self.common[i] = {struct.unpack_from("<I", block, j)[0]: struct.unpack_from("<I", block, j + 4)[0]
                                  for j in range(0, extra, 8)}
                co += extra

    def rows(self):
        """Yield (id, values, at): an array field is a list; `at` is the record's position for string().
        Strings are raw offsets until string() reads them. A table with a relationship map (a parent foreign key
        kept out of the record, like SpellEffect's SpellID) gets that key as one more value after the stored
        fields, which is where the client's field list puts it."""
        data = self.data
        live = [sec for sec in self.sections if sec["records"]]
        self._rec_total = sum(sec["records"] * self.record_size for sec in live)
        self._strings = b"".join(data[sec["offset"] + sec["records"] * self.record_size:
                                      sec["offset"] + sec["records"] * self.record_size + sec["strings"]] for sec in live)
        virtual = 0
        for sec in self.sections:
            if sec["records"] == 0:
                continue
            base = sec["offset"]
            rec_bytes = sec["records"] * self.record_size
            strings_at = base + rec_bytes
            o = strings_at + sec["strings"]
            ids = list(struct.unpack_from("<%dI" % (sec["id_list"] // 4), data, o)) if sec["id_list"] else None
            o += sec["id_list"]
            copies = [struct.unpack_from("<II", data, o + 8 * i) for i in range(sec["copies"])]
            o += 8 * sec["copies"]
            parents = {}
            if sec["relationships"]:
                n = struct.unpack_from("<I", data, o)[0]       # entries, min id, max id, then (foreign id, index)
                for j in range(n):
                    foreign, index = struct.unpack_from("<II", data, o + 12 + 8 * j)
                    parents[index] = foreign
            sec_virtual = virtual
            virtual += rec_bytes
            if sec["key"] and not any(data[base:base + rec_bytes]):
                continue                                   # encrypted and not shipped
            out = {}
            for r in range(sec["records"]):
                at = base + r * self.record_size
                rec = data[at:at + self.record_size]
                values = [self._field(rec, i) for i in range(len(self.storage))]
                if sec["relationships"]:
                    values.append(parents.get(r, 0))
                rid = ids[r] if ids else values[self.id_index]
                vat = sec_virtual + r * self.record_size
                out[rid] = (values, vat)
                yield rid, values, vat
            for new, old in copies:
                if old in out:
                    yield new, out[old][0], out[old][1]

    def _field(self, rec, i):
        off_bits, size_bits, extra, kind, v1, v2, v3 = self.storage[i]
        if kind == 0:
            byte = off_bits // 8
            n = size_bits // 32 if size_bits >= 32 else 1
            if size_bits >= 32 and size_bits % 32 == 0:
                vals = list(struct.unpack_from("<%dI" % n, rec, byte))
                return vals[0] if n == 1 else vals
            width = max(1, size_bits // 8)
            return int.from_bytes(rec[byte:byte + width], "little")
        if kind == 2:
            return None                                   # resolved per id in value()
        raw = int.from_bytes(rec, "little") >> off_bits
        bits = raw & ((1 << size_bits) - 1)
        if kind == 1:
            return bits
        if kind == 5:
            sign = 1 << (size_bits - 1)
            return (bits ^ sign) - sign
        if kind == 3:
            return struct.unpack_from("<I", self.pallet[i], bits * 4)[0]
        if kind == 4:
            return list(struct.unpack_from("<%dI" % v3, self.pallet[i], bits * 4 * v3))
        raise ValueError("unknown storage kind %d" % kind)

    def value(self, rid, values, i):
        """Field i of a row, with common-data fields resolved (their default is val1)."""
        if i < len(self.storage) and self.storage[i][3] == 2:
            return self.common[i].get(rid, self.storage[i][4])
        return values[i]

    def string(self, at, i, values):
        """An inline string field: its value is an offset from the field's own position, counted as if every
        section's records lay end to end, followed by every section's string table."""
        pos = at + self.storage[i][0] // 8 + values[i] - self._rec_total
        if pos < 0:
            return ""
        end = self._strings.index(b"\0", pos)
        return self._strings[pos:end].decode("utf-8", "replace")

    @staticmethod
    def float(v):
        return struct.unpack("<f", struct.pack("<I", v & 0xFFFFFFFF))[0]
