"""Blizzard's interface files, read as text: the API documentation
(Blizzard_APIDocumentationGenerated) and the names the UI code defines.

Nothing here runs the files. The documentation is pure Lua table
constructors; a small parser reads them into Python values.

  parse_tables(text)      -> the top-level tables of a Lua file
  doc_entries(text)       -> {key: signature} of one documentation file
  code_entries(path, text)-> (globals, functions): names a UI file defines,
                             and a fingerprint of each top-level function body
"""
import hashlib
import re


class LuaSyntaxError(ValueError):
    pass


# ----------------------------------------------------------------------
# Lua table constructors
# ----------------------------------------------------------------------
TOKEN = re.compile(r"""
    (?P<space>\s+)
  | (?P<lcomment>--\[(?P<leq>=*)\[.*?\](?P=leq)\])
  | (?P<comment>--[^\n]*)
  | (?P<lstring>\[(?P<seq>=*)\[.*?\](?P=seq)\])
  | (?P<string>"(?:[^"\\\n]|\\.)*"|'(?:[^'\\\n]|\\.)*')
  | (?P<number>0[xX][0-9a-fA-F]+|\d+\.?\d*(?:[eE][+-]?\d+)?|\.\d+(?:[eE][+-]?\d+)?)
  | (?P<name>[A-Za-z_][A-Za-z0-9_]*)
  | (?P<symbol>\.\.\.|\.\.|==|~=|<=|>=|[{}\[\]=,;.():+\-*/%^#<>])
""", re.S | re.X)

ESCAPES = {"n": "\n", "t": "\t", "r": "\r", "\\": "\\", '"': '"', "'": "'", "\n": "\n", "a": "\a", "b": "\b",
           "f": "\f", "v": "\v"}


def tokens(text):
    out, pos = [], 0
    while pos < len(text):
        match = TOKEN.match(text, pos)
        if not match:
            raise LuaSyntaxError("unexpected %r at %d" % (text[pos:pos + 20], pos))
        pos = match.end()
        kind = match.lastgroup
        if kind in ("space", "comment", "lcomment"):
            continue
        value = match.group(kind)
        if kind == "string":
            value = unescape(value[1:-1])
        elif kind == "lstring":
            value = value[len(match.group("seq")) + 2:-(len(match.group("seq")) + 2)]
            value = value[1:] if value.startswith("\n") else value
            kind = "string"
        elif kind == "number":
            value = number(value)
        out.append((kind, value))
    return out


def number(text):
    if text[:2] in ("0x", "0X"):
        return int(text, 16)
    value = float(text)
    return int(value) if value.is_integer() and not re.search(r"[.eE]", text) else value


def unescape(body):
    out, i = [], 0
    while i < len(body):
        ch = body[i]
        if ch == "\\" and i + 1 < len(body):
            nxt = body[i + 1]
            if nxt in ESCAPES:
                out.append(ESCAPES[nxt])
                i += 2
                continue
            digits = re.match(r"\d{1,3}", body[i + 1:])
            if digits:
                out.append(chr(int(digits.group(0)) % 256))
                i += 1 + len(digits.group(0))
                continue
        out.append(ch)
        i += 1
    return "".join(out)


