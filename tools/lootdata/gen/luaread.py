"""Read the Lua literals of the data files back into Python: tables (a list
when written without keys, else a dict, also for {[1]=..., [2]=...}),
strings, numbers, true/false/nil. Enough for EldoUI_LootData's own files;
not a Lua parser.

  value = luaread.assignment(text, "phases")   # the value of `LD.phases = ...`

Licensed Apache-2.0 like the rest of conUI (tools/lootdata/README.md).
"""
import re

_TOKEN = re.compile(r"""
    \s+
  | --[^\n]*
  | (?P<str>"(?:[^"\\\n]|\\.)*")
  | (?P<num>-?(?:\d+\.?\d*|\.\d+)(?:[eE][-+]?\d+)?)
  | (?P<name>[A-Za-z_][A-Za-z0-9_]*)
  | (?P<op>[{}\[\]=,;])
""", re.VERBOSE)
_ESCAPES = {"n": "\n", "r": "\r", "t": "\t", "\\": "\\", '"': '"', "'": "'", "a": "\a", "b": "\b", "f": "\f",
            "v": "\v", "\n": "\n"}


class LuaError(ValueError):
    pass


def _string(token):
    body, out, i = token[1:-1], [], 0
    while i < len(body):
        c = body[i]
        if c != "\\":
            out.append(c)
            i += 1
            continue
        nxt = body[i + 1]
        if nxt.isdigit():
            digits = re.match(r"\d{1,3}", body[i + 1:]).group(0)
            out.append(chr(int(digits)))
            i += 1 + len(digits)
            continue
        if nxt not in _ESCAPES:
            raise LuaError("unknown escape \\%s" % nxt)
        out.append(_ESCAPES[nxt])
        i += 2
    return "".join(out)


class _Reader:
    def __init__(self, text, pos):
        self.text, self.pos = text, pos

    def next(self):
        while True:
            if self.pos >= len(self.text):
                return None, None
            m = _TOKEN.match(self.text, self.pos)
            if not m:
                raise LuaError("cannot read at %r" % self.text[self.pos:self.pos + 30])
            self.pos = m.end()
            if m.lastgroup:
                return m.lastgroup, m.group(m.lastgroup)

    def peek(self):
        pos = self.pos
        token = self.next()
        self.pos = pos
        return token

    def expect(self, op):
        kind, tok = self.next()
        if (kind, tok) != ("op", op):
            raise LuaError("expected %r, got %r" % (op, tok))

    def value(self):
        kind, tok = self.next()
        if kind == "str":
            return _string(tok)
        if kind == "num":
            return float(tok) if any(c in tok for c in ".eE") else int(tok)
        if kind == "name" and tok in ("true", "false", "nil"):
            return {"true": True, "false": False, "nil": None}[tok]
        if (kind, tok) == ("op", "{"):
            return self.table()
        raise LuaError("unexpected %r" % tok)

    def table(self):
        items, index, explicit = [], 1, False
        while True:
            kind, tok = self.peek()
            if (kind, tok) == ("op", "}"):
                self.next()
                break
            if (kind, tok) == ("op", "["):
                self.next()
                key = self.value()
                self.expect("]")
                self.expect("=")
                explicit = True
            elif kind == "name" and tok not in ("true", "false", "nil"):
                pos = self.pos
                self.next()
                if self.peek() == ("op", "="):
                    self.next()
                    key, explicit = tok, True
                else:
                    self.pos = pos
                    key, index = index, index + 1
            else:
                key, index = index, index + 1
            items.append((key, self.value()))
            kind, tok = self.peek()
            if kind == "op" and tok in ",;":
                self.next()
        if not explicit:
            return [v for _k, v in items]
        return dict(items)


def value(text):
    """The Lua literal at the start of text."""
    return _Reader(text, 0).value()


def assignment(text, name):
    """The value assigned by `LD.<name> = ...` (the first one). LuaError when
    the file has none."""
    m = re.search(r"^LD\.%s\s*=\s*" % re.escape(name), text, re.M)
    if not m:
        raise LuaError("no LD.%s" % name)
    return _Reader(text, m.end()).value()