class Parser:
    def __init__(self, toks):
        self.toks = toks
        self.i = 0

    def peek(self, offset=0):
        j = self.i + offset
        return self.toks[j] if j < len(self.toks) else (None, None)

    def take(self):
        tok = self.peek()
        self.i += 1
        return tok

    def expect(self, value):
        kind, got = self.take()
        if got != value or kind not in ("symbol",):
            raise LuaSyntaxError("expected %r, got %r" % (value, got))

    BINARY = {"+", "-", "*", "/", "%", "^", "..", "==", "~=", "<", "<=", ">", ">="}

    def value(self):
        """A value; an expression with operators (Enum.A.B + Enum.A.C, 2 * 60)
        is kept as its text, the way names are."""
        first = self.primary()
        if not (self.peek()[0] == "symbol" and self.peek()[1] in self.BINARY):
            return first
        parts = [self.text(first)]
        while self.peek()[0] == "symbol" and self.peek()[1] in self.BINARY:
            parts.append(self.take()[1])
            parts.append(self.text(self.primary()))
        return " ".join(parts)

    @staticmethod
    def text(value):
        if isinstance(value, bool):
            return "true" if value else "false"
        if value is None:
            return "nil"
        if isinstance(value, (dict, list)):
            return "{…}"
        return str(value)

    def primary(self):
        kind, val = self.peek()
        if kind == "symbol" and val == "(":
            self.take()
            inner = self.value()
            self.expect(")")
            return "(%s)" % self.text(inner)
        if (kind == "symbol" and val == "#") or (kind == "name" and val == "not"):
            self.take()
            return "%s %s" % (val, self.text(self.primary()))
        if kind == "symbol" and val == "{":
            return self.table()
        if kind == "symbol" and val == "-":
            self.take()
            inner = self.primary()
            return -inner if isinstance(inner, (int, float)) and not isinstance(inner, bool) else "-" + self.text(inner)
        if kind in ("string", "number"):
            self.take()
            return val
        if kind == "name":
            self.take()
            if val in ("true", "false"):
                return val == "true"
            if val == "nil":
                return None
            parts = [val]  # Enum.Foo.Bar and the like: kept as its text
            while self.peek() == ("symbol", ".") and self.peek(1)[0] == "name":
                self.take()
                parts.append(self.take()[1])
            if self.peek() == ("symbol", "("):
                self.skip_parens()
                parts[-1] += "()"
            return ".".join(parts)
        raise LuaSyntaxError("unexpected %r" % (val,))

    def skip_parens(self):
        depth = 0
        while True:
            kind, val = self.take()
            if kind is None:
                raise LuaSyntaxError("unclosed (")
            if kind == "symbol" and val == "(":
                depth += 1
            elif kind == "symbol" and val == ")":
                depth -= 1
                if depth == 0:
                    return

    def table(self):
        self.expect("{")
        fields, items = {}, []
        while True:
            kind, val = self.peek()
            if kind is None:
                raise LuaSyntaxError("unclosed {")
            if kind == "symbol" and val == "}":
                self.take()
                break
            if kind == "symbol" and val == "[":
                self.take()
                key = self.value()
                self.expect("]")
                self.expect("=")
                fields[key] = self.value()
            elif kind == "name" and self.peek(1) == ("symbol", "="):
                self.take()
                self.take()
                fields[val] = self.value()
            else:
                items.append(self.value())
            if self.peek()[0] == "symbol" and self.peek()[1] in (",", ";"):
                self.take()
        if not fields:
            return items
        for index, item in enumerate(items, 1):
            fields.setdefault(index, item)
        return fields


def parse_tables(text):
    """Every table assigned at the top of a Lua file: `local X = { … }` or `X = { … }`."""
    toks = tokens(text)
    parser = Parser(toks)
    found = []
    while parser.i < len(toks):
        kind, val = parser.peek()
        if kind == "symbol" and val == "=" and parser.peek(1) == ("symbol", "{"):
            parser.take()
            found.append(parser.table())
        else:
            parser.take()
    return found


# ----------------------------------------------------------------------
# API documentation
# ----------------------------------------------------------------------
SKIP_FIELDS = {"Name", "Type", "Documentation", "Arguments", "Returns", "Payload", "Fields", "Values",
               "LiteralName", "Namespace", "Environment"}


def _list(value):
    if isinstance(value, list):
        return value
    if isinstance(value, dict):
        return [value[k] for k in sorted(k for k in value if isinstance(k, int))]
    return []


def _param(p):
    if not isinstance(p, dict):
        return "?"
    text = "%s: %s" % (p.get("Name", "?"), p.get("InnerType") and "%s<%s>" % (p.get("Type"), p["InnerType"])
                       or p.get("Type", "?"))
    if p.get("Nilable"):
        text += "?"
    if "Default" in p:
        text += " = %s" % _scalar(p["Default"])
    if "Value" in p:  # Constants: the value is what changes
        text += " = %s" % _scalar(p["Value"])
    for flag in ("StrideIndex", "ConditionalReturn"):
        if p.get(flag):
            text += " [%s]" % flag
    return text


def _scalar(value):
    if isinstance(value, bool):
        return "true" if value else "false"
    if value is None:
        return "nil"
    return str(value)


def _flags(entry):
    flags = []
    for key in sorted(k for k in entry if isinstance(k, str) and k not in SKIP_FIELDS):
        value = entry[key]
        if isinstance(value, (dict, list)):
            continue
        flags.append("%s=%s" % (key, _scalar(value)))
    return " [%s]" % ", ".join(flags) if flags else ""


def doc_entries(text):
    """{key: signature} of one documentation file. Keys: "C_Item.GetItemInfo",
    "UnitHealth" (no namespace), "widget:SimpleFrameAPI:Show" (a widget's
    method: many widgets share a name such as SetFont), "event:BAG_UPDATE",
    "Enum.ItemQuality", "struct:ItemInfo", "<Type>:<Name>" for other tables
    ("Constants:CurrencyConsts")."""
    out = {}
    for doc in parse_tables(text):
        if not isinstance(doc, dict) or not ("Functions" in doc or "Events" in doc or "Tables" in doc):
            continue
        namespace = doc.get("Namespace")
        widget = not namespace and doc.get("Type") == "ScriptObject" and doc.get("Name")
        for fn in _list(doc.get("Functions")):
            if not isinstance(fn, dict) or not fn.get("Name"):
                continue
            if namespace:
                key = shown = "%s.%s" % (namespace, fn["Name"])
            elif widget:
                key, shown = "widget:%s:%s" % (widget, fn["Name"]), "%s:%s" % (widget, fn["Name"])
            else:
                key = shown = fn["Name"]
            sig = "%s(%s)" % (shown, ", ".join(_param(p) for p in _list(fn.get("Arguments"))))
            returns = _list(fn.get("Returns"))
            if returns:
                sig += " -> " + ", ".join(_param(p) for p in returns)
            out[key] = sig + _flags(fn)
        for ev in _list(doc.get("Events")):
            if not isinstance(ev, dict):
                continue
            literal = ev.get("LiteralName") or ev.get("Name")
            if not literal:
                continue
            out["event:" + literal] = "%s(%s)%s" % (
                literal, ", ".join(_param(p) for p in _list(ev.get("Payload"))), _flags(ev))
        for tb in _list(doc.get("Tables")):
            if not isinstance(tb, dict) or not tb.get("Name"):
                continue
            kind = tb.get("Type") or "Table"
            if kind == "Enumeration":
                values = ["%s=%s" % (v.get("Name"), _scalar(v.get("EnumValue"))) for v in _list(tb.get("Fields"))
                          if isinstance(v, dict)]
                out["Enum." + tb["Name"]] = "Enum.%s {%s}" % (tb["Name"], ", ".join(values))
            elif kind == "Structure":
                out["struct:" + tb["Name"]] = "%s {%s}" % (
                    tb["Name"], ", ".join(_param(p) for p in _list(tb.get("Fields"))))
            else:
                fields = _list(tb.get("Fields")) or _list(tb.get("Values"))
                out["%s:%s" % (kind, tb["Name"])] = "%s %s {%s}%s" % (
                    kind, tb["Name"], ", ".join(_param(p) for p in fields), _flags(tb))
    return out


# ----------------------------------------------------------------------
# UI code (FrameXML and Blizzard's addons)
# ----------------------------------------------------------------------
LUA_FUNCTION = re.compile(r"^function\s+([A-Za-z_]\w*(?:[.:][A-Za-z_]\w*)*)\s*\(", re.M)
# The end of a top-level function: "end" at the start of a line, also "end;",
# "end)" or "end -- comment".
LUA_END = re.compile(r"^end\b[\s;),]*(?:--.*)?$")
ONE_LINE = re.compile(r"\).*\bend[\s;),]*$")  # the header line holds the whole function
LUA_ASSIGN = re.compile(r"^([A-Za-z_]\w*)\s*=(?!=)", re.M)
XML_NAME = re.compile(r"<[A-Za-z]+\b[^>]*?\bname=\"([A-Za-z_]\w*)\"")
KEYWORDS = {"local", "return", "end", "if", "for", "while", "repeat", "until", "do", "then", "else", "elseif",
            "function", "break", "goto", "and", "or", "not", "in"}


def code_entries(path, text):
    """(globals, functions) a UI file defines.

    globals:   names it sets at the top: functions, tables (mixins), frames
               (XML name="…"), variables
    functions: {"Name" or "Table.Method": hash of the body} for each
               top-level function, so a changed body shows up
    """
    globals_, functions = set(), {}
    if path.endswith(".xml"):
        globals_.update(XML_NAME.findall(text))
        return globals_, functions
    if not path.endswith(".lua"):
        return globals_, functions
    for name in LUA_ASSIGN.findall(text):
        if name not in KEYWORDS:
            globals_.add(name)
    lines = text.replace("\r\n", "\n").split("\n")
    i = 0
    while i < len(lines):
        match = LUA_FUNCTION.match(lines[i])
        if not match:
            i += 1
            continue
        name = match.group(1).replace(":", ".")
        if "." not in name:
            globals_.add(name)
        body = [lines[i]]
        j = i + 1
        if ONE_LINE.search(lines[i].split("--", 1)[0].rstrip()):
            j = i  # function X() return 1 end
        else:
            while j < len(lines) and not LUA_END.match(lines[j]) and not LUA_FUNCTION.match(lines[j]):
                body.append(lines[j])
                j += 1
            if j < len(lines) and LUA_END.match(lines[j]):
                body.append("end")
        body = "\n".join(line.strip() for line in body if line.strip() and not line.strip().startswith("--"))
        functions[name] = hashlib.sha1(body.encode("utf-8")).hexdigest()[:12]
        # The next line to read: after the "end", or the next function's header itself.
        i = j + 1 if j < len(lines) and not LUA_FUNCTION.match(lines[j]) else max(j, i + 1)
    return globals_, functions
